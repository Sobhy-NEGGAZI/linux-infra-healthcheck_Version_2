# shellcheck shell=bash
# Uses the package cache already on disk: nothing is downloaded or installed.
mod_updates() {
    local mgr="" out="" rc=0 n="" sec=""
    local title; title=$(t "Pending updates" "Mises à jour en attente")
    if have apt-get; then
        mgr=apt; out=$(CMD_TIMEOUT=60 run_t apt-get -s -o Debug::NoLocking=1 upgrade 2>/dev/null) || rc=$?
        (( rc == 0 )) && { n=$(grep -c '^Inst' <<<"$out" || true); sec=$(grep -ci '^Inst.*security' <<<"$out" || true); }
    elif have dnf; then
        mgr=dnf; out=$(CMD_TIMEOUT=60 run_t dnf -C -q check-update 2>/dev/null) || rc=$?
        if (( rc == 0 )); then n=0; elif (( rc == 100 )); then n=$(awk '/^Obsoleting/{exit} NF==3{c++} END{print c+0}' <<<"$out"); fi
    elif have zypper; then
        mgr=zypper; out=$(run_t zypper --non-interactive --no-refresh list-updates 2>/dev/null) || rc=$?
        (( rc == 0 )) && n=$(grep -c '^v ' <<<"$out" || true)
    elif have apk; then
        mgr=apk; out=$(run_t apk version -l '<' 2>/dev/null) || rc=$?
        (( rc == 0 )) && n=$(grep -c ' < ' <<<"$out" || true)
    elif have pacman; then
        mgr=pacman; out=$(run_t pacman -Qu 2>/dev/null) || true
        n=$(awk 'NF{c++} END{print c+0}' <<<"$out")
    elif have pkg; then
        mgr=pkg; out=$(run_t pkg version -vRL= 2>/dev/null) || rc=$?
        (( rc == 0 )) && n=$(awk 'NF{c++} END{print c+0}' <<<"$out")
    fi
    if [[ -z $n ]]; then
        add SKIP updates.pending "$title" "$(t "could not query the package manager" "gestionnaire de paquets non interrogeable")"
        return
    fi
    METRICS[updates_pending]=$n
    if [[ -n $sec ]] && (( sec > 0 )); then
        add WARN updates.pending "$title" "$n ($sec $(t security sécurité)) [$mgr]" "" "apt-get update && apt-get upgrade"
    elif (( n > 0 )); then
        add "$( (( n > 50 )) && echo WARN || echo INFO )" updates.pending "$title" "$n [$mgr]" "" "$(t "Plan a patch window." "Planifiez les correctifs.")"
    else
        add OK updates.pending "$title" "0 [$mgr] ($(t "local cache" "cache local"))"
    fi
}
