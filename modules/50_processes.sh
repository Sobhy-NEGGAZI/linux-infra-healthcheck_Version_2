# shellcheck shell=bash
# Only command names are collected: full arguments may contain secrets.
mod_processes() {
    local ps_out z total top
    ps_out=$(ps -A -o pid= -o stat= -o pcpu= -o pmem= -o comm= 2>/dev/null) || ps_out=""
    if [[ -z $ps_out ]]; then
        add SKIP processes.list "$(t Processes Processus)" "$(t "ps unavailable or limited" "ps indisponible ou limité")"
        return
    fi
    total=$(awk 'END{print NR}' <<<"$ps_out")
    z=$(awk '$2 ~ /^Z/{c++} END{print c+0}' <<<"$ps_out")
    METRICS[processes]=$total
    METRICS[zombies]=$z
    add INFO processes.total "$(t "Running processes" "Processus actifs")" "$total"
    add "$(level "$z" 1 20)" processes.zombies "$(t "Zombie processes" "Processus zombies")" "$z" "" "ps -eo pid,ppid,stat,comm | awk '\$3~/^Z/'"
    top=$(sort -k3 -rn <<<"$ps_out" | awk 'NR<=5{printf "%s(%s%%) ", $5, $3}')
    add INFO processes.topcpu "Top 5 CPU" "$top"
    top=$(sort -k4 -rn <<<"$ps_out" | awk 'NR<=5{printf "%s(%s%%) ", $5, $4}')
    add INFO processes.topmem "$(t "Top 5 memory" "Top 5 mémoire")" "$top"
    if [[ -r /proc/sys/fs/file-nr ]]; then
        local used max pct
        read -r used _ max < /proc/sys/fs/file-nr
        pct=$(awk -v u="$used" -v m="$max" 'BEGIN{printf "%d", (m>0)? u*100/m : 0}')
        add "$(level "$pct" 75 90)" processes.fd "$(t "File descriptors" "Descripteurs de fichiers")" "${pct}% ($used)"
    fi
}
