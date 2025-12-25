############################################################
# Expected Points Per Shot (xPPS) Model
# Author: [Your Name]
#
# Purpose:
# Estimate shot quality, or Expected Points Per Shot (xPPS) for NBA players using
# publicly available shot-location data, then compare
# expected vs actual (PPS) scoring efficiency.
#
# Data Source:
# - NBA Stats API via hoopR
# - No proprietary tracking data used
#
# Notes:
# - xPPS measures shot quality (process), not results
# - Shooter skill is incorporated via zone-level FG%
############################################################


########################
# 1. Load libraries
########################
# install.packages(c("hoopR", "dplyr", "tidyr", "stringr"))

library(hoopR)
library(dplyr)
library(tidyr)
library(stringr)


########################
# 2. Pull shot-level data (all players)
########################
shots_raw <- nba_shotchartdetail(
  season = "2025-26",
  season_type = "Regular Season",
  player_id = "0",          # all players
  context_measure = "FGA"   # required by endpoint
)

shots <- shots_raw$Shot_Chart_Detail


########################
# 3. Feature engineering
########################
shots <- shots %>%
  mutate(
    make = as.integer(SHOT_MADE_FLAG == "1"),
    points = if_else(str_detect(SHOT_TYPE, "3PT"), 3, 2),
    shot_distance = as.numeric(SHOT_DISTANCE),
    minutes_remaining = as.numeric(MINUTES_REMAINING),
    seconds_remaining = as.numeric(SECONDS_REMAINING),
    game_seconds_remaining = 60 * minutes_remaining + seconds_remaining,
    late_period = as.integer(game_seconds_remaining <= 8)
  ) %>%
  filter(
    !is.na(shot_distance),
    shot_distance <= 40   # remove heaves / garbage shots
  )


########################
# 4. Fit context-only xPPS model
########################
# This model estimates shot quality independent of shooter identity
xpps_model <- glm(
  make ~ shot_distance + SHOT_ZONE_BASIC + late_period,
  data = shots,
  family = binomial
)


########################
# 5. Predict context-only make probability
########################
shots <- shots %>%
  mutate(
    p_make_context = predict(xpps_model, type = "response")
  )


########################
# 6. Compute league-average FG% by shot zone
########################
league_zone_fg <- shots %>%
  group_by(SHOT_ZONE_BASIC) %>%
  summarise(
    league_fg = mean(p_make_context, na.rm = TRUE),
    .groups = "drop"
  )


########################
# 7. Pull shooter skill by zone
########################
zones_raw <- nba_leaguedashplayershotlocations(
  season = "2025-26",
  season_type = "Regular Season",
  per_mode = "Totals"
)

zones <- zones_raw$ShotLocations


########################
# 8. Reshape shooter zone FG% to long format
########################
zones_long <- zones %>%
  select(
    PLAYER_ID, PLAYER_NAME,
    Restricted_Area_FG_PCT,
    In_The_Paint_Non_RA_FG_PCT,
    Mid_Range_FG_PCT,
    Corner_3_FG_PCT,
    Above_the_Break_3_FG_PCT
  ) %>%
  pivot_longer(
    cols = ends_with("FG_PCT"),
    names_to = "zone_key",
    values_to = "zone_fg_pct"
  ) %>%
  mutate(zone_fg_pct = as.numeric(zone_fg_pct))


########################
# 9. Map each shot to shooter zone FG%
########################
shots <- shots %>%
  mutate(
    zone_key = case_when(
      SHOT_ZONE_BASIC == "Restricted Area" ~ "Restricted_Area_FG_PCT",
      SHOT_ZONE_BASIC == "In The Paint (Non-RA)" ~ "In_The_Paint_Non_RA_FG_PCT",
      SHOT_ZONE_BASIC == "Mid-Range" ~ "Mid_Range_FG_PCT",
      SHOT_ZONE_BASIC == "Corner 3" ~ "Corner_3_FG_PCT",
      SHOT_ZONE_BASIC == "Above the Break 3" ~ "Above_the_Break_3_FG_PCT",
      TRUE ~ NA_character_
    )
  ) %>%
  left_join(
    zones_long,
    by = c("PLAYER_ID", "PLAYER_NAME", "zone_key")
  ) %>%
  left_join(
    league_zone_fg,
    by = "SHOT_ZONE_BASIC"
  )


########################
# 10. Compute final xPPS (context × shooter skill)
########################
shots <- shots %>%
  mutate(
    shooter_multiplier = zone_fg_pct / league_fg,
    shooter_multiplier = pmin(pmax(shooter_multiplier, 0.5), 1.5), # guardrails
    p_make_adjusted = pmin(p_make_context * shooter_multiplier, 0.95),
    xPPS = p_make_adjusted * points,
    actual_PPS = make * points
  )


########################
# 11. Build player-level leaderboard
########################
leaderboard <- shots %>%
  group_by(PLAYER_NAME) %>%
  summarise(
    Shots = n(),
    xPPS = mean(xPPS, na.rm = TRUE),
    Actual_PPS = mean(actual_PPS, na.rm = TRUE),
    PPS_Over_Expected = Actual_PPS - xPPS,
    .groups = "drop"
  ) %>%
  filter(Shots >= 200) %>%   # sample-size guardrail
  arrange(desc(xPPS))


########################
# 12. Display top players
########################
leaderboard %>%
  mutate(
    xPPS = round(xPPS, 2),
    Actual_PPS = round(Actual_PPS, 2),
    PPS_Over_Expected = round(PPS_Over_Expected, 2)
  ) %>%
  head(15)
