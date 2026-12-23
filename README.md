# SysPet - Brain Component

## Overview
The Brain analyzes recorded system history (`logs/metrics.csv`), learns the machine's "normal" baseline, and predicts Mazbot's mood for the next 30 minutes using a moving average and linear trend model.

## How It Works
1. Reads recent measurements from `logs/metrics.csv`.
2. Computes the historical baseline average ("normal") and a short-window moving average + least-squares trend slope.
3. Projects CPU, memory, disk, and temperature 30 minutes ahead. The trend fades by 3% at every future sample (a *damped trend*), so a short spike is not stretched into 100%.
4. Outputs the prediction, reason, and `predicted_mood` to `brain-data.json` and prints it to stdout.

## Why This Fits Our Data
Our stress-diary measurements show steady idle baselines (e.g. low CPU, stable disk) punctuated by ramps during workloads. A moving average smooths out brief 5-second spikes while the linear slope catches sustained upward trends before thresholds are crossed.

## Files
- `brain.sh`: runs every 10 seconds and saves the results.
- `brain.awk`: the prediction.
- `memory.awk`: the memory and the achievements.

## Limit
The trend is measured over about one minute, and fading makes it add roughly 32 samples of growth at most. A very slow increase over many hours is therefore predicted late.

## Pet Memory
`memory.awk` remembers the worst day (highest average CPU), the best and worst hour, and the achievements.

## Owner
Member 3 - Brain

## Development
Working on the Bash implementation in brain-bash branch.
