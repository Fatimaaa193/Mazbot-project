# SysPet - Guard Dog Component

## Overview
The Guard Dog performs defensive security checks on the computer and reports suspicious events to `alerts-data.json` and `logs/alerts.log`.

## Security Checks Implemented
1. **Changed Files (`sha256sum`)**: Verifies SHA-256 hashes of core project files against startup baselines.
2. **New Listening Ports**: Monitors `/proc/net/tcp` and `/proc/net/tcp6` for unexpected `LISTEN` sockets.
3. **Failed Logins**: Tails `/var/log/auth.log` (when readable) for `Failed password`, `authentication failure`, or `Invalid user`.
4. **Unknown High-CPU Processes**: Samples `/proc/[pid]/stat` to flag non-allowlisted processes exceeding 75% CPU.

## How Long an Alert Lasts
An alert stays active for 5 minutes after it was last seen (`ALERT_ACTIVE_SECONDS`), and Mazbot is Scared during that time. After that Mazbot calms down, but the alert stays in the dashboard list (`recent`) and in `logs/alerts.log`.

## Owner
Member 4 - Guard Dog
