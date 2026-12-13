# shellcheck shell=bash
# Fallbacks for minimal systems without iproute2 / net-tools.
_proc_gateway() {
    local ifc dst gw _
    [[ -r /proc/net/route ]] || return 0
    while read -r ifc dst gw _; do
        if [[ $dst == 00000000 ]]; then
            printf '%d.%d.%d.%d (%s)' "0x${gw:6:2}" "0x${gw:4:2}" "0x${gw:2:2}" "0x${gw:0:2}" "$ifc"; return
        fi
    done < /proc/net/route
}
_proc_ports() { # listening TCP sockets bound to the wildcard address
    local f addr state _
    for f in /proc/net/tcp /proc/net/tcp6; do
        [[ -r $f ]] || continue
        while read -r _ addr _ state _; do
            [[ $state == 0A && ${addr%:*} =~ ^0+$ ]] && echo "$(( 16#${addr##*:} ))/tcp"
        done < "$f"
    done | sort -n -u | tr '\n' ' '
}

mod_network() {
    local gw="" ips="" public="" errs=0 f
    if have ip; then
        gw=$(ip route show default 2>/dev/null | awk 'NR==1{print $3" ("$5")"}')
        ips=$(ip -o -4 addr show scope global 2>/dev/null | awk '{print $2":"$4}' | tr '\n' ' ')
    elif have route; then
        gw=$(route -n get default 2>/dev/null | awk '/gateway:/{print $2}')
        ips=$(ifconfig 2>/dev/null | awk '/inet /&&$2!~/^127/{print $2}' | tr '\n' ' ')
    fi
    [[ -n $ips ]] || ips=$(hostname -I 2>/dev/null)
    [[ -n $gw ]] || gw=$(_proc_gateway)
    add INFO network.ip "$(t "IPv4 addresses" "Adresses IPv4")" "${ips:-?}"
    if [[ -z $gw ]] && ! have ip && ! have route && [[ ! -r /proc/net/route ]]; then
        add SKIP network.gateway "$(t "Default route" "Route par défaut")" "$(t "no tool to read routes" "aucun outil pour lire les routes")"
    elif [[ -n $gw ]]; then add OK network.gateway "$(t "Default route" "Route par défaut")" "$gw"
    else add WARN network.gateway "$(t "Default route" "Route par défaut")" "$(t "not found" "introuvable")" "" "ip route"; fi

    if [[ -n $DNS_TEST ]] && have getent; then
        if run_t getent hosts "$DNS_TEST" >/dev/null 2>&1; then add OK network.dns "DNS ($DNS_TEST)" "$(t resolves résolu)"
        else add CRIT network.dns "DNS ($DNS_TEST)" "$(t "resolution failed" "échec de résolution")" "" "cat /etc/resolv.conf"; fi
    fi

    if have ss; then
        public=$(ss -tulnH 2>/dev/null | awk '$5 ~ /^(0\.0\.0\.0|\*|\[::\]):/ {n=split($5,a,":"); print a[n]"/"$1}' | sort -t/ -k1 -n -u | tr '\n' ' ')
    elif have netstat && is_linux; then
        public=$(netstat -tuln 2>/dev/null | awk '$4 ~ /^(0\.0\.0\.0|:::)/ {n=split($4,a,":"); print a[n]"/"$1}' | sort -u | tr '\n' ' ')
    elif have sockstat; then
        public=$(sockstat -46l 2>/dev/null | awk '$6 ~ /^\*:/ {split($6,a,":"); print a[2]"/"$5}' | sort -u | tr '\n' ' ')
    elif [[ -r /proc/net/tcp ]]; then
        public=$(_proc_ports)
    else
        add SKIP network.ports "$(t "Listening ports" "Ports en écoute")" "ss/netstat/sockstat $(t missing absents)"
        public=skip
    fi
    [[ $public != skip ]] && add INFO network.ports "$(t "Ports open on all interfaces" "Ports ouverts sur toutes interfaces")" "${public:-$(t none aucun)}"

    for f in /sys/class/net/*/statistics/{rx,tx}_errors; do
        [[ -r $f && $f != */lo/* ]] && errs=$(( errs + $(< "$f") ))
    done
    if [[ -d /sys/class/net ]]; then
        add "$(level "$errs" 100 10000)" network.errors "$(t "Interface errors (since boot)" "Erreurs d'interface (depuis boot)")" "$errs" "" "ip -s link"
    fi
}
