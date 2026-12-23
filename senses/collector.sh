#!/usr/bin/env bash
# Senses: read the computer's numbers from /proc, /sys and df.
# Each function prints its result. Nothing is printed when a value is missing.

# 1, 5 and 15 minute load average
get_load() { cut -d' ' -f1-3 /proc/loadavg; }

# Total and idle CPU time since boot (idle = idle + iowait)
cpu_times() {
    awk '/^cpu /{ for (i = 2; i <= NF; i++) total += $i; print total, $5 + $6; exit }' /proc/stat
}

# CPU usage %: compare two readings taken one second apart
get_cpu_usage() {
    local t1 i1 t2 i2
    read -r t1 i1 < <(cpu_times)
    sleep 1
    read -r t2 i2 < <(cpu_times)
    awk -v t=$((t2 - t1)) -v i=$((i2 - i1)) 'BEGIN {
        use = (t > 0) ? (1 - i / t) * 100 : 0
        if (use < 0) use = 0
        if (use > 100) use = 100
        printf "%.2f\n", use
    }'
}

# Memory: used MB, total MB, used %
get_memory() {
    awk '/^MemTotal:/ { total = $2 }
         /^MemAvailable:/ { free = $2 }
         END { if (total > 0) printf "%.2f %.2f %.2f\n", (total - free) / 1024, total / 1024, (total - free) / total * 100 }' /proc/meminfo
}

# Disk /: used GB, free GB, total GB, used %
get_disk() {
    df -B1 --output=used,avail,size / | awk 'NR == 2 && $3 > 0 {
        gb = 1024 ^ 3
        printf "%.2f %.2f %.2f %.2f\n", $1 / gb, $2 / gb, $3 / gb, $1 / $3 * 100
    }'
}

# Network: bytes received and sent on all interfaces since boot
get_network() {
    awk 'NR > 2 { sub(/:/, " "); rx += $2; tx += $10 } END { printf "%.0f %.0f\n", rx, tx }' /proc/net/dev
}

# Highest temperature in °C (a VM or WSL has no sensor, so this prints nothing)
get_temperature() {
    cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | awk '{
        c = ($1 > 200) ? $1 / 1000 : $1
        if (c > 0 && c < 150 && c > max) max = c
    } END { if (max) printf "%.1f\n", max }'
}

# Our extra metric: processes in state Z (zombie)
get_zombies() {
    cat /proc/[0-9]*/stat 2>/dev/null | awk '{ sub(/^.*\) /, ""); if ($1 == "Z") n++ } END { print n + 0 }'
}

get_uptime() { cut -d. -f1 /proc/uptime; }

# Show every value once when this file is run by itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    echo "Load average (1, 5, 15 min): $(get_load)"
    echo "CPU usage %:                 $(get_cpu_usage)"
    echo "Memory (used, total MB, %):  $(get_memory)"
    echo "Disk (used, free, total, %): $(get_disk)"
    echo "Network (received, sent):    $(get_network)"
    echo "Temperature (C):             $(get_temperature)"
    echo "Zombie processes:            $(get_zombies)"
    echo "Uptime (s):                  $(get_uptime)"
fi
