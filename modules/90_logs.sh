# shellcheck shell=bash
mod_logs() {
    local out n oom title; title=$(t "Journal errors (24h)" "Erreurs du journal (24 h)")
    if have journalctl && out=$(run_t journalctl -q -p err --since "-24h" --no-pager -o cat 2>/dev/null) && { is_root || [[ -n $out ]]; }; then
        n=$(awk 'NF{c++} END{print c+0}' <<<"$out")
        METRICS[log_errors]=$n
        add "$(level "$n" "$LOG_WARN" "$LOG_CRIT")" logs.errors "$title" "$n" "" "journalctl -p err --since -24h"
        oom=$(run_t journalctl -q -k --since "-24h" --no-pager -o cat 2>/dev/null | grep -ci 'out of memory' || true)
    elif out=$(run_t dmesg 2>/dev/null); then
        add SKIP logs.errors "$title" "$(t "journal not readable" "journal illisible")"
        oom=$(grep -ci 'out of memory' <<<"$out" || true)
    else
        add SKIP logs.errors "$title" "$(t "no readable log source (try sudo)" "aucun journal lisible (essayez sudo)")"
        return
    fi
    if (( oom > 0 )); then add CRIT logs.oom "$(t "Out-of-memory kills" "Processus tués (OOM)")" "$oom" "" "journalctl -k | grep -i 'out of memory'"
    else add OK logs.oom "$(t "Out-of-memory kills" "Processus tués (OOM)")" "0"; fi
}
