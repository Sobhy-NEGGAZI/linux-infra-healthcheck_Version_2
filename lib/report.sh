# shellcheck shell=bash
# report.sh — JSON, CSV, Markdown, Prometheus, HTML exporters and history.

json_str() {
    local s=$1
    s=${s//\\/\\\\}; s=${s//\"/\\\"}
    s=${s//</\\u003c}; s=${s//>/\\u003e}; s=${s//&/\\u0026}   # safe inside <script>
    printf '"%s"' "${s//[[:cntrl:]]/}"
}

# One run = one compact JSON object on a single line.
to_json() {
    local row mod st id title value detail hint sep="" k mount pct size used
    printf '{"scope":"%s",' "$SCOPE"
    printf '"version":%s,"host":%s,"os":%s,"kernel":%s,"epoch":%s,"date":%s,"status":"%s","score":%s,' \
        "$(json_str "$VERSION")" "$(json_str "$HOST_NAME")" "$(json_str "$OS_NAME")" "$(json_str "$(uname -r)")" \
        "$RUN_EPOCH" "$(json_str "$RUN_DATE")" "$(overall_status)" "$(score)"
    printf '"counts":{"OK":%d,"WARN":%d,"CRIT":%d,"INFO":%d,"SKIP":%d},"metrics":{' \
        "${COUNT[OK]}" "${COUNT[WARN]}" "${COUNT[CRIT]}" "${COUNT[INFO]}" "${COUNT[SKIP]}"
    for k in "${!METRICS[@]}"; do
        [[ ${METRICS[$k]} =~ ^[0-9]+(\.[0-9]+)?$ ]] || continue
        printf '%s"%s":%s' "$sep" "$k" "${METRICS[$k]}"; sep=,
    done
    printf '},"filesystems":['; sep=""
    for row in "${FS_ROWS[@]}"; do
        IFS=$US read -r mount pct size used <<<"$row"
        printf '%s{"mount":%s,"pct":%d,"size_kb":%d,"used_kb":%d}' "$sep" "$(json_str "$mount")" "$pct" "$size" "$used"; sep=,
    done
    printf '],"checks":['; sep=""
    for row in "${RESULTS[@]}"; do
        IFS=$US read -r mod st id title value detail hint <<<"$row"
        printf '%s{"module":"%s","module_title":%s,"status":"%s","id":%s,"title":%s,"value":%s,"detail":%s,"hint":%s}' \
            "$sep" "$mod" "$(json_str "$(module_title "$mod")")" "$st" "$(json_str "$id")" "$(json_str "$title")" \
            "$(json_str "$value")" "$(json_str "$detail")" "$(json_str "$hint")"; sep=,
    done
    printf ']}\n'
}

# Quote every field and neutralise spreadsheet formulas.
csv_field() {
    local s=$1
    [[ $s == [=+@-]* ]] && s="'$s"
    printf '"%s"' "${s//\"/\"\"}"
}

to_csv() {
    local row mod st id title value detail hint
    echo "date,host,module,status,id,title,value"
    for row in "${RESULTS[@]}"; do
        IFS=$US read -r mod st id title value detail hint <<<"$row"
        printf '%s,%s,%s,%s,%s,%s,%s\n' "$(csv_field "$RUN_DATE")" "$(csv_field "$HOST_NAME")" "$mod" "$st" \
            "$(csv_field "$id")" "$(csv_field "$title")" "$(csv_field "$value")"
    done
}

to_markdown() {
    local row mod st id title value detail hint last=""
    printf '# %s — %s\n\n%s · %s · **%s %s/100**\n' "$(t "Health report" "Rapport de santé")" "$HOST_NAME" "$RUN_DATE" "$OS_NAME" "$(t Score Score)" "$(score)"
    for row in "${RESULTS[@]}"; do
        IFS=$US read -r mod st id title value detail hint <<<"$row"
        if [[ $mod != "$last" ]]; then
            printf '\n## %s\n\n| %s | %s | %s |\n|---|---|---|\n' "$(module_title "$mod")" "$(t Status État)" "$(t Check Contrôle)" "$(t Value Valeur)"
            last=$mod
        fi
        value=${value//|/\\|}; value=${value//</&lt;}; title=${title//|/\\|}
        printf '| %s | %s | %s |\n' "$st" "$title" "$value"
    done
}

# Text format for node_exporter's textfile collector.
to_prometheus() {
    local k row mount pct size used
    echo "# HELP healthcheck_score Health score from 0 to 100."
    echo "# TYPE healthcheck_score gauge"
    echo "healthcheck_score $(score)"
    echo "# TYPE healthcheck_checks gauge"
    for k in OK WARN CRIT INFO SKIP; do echo "healthcheck_checks{status=\"$k\"} ${COUNT[$k]}"; done
    for k in "${!METRICS[@]}"; do
        echo "# TYPE healthcheck_$k gauge"
        echo "healthcheck_$k ${METRICS[$k]}"
    done
    echo "# TYPE healthcheck_filesystem_used_percent gauge"
    for row in "${FS_ROWS[@]}"; do
        IFS=$US read -r mount pct size used <<<"$row"
        mount=${mount//\\/\\\\}; mount=${mount//\"/\\\"}
        echo "healthcheck_filesystem_used_percent{mount=\"$mount\"} $pct"
    done
    echo "# TYPE healthcheck_last_run_timestamp_seconds gauge"
    echo "healthcheck_last_run_timestamp_seconds $RUN_EPOCH"
}

# history.jsonl holds the last $KEEP runs; runs/YYYY/MM/DD/ archives each one.
save_history() {
    local dir=$1 line=$2 day tmp
    day=$(date +%Y/%m/%d)
    mkdir -p "$dir/runs/$day" || return 1
    printf '%s\n' "$line" > "$dir/runs/$day/$(date +%H%M%S)-$$.json"
    (
        have flock && flock -w 10 9
        printf '%s\n' "$line" >> "$dir/history.jsonl"
        tmp=$(mktemp "$dir/.hist.XXXXXX") && tail -n "$KEEP" "$dir/history.jsonl" > "$tmp" && mv "$tmp" "$dir/history.jsonl"
    ) 9>"$dir/.lock"
}

load_trend() {
    local dir=$1 s
    SCORE_TREND=()
    [[ -r $dir/history.jsonl ]] || return 0
    while IFS= read -r s; do SCORE_TREND+=("$s"); done < <(grep -F "{\"scope\":\"$SCOPE\"," "$dir/history.jsonl" | grep -F "\"host\":$(json_str "$HOST_NAME")," | sed -n 's/.*"status":"[A-Z]*","score":\([0-9]\{1,3\}\),.*/\1/p' | tail -n 30)
}

# write_html FILE CURRENT_JSON [HISTORY_DIR] — self-contained, works offline.
write_html() {
    local out=$1 current=$2 dir=${3:-} line first=1 tmp
    mkdir -p "$(dirname "$out")" || return 1
    tmp=$(mktemp "$out.XXXXXX") || return 1
    {
        while IFS= read -r line || [[ -n $line ]]; do
            case $line in
                __DATA__)
                    printf '['
                    if [[ -n $dir && -s $dir/history.jsonl ]]; then
                        while IFS= read -r line; do
                            [[ $line == '{'*'}' ]] || continue      # skip truncated lines
                            (( first )) || printf ','
                            printf '%s\n' "$line"; first=0
                        done < "$dir/history.jsonl"
                    else
                        printf '%s' "$current"
                    fi
                    printf ']\n' ;;
                *) printf '%s\n' "${line//__LANG__/$UI_LANG}" ;;
            esac
        done < "$APP_DIR/lib/dashboard.html"
    } > "$tmp" && mv "$tmp" "$out"
}

# Opt-in alert: sends only host, status, score and failing check titles.
send_webhook() {
    local url=$1 row mod st id title value detail hint msg
    have curl || { echo "healthcheck: curl is required for --webhook" >&2; return 1; }
    msg="[$(overall_status)] $HOST_NAME - score $(score)/100"
    for row in "${RESULTS[@]}"; do
        IFS=$US read -r mod st id title value detail hint <<<"$row"
        [[ $st == WARN || $st == CRIT ]] && msg+=" | $st: $title"
    done
    # "text" is read by Slack/Mattermost/Teams, "content" by Discord.
    printf '{"text":%s,"content":%s}' "$(json_str "$msg")" "$(json_str "${msg:0:1900}")" |
        curl -fsS -m 10 -H 'Content-Type: application/json' --data-binary @- "$url" >/dev/null
}
