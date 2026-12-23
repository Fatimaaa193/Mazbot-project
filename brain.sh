#!/usr/bin/env bash
# Brain: every 10 seconds predict the next 30 minutes and update Mazbot's memory.
# The calculations are in brain.awk (prediction) and memory.awk (memory, achievements).

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$HERE")"
DATA_DIR="${SYSPET_DATA_DIR:-$BASE_DIR}"
LOG_DIR="${SYSPET_LOG_DIR:-$BASE_DIR/logs}"
export LC_ALL=C.UTF-8
mkdir -p "$DATA_DIR" "$LOG_DIR"

CSV="$LOG_DIR/metrics.csv"
STATE="$LOG_DIR/achievements_state.json"

predict() {
    # The last 360 lines are about 36 minutes of history
    tail -n 360 "$CSV" 2>/dev/null | awk -v updated="$(date +%FT%T)" -f "$HERE/brain.awk" > "$DATA_DIR/brain-data.json.tmp" &&
        mv -f "$DATA_DIR/brain-data.json.tmp" "$DATA_DIR/brain-data.json"
    sed -n 's/^ *"\(prediction\|reason\)": "\(.*\)",$/[Brain] \1: \2/p' "$DATA_DIR/brain-data.json"
}

remember() {
    touch "$CSV" "$LOG_DIR/mood_history.jsonl" "$LOG_DIR/alerts.log" "$STATE"
    # kind=... tells memory.awk which file it is reading
    awk -v now="$(date +%s)" -v updated="$(date +%FT%T)" \
        -v memory_out="$DATA_DIR/memory-data.json.tmp" \
        -v achievements_out="$DATA_DIR/achievements-data.json.tmp" \
        -v state_out="$STATE.tmp" \
        -f "$HERE/memory.awk" \
        kind=csv "$CSV" kind=mood "$LOG_DIR/mood_history.jsonl" \
        kind=alert "$LOG_DIR/alerts.log" kind=state "$STATE" || return
    mv -f "$DATA_DIR/memory-data.json.tmp" "$DATA_DIR/memory-data.json"
    mv -f "$DATA_DIR/achievements-data.json.tmp" "$DATA_DIR/achievements-data.json"
    mv -f "$STATE.tmp" "$STATE"
}

echo "Mazbot Brain prediction service started!"
while true; do
    predict
    remember
    sleep "${SYSPET_BRAIN_INTERVAL:-10}"
done
