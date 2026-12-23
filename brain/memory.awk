# Mazbot's memory (worst day, best hour, peaks) and the achievements bonus.
# Reads metrics.csv, mood_history.jsonl, alerts.log and the saved achievements.

BEGIN {
    FS = ","
    # id, target, title, description (targets are seconds, except the last two)
    goal("healthy_day", 86400, "Healthy Day", "Computer stayed healthy with no warnings for 24 continuous hours.")
    goal("no_fever", 86400, "No Fever", "No CPU temperature warnings recorded for 24 continuous hours.")
    goal("cpu_champion", 3600, "CPU Champion", "CPU usage stayed below 80% for 1 continuous hour.")
    goal("peaceful_night", 1800, "Peaceful Night", "Computer remained idle (CPU < 10%) for 30 continuous minutes.")
    goal("security_guardian", 900, "Security Guardian", "No security events detected across at least 15 minutes of monitoring.")
    goal("back_to_normal", 1, "Back to Normal", "Computer successfully recovered from a warning mood back to Happy.")
    goal("consistency", 3, "Consistency", "Maintained >= 80% healthy samples across at least 3 distinct days.")
}

function goal(id, t, name, text) { ids[++goals] = id; target[id] = t; title[id] = name; about[id] = text }
function seconds(ts) { gsub(/[-T:]/, " ", ts); return mktime(ts) }
function clean(s) { gsub(/["\\]/, "", s); return s }

# Text value of "key" in one JSON line
function field(line, key,    s) {
    if (!match(line, "\"" key "\": \"[^\"]*\"")) return ""
    s = substr(line, RSTART, RLENGTH); sub(/^[^:]*: "/, "", s); sub(/"$/, "", s)
    return s
}

# The last "max" items of a list, as JSON
function last_items(list, n, max, quote,    i, out) {
    for (i = (n > max) ? n - max + 1 : 1; i <= n; i++)
        out = out (out ? "," : "") "\n        " quote list[i] quote
    return "[" out (out ? "\n    " : "") "]"
}

{ sub(/\r$/, "") }

# ---- metrics.csv: one sample per line ----
kind == "csv" && /^[0-9]/ {
    n++; time[n] = seconds($1); stamp[n] = $1; cpu[n] = $5; temp[n] = $12
    ok = ($5 < 80 && $7 < 90 && $9 < 90 && $12 < 80)      # an empty temperature counts as 0
    healthy[n] = ok; if (ok) healthy_total++; else warnings++

    if (n == 1 || $5 > max_cpu) { max_cpu = $5 + 0; max_cpu_at = $1 }
    if (n == 1 || $7 > max_mem) { max_mem = $7 + 0; max_mem_at = $1 }
    if (n == 1 || $9 > max_disk) { max_disk = $9 + 0; max_disk_at = $1 }

    hour = substr($1, 12, 2); hour_sum[hour] += $5; hour_n[hour]++
    day = substr($1, 1, 10); if (!(day in day_n)) days++
    day_sum[day] += $5; day_n[day]++
}

# ---- mood_history.jsonl: one mood change per line ----
kind == "mood" && /^\{/ {
    mood_line[++changes] = $0; m = field($0, "mood"); t = seconds(field($0, "timestamp"))
    if (changes > 1 && t > last_time) spent[last_mood] += t - last_time
    if (!(m in spent)) spent[m] = 0
    if (m ~ /tired|hungry|feverish|volcano|worried|scared/) had_problem = 1
    if (m == "happy" && had_problem) recovered = 1
    last_mood = m; last_time = t
}

# ---- alerts.log ----
kind == "alert" && NF {
    alert_line[++alerts] = clean($0)
    if (/\[GUARD\]/) guard_line[++guards] = clean($0)
}

# ---- achievements that were already earned stay earned ----
kind == "state" {
    for (i = 1; i <= goals; i++) if ((t = field($0, ids[i])) != "") earned[ids[i]] = t
}

# Seconds since the last sample that broke the rule
function streak(rule,    i, gap, total) {
    for (i = n; i > 1; i--) {
        if (rule == "healthy" && !healthy[i]) break
        if (rule == "fever" && temp[i] >= 80) break
        if (rule == "cpu" && cpu[i] >= 80) break
        if (rule == "idle" && cpu[i] >= 10) break
        gap = time[i] - time[i - 1]
        total += (gap < 1) ? 1 : (gap > 60) ? 60 : gap    # do not count time when Mazbot was off
    }
    return total + 0
}

END {
    if (changes && now > last_time) spent[last_mood] += now - last_time
    common = "happy"; best = -1
    for (m in spent) {
        if (spent[m] > best) { best = spent[m]; common = m }
        durations = durations (durations ? ", " : "") "\"" m "\": " spent[m]
    }

    worst_hour = best_hour = worst_day = "Not enough data yet"; trend = "stable"
    summary = "Waiting for collector history to build pet memory."
    if (n) {
        for (h = 0; h < 24; h++) {
            hour = sprintf("%02d", h); if (!(hour in hour_n)) continue
            avg = hour_sum[hour] / hour_n[hour]
            text = sprintf("%02d:00–%02d:00 (avg CPU %.1f%%)", h, (h + 1) % 24, avg)
            if (high == "" || avg > high) { high = avg; worst_hour = text }
            if (low == "" || avg < low) { low = avg; best_hour = text }
        }
        # Worst day: the date with the highest average CPU
        for (day in day_n) {
            avg = day_sum[day] / day_n[day]
            if (top_day == "" || avg > top_day) {
                top_day = avg
                worst_day = strftime("%a %d %b", seconds(day "T12:00:00")) sprintf(" (avg CPU %.1f%%)", avg)
            }
        }
        # Trend: compare the first half of the samples with the second half
        if (n >= 6) {
            half = int(n / 2)
            for (i = 1; i <= n; i++) if (i <= half) a += cpu[i] / half; else b += cpu[i] / (n - half)
            if (b - a > 5) trend = "worsening"; else if (b - a < -5) trend = "improving"
        }
        summary = sprintf("Analyzed %d samples. Most common mood: %s. Peak CPU %.1f%% at %s; overall performance trend is %s.", \
            n, common, max_cpu, substr(max_cpu_at, 12, 8), trend)
    }

    # ---- achievements ----
    progress["healthy_day"] = streak("healthy")
    progress["no_fever"] = streak("fever")
    progress["cpu_champion"] = streak("cpu")
    progress["peaceful_night"] = streak("idle")
    progress["security_guardian"] = (n && !guards) ? time[n] - time[1] : 0
    progress["back_to_normal"] = recovered + 0
    progress["consistency"] = (n && healthy_total / n >= 0.8) ? days : 0

    for (i = 1; i <= goals; i++) {
        id = ids[i]
        if (!(id in earned) && progress[id] >= target[id]) earned[id] = updated
        pct = progress[id] / target[id] * 100; if (pct > 99.9) pct = 99.9
        if (id in earned) {
            pct = 100; unlocked++
            got = got (got ? ", " : "") "\"" title[id] "\""
            state = state (state ? ",\n" : "") "        \"" id "\": \"" earned[id] "\""
        }
        cards = cards (cards ? ",\n" : "") sprintf("        {\"id\": \"%s\", \"title\": \"%s\", \"description\": \"%s\", \"unlocked\": %s, \"unlocked_at\": %s, \"progress_value\": %.1f, \"target_value\": %d, \"progress_percent\": %.1f}", \
            id, title[id], about[id], (id in earned) ? "true" : "false", (id in earned) ? "\"" earned[id] "\"" : "null", progress[id], target[id], pct)
    }
    printf "{\n    \"unlocked\": {\n%s\n    }\n}\n", state > state_out
    printf "{\n    \"achievements\": [\n%s\n    ],\n    \"unlocked_count\": %d,\n    \"total_count\": %d,\n    \"updated_at\": \"%s\"\n}\n", \
        cards, unlocked, goals, updated > achievements_out

    # ---- memory ----
    printf "{\n    \"samples_count\": %d,\n    \"most_common_mood\": \"%s\",\n    \"mood_durations_seconds\": {%s},\n", n, common, durations > memory_out
    printf "    \"worst_period\": \"%s\",\n    \"worst_day\": \"%s\",\n    \"best_period\": \"%s\",\n", worst_hour, worst_day, best_hour > memory_out
    printf "    \"peak_cpu\": {\"value\": %s, \"timestamp\": \"%s\"},\n", n ? max_cpu : "null", max_cpu_at > memory_out
    printf "    \"peak_memory\": {\"value\": %s, \"timestamp\": \"%s\"},\n", n ? max_mem : "null", max_mem_at > memory_out
    printf "    \"lowest_disk_free\": {\"used_percent\": %s, \"timestamp\": \"%s\"},\n", n ? max_disk : "null", max_disk_at > memory_out
    printf "    \"warning_count\": %d,\n    \"warning_rate_percent\": %.1f,\n    \"performance_trend\": \"%s\",\n", warnings, n ? warnings / n * 100 : 0, trend > memory_out
    printf "    \"recent_mood_transitions\": %s,\n", last_items(mood_line, changes, 25, "") > memory_out
    printf "    \"recent_security_events\": %s,\n", last_items(guard_line, guards, 10, "\"") > memory_out
    printf "    \"recent_alerts_log\": %s,\n", last_items(alert_line, alerts, 15, "\"") > memory_out
    printf "    \"previous_achievements\": [%s],\n    \"summary\": \"%s\",\n    \"updated_at\": \"%s\"\n}\n", got, summary, updated > memory_out

    print "[Memory] " summary " Achievements: " unlocked + 0 "/" goals
}
