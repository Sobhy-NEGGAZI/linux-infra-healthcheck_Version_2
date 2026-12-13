# shellcheck shell=bash
# ui.sh — terminal rendering (colors, gauges, sections, summary).

ui_init() {
    local color=$1 ascii=$2
    C_R="" C_B="" C_D="" C_OK="" C_WARN="" C_CRIT="" C_INFO="" C_ACC=""
    if [[ $color == always || ( $color == auto && -t 1 && -z ${NO_COLOR:-} && ${TERM:-dumb} != dumb ) ]]; then
        C_R=$'\e[0m' C_B=$'\e[1m' C_D=$'\e[2m'
        C_OK=$'\e[32m' C_WARN=$'\e[33m' C_CRIT=$'\e[31m' C_INFO=$'\e[36m' C_ACC=$'\e[34m'
    fi
    if (( ascii == 0 )) && [[ ${ORIG_CTYPE:-} =~ [Uu][Tt][Ff]-?8 ]]; then
        G_FULL="█" G_EMPTY="░" G_H="─" G_TL="╭" G_TR="╮" G_BL="╰" G_BR="╯" G_V="│"
        I_OK="✔" I_WARN="▲" I_CRIT="✖" I_INFO="●" I_SKIP="○"
        SPARK=(▁ ▂ ▃ ▄ ▅ ▆ ▇ █)
    else
        G_FULL="#" G_EMPTY="." G_H="-" G_TL="+" G_TR="+" G_BL="+" G_BR="+" G_V="|"
        I_OK="+" I_WARN="!" I_CRIT="x" I_INFO="i" I_SKIP="-"
        SPARK=('_' '.' ':' '-' '=' '+' '*' '#')
    fi
    local cols=${COLUMNS:-0}
    (( cols > 0 )) || cols=$(tput cols 2>/dev/null || echo 80)
    WIDTH=$(( cols > 100 ? 100 : (cols < 60 ? 60 : cols) ))
}

repeat() { local i out=""; for ((i = 0; i < $2; i++)); do out+=$1; done; printf '%s' "$out"; }

# pad STRING WIDTH — character-aware (printf pads bytes, which breaks accents).
pad() {
    local s=$1 w=$2
    (( ${#s} > w )) && s="${s:0:w-1}~"
    printf '%s%*s' "$s" $(( w - ${#s} )) ""
}

status_color() { case $1 in OK) printf '%s' "$C_OK";; WARN) printf '%s' "$C_WARN";; CRIT) printf '%s' "$C_CRIT";; INFO) printf '%s' "$C_INFO";; *) printf '%s' "$C_D";; esac; }
status_icon()  { case $1 in OK) printf '%s' "$I_OK";; WARN) printf '%s' "$I_WARN";; CRIT) printf '%s' "$I_CRIT";; INFO) printf '%s' "$I_INFO";; *) printf '%s' "$I_SKIP";; esac; }

# gauge PCT WIDTH STATUS
gauge() {
    local pct=$1 w=$2 n
    (( pct > 100 )) && pct=100
    n=$(( (pct * w + 50) / 100 ))
    printf '%s%s%s%s%s' "$(status_color "$3")" "$(repeat "$G_FULL" "$n")" "$C_D" "$(repeat "$G_EMPTY" $(( w - n )))" "$C_R"
}

# sparkline of integers 0-100
sparkline() {
    local v out=""
    for v in "$@"; do out+=${SPARK[$(( v * 7 / 100 ))]}; done
    printf '%s' "$out"
}

module_title() {
    case $1 in
        system)     t "System" "Système" ;;
        cpu)        t "CPU & load" "CPU & charge" ;;
        memory)     t "Memory" "Mémoire" ;;
        disk)       t "Storage" "Stockage" ;;
        processes)  t "Processes" "Processus" ;;
        services)   t "Services" "Services" ;;
        network)    t "Network" "Réseau" ;;
        security)   t "Security" "Sécurité" ;;
        updates)    t "Updates" "Mises à jour" ;;
        logs)       t "Logs" "Journaux" ;;
        time)       t "Time sync" "Synchro horaire" ;;
        certs)      t "TLS certificates" "Certificats TLS" ;;
        containers) t "Containers" "Conteneurs" ;;
        backup)     t "Backups" "Sauvegardes" ;;
        *)          printf '%s' "$1" ;;
    esac
}

