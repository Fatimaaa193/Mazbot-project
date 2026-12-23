#!/usr/bin/env bash
# Senses: every few seconds save the numbers, choose Mazbot's mood and write alerts.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$HERE")"
source "$HERE/collector.sh"

DATA_DIR="${SYSPET_DATA_DIR:-$BASE_DIR}"
LOG_DIR="${SYSPET_LOG_DIR:-$BASE_DIR/logs}"
CONFIG="${SYSPET_CONFIG_PATH:-$BASE_DIR/config.json}"
CSV="$LOG_DIR/metrics.csv"
mkdir -p "$DATA_DIR" "$LOG_DIR"

MOOD=""          # current mood
IDLE_SINCE=""    # when the CPU became quiet
declare -A CFG ALERTED

# Default settings, then the numbers written in config.json
load_config() {
    CFG=([collection_interval_seconds]=5
         [cpu_tired_enter]=80 [cpu_tired_exit]=74 [load_per_core_tired]=1
         [disk_hungry_enter]=90 [disk_hungry_exit]=87
         [memory_worried_enter]=90 [memory_worried_exit]=85
         [temp_feverish_enter]=80 [temp_feverish_exit]=76
         [zombie_alert]=5 [sleep_cpu_below]=10 [sleep_after_seconds]=180)
    local key value
    while read -r key value; do CFG[$key]=$value; done < <(
        awk 'match($0, /"[a-z_]+": *[0-9.]+/) {
            line = substr($0, RSTART, RLENGTH); gsub(/[":]/, " ", line); print line
        }' "$CONFIG" 2>/dev/null)
}

# ge A B: true when A >= B. Bash has no decimals, so awk compares them.
ge() { [[ -n "$1" ]] && awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 >= b + 0) }'; }

# high VALUE NAME MOOD: true above NAME_enter; once in MOOD, stay until below NAME_exit
high() {
    ge "$1" "${CFG[$2_enter]}" || { [[ "$MOOD" == "$3" ]] && ge "$1" "${CFG[$2_exit]}"; }
}

# Write to a temporary file first, so the dashboard never reads half a file
save() { cat > "$1.tmp" && mv -f "$1.tmp" "$1"; }

first_active_alert() {
    awk '/"alerts": \[/ { inside = 1; next }
         inside { if ($0 ~ /"/) { gsub(/^ *"|",? *$/, ""); print }; exit }' "$DATA_DIR/alerts-data.json" 2>/dev/null
}
brain_value() { sed -n "s/.*\"$1\": \"\([^\"]*\)\".*/\1/p" "$DATA_DIR/brain-data.json" 2>/dev/null | head -n 1; }

# The first rule that matches wins, so the order below is the priority
choose_mood() {
    local now alert predicted new
    now=$(date +%s)
    alert=$(first_active_alert)
    predicted=$(brain_value predicted_mood)

    if ge "$CPU" "${CFG[sleep_cpu_below]}"; then IDLE_SINCE=""; else IDLE_SINCE=${IDLE_SINCE:-$now}; fi

    if [[ -n "$alert" ]]; then
        new=scared; REASON="Security alert: $alert"
    elif high "$TEMP" temp_feverish feverish; then
        new=feverish; REASON="CPU temperature is ${TEMP}°C"
    elif ge "$ZOMBIES" "${CFG[zombie_alert]}"; then
        # A VM / WSL has no temperature sensor, so our extra metric causes fever too
        new=feverish; REASON="$ZOMBIES zombie processes (limit ${CFG[zombie_alert]})"
    elif high "$CPU" cpu_tired tired || ge "$LOAD_PER_CORE" "${CFG[load_per_core_tired]}"; then
        new=tired; REASON="CPU usage at $CPU% (1m load $LOAD1)"
    elif high "$DISK" disk_hungry hungry; then
        new=hungry; REASON="Disk space is $DISK% used"
    elif high "$MEM" memory_worried worried; then
        new=worried; REASON="Memory usage is $MEM%"
    elif [[ -n "$predicted" && "$predicted" != happy ]]; then
        new=worried; REASON="Brain predicts $predicted: $(brain_value prediction)"
    elif [[ -n "$IDLE_SINCE" ]] && (( now - IDLE_SINCE >= CFG[sleep_after_seconds] )); then
        new=sleeping; REASON="Low CPU activity ($CPU%) for $(( (now - IDLE_SINCE) / 60 ))m"
    else
        new=happy; REASON="All metrics normal (CPU $CPU%, RAM $MEM%, Disk $DISK%)"
    fi

    if [[ "$new" != "$MOOD" ]]; then
        MOOD=$new
        printf '{"timestamp": "%s", "mood": "%s", "reason": "%s", "cpu": %s, "memory": %s, "disk": %s, "temperature": %s}\n' \
            "$NOW" "$MOOD" "$REASON" "${CPU:-null}" "${MEM:-null}" "${DISK:-null}" "${TEMP:-null}" >> "$LOG_DIR/mood_history.jsonl"
    fi
}

# check_alert NAME VALUE LIMIT MESSAGE: write one alert when a number crosses its limit
check_alert() {
    if ge "$2" "$3"; then
        [[ -z "${ALERTED[$1]}" ]] && echo "[$NOW] [SENSES] $4" >> "$LOG_DIR/alerts.log"
        ALERTED[$1]=yes
    else
        ALERTED[$1]=""
    fi
}

# history-data.json: the last 7 days, at most 360 points, for the report
save_history() {
    awk -F, -v from="$(date -d '7 days ago' +%FT%T)" -v max=360 '
        { sub(/\r$/, "") }
        $1 >= from && $1 ~ /^[0-9]/ { row[n++] = $0 }
        END {
            points = (n > max) ? max : n
            printf "{\"history\": ["
            for (i = 0; i < points; i++) {
                pick = (i == points - 1) ? n - 1 : int(i * n / points)
                split(row[pick], f, ",")
                printf "%s\n{\"timestamp\": \"%s\", \"time\": \"%s\", \"cpu\": %.1f, \"memory\": %.1f, \"disk\": %.1f", \
                    (i ? "," : ""), f[1], substr(f[1], 12, 5), f[5], f[7], f[9]
                if (f[12] != "") printf ", \"temperature\": %.1f", f[12]
                printf "}"
            }
            printf "\n], \"total_samples\": %d}\n", n
        }' "$CSV" | save "$DATA_DIR/history-data.json"
}

collect_and_log() {
    local load5 load15 mem_used mem_total mem_pct disk_used disk_free disk_total disk_pct rx tx cores cpu_raw
    cpu_raw=$(get_cpu_usage)
    read -r LOAD1 load5 load15 < <(get_load)
    read -r mem_used mem_total mem_pct < <(get_memory)
    read -r disk_used disk_free disk_total disk_pct < <(get_disk)
    read -r rx tx < <(get_network)
    TEMP=$(get_temperature)
    ZOMBIES=$(get_zombies)
    cores=$(nproc)
    NOW=$(date +%FT%T)

    # 1. One line in the CSV history
    [[ -s "$CSV" ]] || echo "timestamp,load_1min,load_5min,load_15min,cpu_usage_percent,memory_used_mb,memory_usage_percent,disk_used_gb,disk_usage_percent,network_received_bytes,network_transmitted_bytes,temperature_c,zombie_processes" > "$CSV"
    echo "$NOW,$LOAD1,$load5,$load15,$cpu_raw,$mem_used,$mem_pct,$disk_used,$disk_pct,$rx,$tx,$TEMP,$ZOMBIES" >> "$CSV"

    # 2. The mood
    CPU=$(printf '%.1f' "$cpu_raw"); MEM=$(printf '%.1f' "$mem_pct"); DISK=$(printf '%.1f' "$disk_pct")
    LOAD_PER_CORE=$(awk -v l="$LOAD1" -v c="$cores" 'BEGIN { print l / c }')
    choose_mood

    # 3. The live numbers for the dashboard
    save "$DATA_DIR/system-data.json" <<JSON
{
    "source": "linux-host",
    "cpu": $CPU,
    "memory": $MEM,
    "disk": $DISK,
    "disk_free_gb": $disk_free,
    "disk_total_gb": $disk_total,
    "memory_used_mb": $mem_used,
    "memory_total_mb": $mem_total,
    "cpu_count": $cores,
    "zombie_processes": $ZOMBIES,
    "uptime_seconds": $(get_uptime),
    "network_rx_bytes": $rx,
    "network_tx_bytes": $tx,
    "timestamp": "$NOW",
    "load_1min": $LOAD1,
    "load_avg": [$LOAD1, $load5, $load15],
    "temperature": ${TEMP:-null},
    "mood": "$MOOD",
    "mood_reason": "$REASON"
}
JSON
    save_history

    # 4. Alerts
    check_alert cpu "$CPU" "${CFG[cpu_tired_enter]}" "High CPU usage detected ($CPU%)"
    check_alert disk "$DISK" "${CFG[disk_hungry_enter]}" "Disk space almost full ($DISK% used)"
    check_alert memory "$MEM" "${CFG[memory_worried_enter]}" "High memory usage detected ($MEM%)"
    check_alert temp "$TEMP" "${CFG[temp_feverish_enter]}" "High CPU temperature detected ($TEMP C)"
    check_alert zombies "$ZOMBIES" "${CFG[zombie_alert]}" "High zombie process count ($ZOMBIES)"
}

echo "Mazbot Senses logger started!"
while true; do
    load_config
    collect_and_log
    echo "Metrics saved at $(date +%T)"
    sleep "${SYSPET_INTERVAL:-${CFG[collection_interval_seconds]}}"
done
