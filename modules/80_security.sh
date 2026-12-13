# shellcheck shell=bash
# First value wins, as in sshd. Match blocks are conditional and are ignored.
_sshd_value() {
    local key=$1 dir=${SSH_DIR:-/etc/ssh} f files=()
    for f in "$dir"/sshd_config.d/*.conf "$dir"/sshd_config; do [[ -r $f ]] && files+=("$f"); done
    (( ${#files[@]} )) || return 1
    for f in "${files[@]}"; do
        awk -v k="$key" 'tolower($1)=="match"{exit} tolower($1)==tolower(k){print tolower($2); exit}' "$f"
    done | head -n1
}

mod_security() {
    local v out uid0 empty n dir=${SSH_DIR:-/etc/ssh}
    if [[ -r $dir/sshd_config ]]; then
        v=$(_sshd_value PermitRootLogin); v=${v:-prohibit-password}
        if [[ $v == yes ]]; then add CRIT security.ssh_root "SSH PermitRootLogin" "$v" "" "PermitRootLogin no"
        else add OK security.ssh_root "SSH PermitRootLogin" "$v"; fi
        v=$(_sshd_value PasswordAuthentication); v=${v:-yes}
        if [[ $v == yes ]]; then add WARN security.ssh_password "SSH PasswordAuthentication" "$v" "" "$(t "Prefer keys: PasswordAuthentication no" "Préférez les clés : PasswordAuthentication no")"
        else add OK security.ssh_password "SSH PasswordAuthentication" "$v"; fi
    else
        add SKIP security.ssh "SSH" "$(t "no readable sshd_config" "sshd_config absent ou illisible")"
    fi

    uid0=$(awk -F: '$3==0 && $1!="root" && $1!="toor"{print $1}' /etc/passwd 2>/dev/null | tr '\n' ' ')
    if [[ -n $uid0 ]]; then add CRIT security.uid0 "$(t "Extra UID 0 accounts" "Comptes UID 0 supplémentaires")" "$uid0" "" "/etc/passwd"
    else add OK security.uid0 "$(t "Extra UID 0 accounts" "Comptes UID 0 supplémentaires")" "$(t none aucun)"; fi

    if [[ -r /etc/shadow ]]; then
        empty=$(awk -F: '$2==""{print $1}' /etc/shadow | tr '\n' ' ')
        if [[ -n $empty ]]; then add CRIT security.empty_pw "$(t "Accounts without password" "Comptes sans mot de passe")" "$empty" "" "passwd -l <user>"
        else add OK security.empty_pw "$(t "Accounts without password" "Comptes sans mot de passe")" "$(t none aucun)"; fi
    else
        add SKIP security.empty_pw "$(t "Accounts without password" "Comptes sans mot de passe")" "$(t "needs root" "nécessite root")"
    fi

    local fw="" fwt; fwt=$(t "Host firewall" "Pare-feu local")
    if have firewall-cmd && run_t firewall-cmd --state >/dev/null 2>&1; then fw="firewalld"
    elif is_root; then
        if have ufw && run_t ufw status 2>/dev/null | grep -q '^Status: active'; then fw=ufw
        elif have nft && run_t nft list ruleset 2>/dev/null | grep -E 'drop|reject' >/dev/null; then fw=nftables
        elif have iptables && run_t iptables -S 2>/dev/null | grep -qE '(DROP|REJECT)'; then fw=iptables
        elif have pfctl && run_t pfctl -s info 2>/dev/null | grep -q 'Status: Enabled'; then fw=pf
        else fw=none; fi
    fi
    case $fw in
        "")   add SKIP security.firewall "$fwt" "$(t "needs root" "nécessite root")" ;;
        none) add WARN security.firewall "$fwt" "$(t "no filtering rules detected" "aucune règle de filtrage détectée")" "$(t "A cloud or network firewall may protect this host." "Un pare-feu réseau ou cloud protège peut-être cet hôte.")" "ufw enable / firewalld / nftables" ;;
        *)    add OK security.firewall "$fwt" "$fw" ;;
    esac

    if have getenforce; then
        v=$(getenforce 2>/dev/null)
        if [[ $v == Enforcing ]]; then add OK security.mac "SELinux" "$v"; else add WARN security.mac "SELinux" "$v" "" "setenforce 1; /etc/selinux/config"; fi
    elif [[ -r /sys/module/apparmor/parameters/enabled ]]; then
        if [[ $(< /sys/module/apparmor/parameters/enabled) == Y ]]; then add OK security.mac "AppArmor" "$(t enabled activé)"
        else add WARN security.mac "AppArmor" "$(t disabled désactivé)"; fi
    else
        add INFO security.mac "SELinux / AppArmor" "$(t "not detected" "non détecté")"
    fi

    out=$(run_t find /etc -xdev -type f -perm -0002 2>/dev/null | head -n 5 | tr '\n' ' ')
    if [[ -n $out ]]; then add CRIT security.world_writable "$(t "World-writable files in /etc" "Fichiers /etc modifiables par tous")" "$out" "" "chmod o-w <file>"
    else add OK security.world_writable "$(t "World-writable files in /etc" "Fichiers /etc modifiables par tous")" "$(t none aucun)"; fi

    local log="" title; title=$(t "Failed SSH logins (24h)" "Échecs de connexion SSH (24 h)")
    if have journalctl && log=$(run_t journalctl -q --since "-24h" -t sshd -t sshd-session --no-pager 2>/dev/null) && { is_root || [[ -n $log ]]; }; then :
    elif [[ -r /var/log/auth.log ]]; then log=$(tail -n 5000 /var/log/auth.log); title=$(t "Failed SSH logins (recent log)" "Échecs SSH (journal récent)")
    elif [[ -r /var/log/secure ]]; then log=$(tail -n 5000 /var/log/secure); title=$(t "Failed SSH logins (recent log)" "Échecs SSH (journal récent)")
    else add SKIP security.bruteforce "$title" "$(t "no readable auth log (try sudo)" "journal d'authentification illisible (essayez sudo)")"; return; fi
    n=$(grep -cE 'Failed (password|publickey)|Invalid user' <<<"$log" || true)
    METRICS[ssh_failed]=$n
    add "$(level "$n" 50 500)" security.bruteforce "$title" "$n" "" "fail2ban; AllowUsers; VPN"
}
