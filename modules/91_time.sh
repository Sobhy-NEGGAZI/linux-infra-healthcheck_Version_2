# shellcheck shell=bash
mod_time() {
    local v="" title; title=$(t "Clock synchronised" "Horloge synchronisée")
    if have timedatectl; then v=$(run_t timedatectl show -p NTPSynchronized --value 2>/dev/null) || v=""; fi
    if [[ -z $v ]] && have chronyc; then
        if run_t chronyc tracking 2>/dev/null | grep -q 'Leap status *: Normal'; then v=yes; else v=no; fi
    fi
    if [[ -z $v ]] && have ntpstat; then if run_t ntpstat >/dev/null 2>&1; then v=yes; else v=no; fi; fi
    case $v in
        yes) add OK time.sync "$title" "$(t yes oui)" ;;
        no)  add WARN time.sync "$title" "$(t no non)" "" "timedatectl set-ntp true / chronyd" ;;
        *)   add SKIP time.sync "$title" "$(t "no NTP tool found" "aucun outil NTP détecté")" ;;
    esac
}