banner() {
    local inner=$(( WIDTH - 2 )) line
    printf '%s%s%s%s%s\n' "$C_ACC" "$G_TL" "$(repeat "$G_H" $inner)" "$G_TR" "$C_R"
    for line in "LINUX / UNIX INFRA HEALTH CHECK  v$VERSION" \
                "Author: Sobhy NEGGAZI  |  github.com/Sobhy-NEGGAZI" \
                "$(t Host Hôte): $HOST_NAME   |   $RUN_DATE" \
                "$OS_NAME  |  $(uname -s) $(uname -r)"; do
        printf '%s%s%s %s%s%s %s%s%s\n' "$C_ACC" "$G_V" "$C_R" "$C_B" "$(pad "$line" $(( inner - 2 )))" "$C_R" "$C_ACC" "$G_V" "$C_R"
    done
    printf '%s%s%s%s%s\n' "$C_ACC" "$G_BL" "$(repeat "$G_H" $inner)" "$G_BR" "$C_R"
}

render_terminal() {
    local quiet=$1 row mod st id title value detail hint last="" name sc
    banner
    for row in "${RESULTS[@]}"; do
        IFS=$US read -r mod st id title value detail hint <<<"$row"
        (( quiet )) && [[ $st != WARN && $st != CRIT ]] && continue
        if [[ $mod != "$last" ]]; then
            name=$(module_title "$mod")
            printf '\n%s%s %s %s%s\n' "$C_B$C_ACC" "$G_H$G_H" "$name" "$(repeat "$G_H" $(( WIDTH - ${#name} - 4 )))" "$C_R"
            last=$mod
        fi
        printf ' %s%s %s%s %s %s\n' "$(status_color "$st")" "$(status_icon "$st")" "$(pad "$st" 4)" "$C_R" "$(pad "$title" 30)" "$value"
        [[ -n $detail ]] && printf '        %s%s%s\n' "$C_D" "$(pad "$detail" $(( WIDTH - 9 )) | sed 's/ *$//')" "$C_R"
        [[ -n $hint && ( $st == WARN || $st == CRIT ) ]] && printf '        %s> %s%s\n' "$C_INFO" "$hint" "$C_R"
    done

    # Resource chart
    printf '\n%s%s %s %s%s\n' "$C_B$C_ACC" "$G_H$G_H" "$(t "Resource usage" "Utilisation des ressources")" "$(repeat "$G_H" $(( WIDTH - 30 )))" "$C_R"
    local k label w=$(( WIDTH - 40 )) p
    for k in cpu mem swap; do
        p=${METRICS[${k}_pct]:-}
        [[ -z $p ]] && continue
        case $k in
            cpu)  label=CPU;  sc=$(level "$p" "$CPU_WARN" "$CPU_CRIT") ;;
            mem)  label=$(t Memory Mémoire); sc=$(level "$p" "$MEM_WARN" "$MEM_CRIT") ;;
            swap) label=Swap; sc=$(level "$p" "$SWAP_WARN" "$SWAP_CRIT") ;;
        esac
        printf ' %s %s %3d%%\n' "$(pad "$label" 26)" "$(gauge "$p" "$w" "$sc")" "$p"
    done
    local mount size used
    for row in "${FS_ROWS[@]}"; do
        IFS=$US read -r mount p size used <<<"$row"
        printf ' %s %s %3d%%\n' "$(pad "$mount" 26)" "$(gauge "$p" "$w" "$(level "$p" "$DISK_WARN" "$DISK_CRIT")")" "$p"
    done

    sc=$(score)
    local ov; ov=$(overall_status)
    printf '\n%s%s%s\n' "$C_D" "$(repeat "$G_H" "$WIDTH")" "$C_R"
    printf ' %s%s %s/100%s  %s\n' "$C_B" "$(t "HEALTH SCORE" "SCORE DE SANTÉ")" "$sc" "$C_R" "$(gauge "$sc" 30 "$ov")"
    printf ' %s%s %d OK%s   %s%s %d WARN%s   %s%s %d CRIT%s   %s%s %d INFO   %s %d SKIP%s\n' \
        "$C_OK" "$I_OK" "${COUNT[OK]}" "$C_R" "$C_WARN" "$I_WARN" "${COUNT[WARN]}" "$C_R" \
        "$C_CRIT" "$I_CRIT" "${COUNT[CRIT]}" "$C_R" "$C_D" "$I_INFO" "${COUNT[INFO]}" "$I_SKIP" "${COUNT[SKIP]}" "$C_R"
    if (( ${#SCORE_TREND[@]} > 1 )); then
        printf ' %s: %s%s%s  (%d %s)\n' "$(t "Score trend" "Tendance du score")" "$C_ACC" "$(sparkline "${SCORE_TREND[@]}")" "$C_R" "${#SCORE_TREND[@]}" "$(t runs exécutions)"
    fi
    is_root || printf ' %s%s%s\n' "$C_D" "$(t "Tip: run with sudo for the complete security checks." "Astuce : lancez avec sudo pour les contrôles de sécurité complets.")" "$C_R"
}
