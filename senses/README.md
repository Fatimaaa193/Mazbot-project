
# SysPet - Senses Component

## Overview
The Senses component collects system performance information for Mazbot, the SysPet mascot.

## Collected Metrics
- CPU load averages (1, 5 and 15 minutes)
- Actual CPU usage percentage
- Memory used and total memory
- Disk used, free and total space
- Network received and transmitted bytes
- CPU temperature (empty when the machine has no sensor, such as a VM or WSL)
- Zombie processes (our extra metric): 5 or more make Mazbot Feverish

## Files
- `collector.sh`: Collects system metrics.
- `logger.sh`: Collects metrics periodically and saves them to CSV.

## Requirements
- Bash and awk
- Linux environment
- No extra packages required

## How to Run

From the project root directory:

```bash
bash senses/collector.sh
```

To start periodic logging:

```bash
bash senses/logger.sh
```

The logger saves measurements to:

`logs/metrics.csv`

The collection interval is currently 5 seconds, plus the time needed to collect CPU usage.

## Error Handling
The collector handles unavailable or invalid system information. Unavailable measurements are represented as empty CSV fields where applicable.

## Owner
Member 1 - Senses
