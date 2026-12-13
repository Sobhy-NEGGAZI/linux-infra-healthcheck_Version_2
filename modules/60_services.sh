# shellcheck shell=bash
mod_services() {
    local state failed n s
    local title; title=$(t "Failed systemd units" "Unités systemd en échec")
    if have systemctl; then
        state=$(run_t systemctl is-system-running 2>/dev/null) || true
        if [[ -z $state || $state == offline || $state == unknown ]]; then
            add SKIP services.failed "$title" "$(t "systemd is not running here" "systemd n'est pas actif ici")"
        else
            # `systemctl --failed` exits 0 even with failures: count the lines.
            failed=$(run_t systemctl list-units --state=failed --no-legend --plain --no-pager 2>/dev/null | awk '{print $1}')
            n=$(awk 'NF{c++} END{print c+0}' <<<"$failed")
            METRICS[failed_units]=$n
            if (( n > 0 )); then add CRIT services.failed "$title" "$n: $(tr '\n' ' ' <<<"$failed")" "" "systemctl status <unit>; journalctl -u <unit> -e"
            else add OK services.failed "$title" "0"; fi
        fi
        for s in $SERVICES; do
            if run_t systemctl is-active --quiet "$s" 2>/dev/null; then add OK "services.$s" "Service $s" "active"
            else add CRIT "services.$s" "Service $s" "$(t inactive inactif)" "" "systemctl status $s"; fi
        done
    elif have rc-status; then
        failed=$(run_t rc-status --crashed 2>/dev/null | tr '\n' ' ')
        if [[ -n ${failed// /} ]]; then add CRIT services.failed "$(t "Crashed OpenRC services" "Services OpenRC plantés")" "$failed" "" "rc-service <name> status"
        else add OK services.failed "$(t "Crashed OpenRC services" "Services OpenRC plantés")" "0"; fi
        for s in $SERVICES; do
            if run_t rc-service "$s" status >/dev/null 2>&1; then add OK "services.$s" "Service $s" "started"
            else add CRIT "services.$s" "Service $s" "$(t stopped arrêté)"; fi
        done
    elif have service; then
        add SKIP services.failed "$title" "$(t "no systemd / OpenRC" "ni systemd ni OpenRC")"
        for s in $SERVICES; do
            if run_t service "$s" status >/dev/null 2>&1; then add OK "services.$s" "Service $s" "running"
            else add CRIT "services.$s" "Service $s" "$(t stopped arrêté)"; fi
        done
    else
        add SKIP services.failed "$title" "$(t "no service manager found" "aucun gestionnaire de services")"
    fi
}
