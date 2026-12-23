# Brain: predict the next 30 minutes from the last lines of metrics.csv.
# Idea: recent average + trend. The trend fades by 3% at every future sample,
# so a short spike is not stretched into 100%.

BEGIN {
    FS = ","
    WINDOW = 12            # samples used for the recent average and trend
    FORECAST = 30 * 60     # seconds ahead
    DAMPING = 0.97         # the trend keeps 97% of its strength each sample

    # name, CSV column, threshold, mood, title
    add("cpu", 5, 80, "tired", "High CPU usage expected")
    add("disk", 9, 90, "hungry", "Disk space running low")
    add("memory", 7, 90, "worried", "High memory usage expected")
    add("temp", 12, 80, "feverish", "High CPU temperature expected")
}

function add(name, column, limit, mood, title) {
    names[++metrics] = name; col[name] = column; lim[name] = limit
    moods[name] = mood; titles[name] = title
}

# "2026-12-23T01:00:00" -> seconds
function seconds(ts) { gsub(/[-T:]/, " ", ts); return mktime(ts) }

# Usual time between two samples: the middle value, so one long gap is ignored
function sample_seconds(    i, j, k, g, gap) {
    for (i = rows - WINDOW + 1; i <= rows; i++) {
        if (i < 2) continue
        g = seconds(time[i]) - seconds(time[i - 1])
        if (g <= 0) continue
        for (j = ++k; j > 1 && gap[j - 1] > g; j--) gap[j] = gap[j - 1]
        gap[j] = g
    }
    return k ? gap[int(k / 2) + 1] : 6
}

# Slope of the straight line that fits the last samples best (least squares)
function slope_of(name, first, last,    i, n, xm, ym, top, bottom) {
    n = last - first + 1
    if (n < 2) return 0
    for (i = first; i <= last; i++) ym += value[name, i] / n
    xm = (first + last) / 2
    for (i = first; i <= last; i++) {
        top += (i - xm) * (value[name, i] - ym)
        bottom += (i - xm) ^ 2
    }
    return top / bottom
}

{ sub(/\r$/, "") }
$1 !~ /^[0-9]/ { next }      # skip the header line
{
    time[++rows] = $1
    for (m = 1; m <= metrics; m++) {
        name = names[m]
        if ($(col[name]) != "") { value[name, ++count[name]] = $(col[name]); sum[name] += $(col[name]) }
    }
}

END {
    mood = "happy"
    if (rows < 3) {
        prediction = "Learning normal baseline"
        reason = "Collected " rows + 0 " sample(s) so far; waiting for more history."
    } else {
        steps = int(FORECAST / sample_seconds() + 0.5)
        trend_steps = DAMPING * (1 - DAMPING ^ steps) / (1 - DAMPING)   # 0.97 + 0.97^2 + ...

        for (m = 1; m <= metrics; m++) {
            name = names[m]; n = count[name]
            if (!n) continue
            first = (n > WINDOW) ? n - WINDOW + 1 : 1
            recent = 0
            for (i = first; i <= n; i++) recent += value[name, i] / (n - first + 1)
            normal[name] = sum[name] / n
            slope = slope_of(name, first, n)
            future = recent + slope * trend_steps
            top = (name == "temp") ? 130 : 100
            if (future < 0) future = 0
            if (future > top) future = top

            baseline = baseline sprintf("%s\n        \"%s\": {\"normal_avg\": %.1f, \"recent_avg\": %.1f, \"slope_per_step\": %.3f, \"projected_30m\": %.1f}", \
                (baseline ? "," : ""), name, normal[name], recent, slope, future)

            # Warn when the forecast crosses the limit; keep the worst crossing
            over = future - lim[name]
            if (over >= 0 && (slope > 0.05 || recent >= lim[name] * 0.9) && (mood == "happy" || over > worst)) {
                worst = over; mood = moods[name]; prediction = titles[name]
                unit = (name == "temp") ? "°C" : "%"
                reason = sprintf("%s recent average is %.1f%s (baseline %.1f%s) with a trend of %+.2f per sample, projected to reach %.1f%s within 30 minutes.", \
                    toupper(name), recent, unit, normal[name], unit, slope, future, unit)
            }
        }
        if (mood == "happy") {
            prediction = "System looks stable"
            reason = sprintf("Learned baseline: CPU %.1f%%, Memory %.1f%%, Disk %.1f%%. No metric is trending toward warning thresholds in the next 30 minutes.", \
                normal["cpu"], normal["memory"], normal["disk"])
        }
    }

    printf "{\n    \"prediction\": \"%s\",\n    \"reason\": \"%s\",\n    \"predicted_mood\": \"%s\",\n", prediction, reason, mood
    printf "    \"time_window\": \"30 minutes\",\n    \"baseline\": {%s\n    },\n", baseline
    printf "    \"samples_analyzed\": %d,\n    \"updated_at\": \"%s\"\n}\n", rows, updated
}
