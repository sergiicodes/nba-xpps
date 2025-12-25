# nba-xpps 🏀

This repository contains a simple, fully reproducible implementation of an expected points per shot (xPPS) model for the NBA using publicly available data.

The model estimates shot quality based on observable context (shot distance, shot zone, and late-clock pressure) and compares expected scoring outcomes to actual results. Shooter skill is incorporated via historical field-goal percentage by zone, allowing xPPS to separate shot quality from shotmaking without relying on proprietary tracking data.

The code is written in R and uses the `hoopR` package to pull data directly from the NBA Stats API.

## Notes
- xPPS is intended as a process metric (shot quality), not a measure of shooting skill or player value.
- I got inspiration from [Harrison Chase](https://github.com/hwchase17/sportvu/blob/master/SportVu_1.ipynb)'s repo, just translated it to R from Python. It's a decade old so I know there's better ML models and considerations for xPPS but for now, this will make do.
- The only limitation I wanted to improve upon from the inspo was the use of manually uploading and reading from the .csv. By using the API, we get as close as possible to real-time, in-season update.  

## Contributing
If you’d like to experiment, extend the feature set, or improve the modeling approach, **please** feel free to fork the repo and build on it.
