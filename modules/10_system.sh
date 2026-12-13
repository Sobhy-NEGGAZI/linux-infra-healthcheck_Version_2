# shellcheck shell=bash
mod_system() {
    local up="" secs virt
    add INFO system.os "$(t "Operating system" "Système d'exploitation")" "$OS_NAME"
    add INFO system.kernel "$(t "Kernel" "Noyau")" "$(uname -r) ($(uname -m))"
    if [[ -r /proc/uptime ]]; then
        read -r secs _ < /proc/uptime; secs=${secs%.*}
        METRICS[uptime_seconds]=$secs
        up="$(( secs / 86400 ))$(t d j) $(( secs % 86400 / 3600 ))h $(( secs % 3600 / 60 ))m"
    else
        up=$(uptime 2>/dev/null | sed 's/.*up *//; s/, *[0-9]* user.*//')
    fi
    add INFO system.uptime "$(t "Uptime" "Disponibilité")" "${up:-?}"
    if have systemd-detect-virt; then
        virt=$(systemd-detect-virt 2>/dev/null) || true
        add INFO system.virt "$(t "Virtualisation" "Virtualisation")" "${virt:-none}"
    fi
    if [[ -e /var/run/reboot-required ]]; then
        add WARN system.reboot "$(t "Reboot required" "Redémarrage requis")" "$(t yes oui)" "" "$(t "Schedule a reboot in a maintenance window." "Planifiez un redémarrage en fenêtre de maintenance.")"
    elif have needs-restarting && ! run_t needs-restarting -r >/dev/null 2>&1; then
        add WARN system.reboot "$(t "Reboot required" "Redémarrage requis")" "$(t yes oui)" "" "needs-restarting -r"
    else
        add OK system.reboot "$(t "Reboot required" "Redémarrage requis")" "$(t "no flag found" "aucun signal détecté")"
    fi
}
