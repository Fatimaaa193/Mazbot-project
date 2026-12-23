#!/usr/bin/env bash
# Guard Dog: four defensive checks every 10 seconds.
#   1. project files changed (sha256sum)   2. new listening ports
#   3. failed logins                       4. unknown process using a lot of CPU

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_DIR="${SYSPET_DATA_DIR:-$BASE_DIR}"
LOG_DIR="${SYSPET_LOG_DIR:-$BASE_DIR/logs}"
AUTH_LOG="${SYSPET_AUTH_LOG:-/var/log/auth.log}"
ALERT_SECONDS="${SYSPET_ALERT_SECONDS:-300}"   # an alert keeps Mazbot scared for 5 minutes
mkdir -p "$DATA_DIR" "$LOG_DIR"

WATCHED=(index.html script.js senses/collector.sh senses/logger.sh brain/brain.sh)
# Programs that may use a lot of CPU without being suspicious
ALLOWED=" python3 bash sh awk gawk mawk cat node stress stress-ng yes systemd "

declare -A HASH PORTS ACTIVE    # ACTIVE[message] = last time it was seen
RECENT=()                       # history shown on the dashboard
NEW=()                          # alerts found in this scan
SCANS=0

hash_of() { sha256sum < "$1" | cut -d' ' -f1; }

# Ports in state 0A (LISTEN), written in hexadecimal by the kernel
listening_ports() {
    cat /proc/net/tcp /proc/net/tcp6 2>/dev/null | awk '$4 == "0A" { n = split($2, a, ":"); print a[n] }' | sort -u
}

# "pid cpu_ticks name" for every process, and "total ticks" for the whole computer
cpu_snapshot() {
    awk '/^cpu /{ for (i = 2; i <= NF; i++) t += $i; print "total", t; exit }' /proc/stat
    cat /proc/[0-9]*/stat 2>/dev/null | awk '{
        name = $0; sub(/^[0-9]+ \(/, "", name); sub(/\) [A-Za-z] .*$/, "", name)
        rest = $0; sub(/^.*\) /, "", rest); split(rest, f, " ")
        print $1, f[12] + f[13], name
    }'
}

check_files() {
    local file now
    for file in "${!HASH[@]}"; do
        if [[ ! -f "$BASE_DIR/$file" ]]; then
            NEW+=("Monitored file missing: $(basename "$file")")
            continue
        fi
        now=$(hash_of "$BASE_DIR/$file")
        if [[ "$now" != "${HASH[$file]}" ]]; then
            NEW+=("File modification detected (sha256): $(basename "$file")")
            HASH[$file]=$now
        fi
    done
}

check_ports() {
    local port
    for port in $(listening_ports); do
        [[ -n "${PORTS[$port]}" ]] && continue
        NEW+=("New listening port detected: $((16#$port))")
        PORTS[$port]=known
    done
}

check_logins() {
    [[ -r "$AUTH_LOG" ]] || return
    local size failed
    size=$(stat -c %s "$AUTH_LOG")
    (( size < AUTH_SIZE )) && AUTH_SIZE=0      # the log was rotated
    failed=$(tail -c "+$((AUTH_SIZE + 1))" "$AUTH_LOG" | grep -cE "Failed password|authentication failure|Invalid user")
    AUTH_SIZE=$size
    (( failed > 0 )) && NEW+=("Failed login attempt detected ($failed event(s))")
}

check_cpu() {
    local now pid name
    now=$(cpu_snapshot)
    while read -r pid name; do
        [[ "$ALLOWED" == *" ${name,,} "* ]] && continue
        NEW+=("Unknown high-CPU process detected: ${name//[\"\\]/} (PID $pid, over 75%)")
    done < <(awk -v cores="$(nproc)" '
        NR == FNR { before[$1] = $2; next }
        $1 == "total" { total = $2 - before["total"]; next }
        ($1 in before) && total > 0 {
            pct = ($2 - before[$1]) / total * 100 * cores
            if (pct >= 75) { pid = $1; $1 = $2 = ""; sub(/^ +/, ""); print pid, $0 }
        }' <(echo "$SNAPSHOT") <(echo "$now"))
    SNAPSHOT=$now
}

# Print the arguments as a JSON list, one per line
json_list() {
    local item comma=""
    echo "["
    for item in "$@"; do printf '%s        "%s"' "$comma" "$item"; comma=$',\n'; done
    printf '\n    ]'
}

scan() {
    local msg now seen active=()
    NEW=()
    check_files; check_ports; check_logins; check_cpu
    SCANS=$((SCANS + 1))
    now=$(date +%s)

    for msg in "${NEW[@]}"; do
        if [[ -z "${ACTIVE[$msg]}" ]]; then      # write a repeated alert only once
            echo "[$(date +%FT%T)] [GUARD] $msg" >> "$LOG_DIR/alerts.log"
            RECENT=("[$(date +%T)] $msg" "${RECENT[@]:0:9}")
            echo "[GuardDog] ALERT: $msg"
        fi
        ACTIVE[$msg]=$now
    done

    # Forget alerts that were not seen again for 5 minutes
    declare -A keep=()
    for msg in "${!ACTIVE[@]}"; do
        seen=${ACTIVE[$msg]}
        (( now - seen < ALERT_SECONDS )) && keep[$msg]=$seen && active+=("$msg")
    done
    ACTIVE=()
    for msg in "${!keep[@]}"; do ACTIVE[$msg]=${keep[$msg]}; done

    cat > "$DATA_DIR/alerts-data.json.tmp" <<JSON
{
    "alerts": $(json_list "${active[@]}"),
    "recent": $(json_list "${RECENT[@]}"),
    "checks_passed": $SCANS,
    "status": "$( (( ${#active[@]} )) && echo alert || echo ok )",
    "last_scan": "$(date +%FT%T)"
}
JSON
    mv -f "$DATA_DIR/alerts-data.json.tmp" "$DATA_DIR/alerts-data.json"
    (( ${#NEW[@]} )) || echo "[GuardDog] Scan #$SCANS clean (4/4 checks passed)."
}

# What is normal when Mazbot starts
for file in "${WATCHED[@]}"; do [[ -f "$BASE_DIR/$file" ]] && HASH[$file]=$(hash_of "$BASE_DIR/$file"); done
for port in $(listening_ports); do PORTS[$port]=known; done
AUTH_SIZE=$(stat -c %s "$AUTH_LOG" 2>/dev/null || echo 0)
SNAPSHOT=$(cpu_snapshot)

echo "Mazbot Guard Dog service started!"
while true; do
    scan
    sleep "${SYSPET_GUARD_INTERVAL:-10}"
done
