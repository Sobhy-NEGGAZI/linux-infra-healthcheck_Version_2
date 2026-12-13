# shellcheck shell=bash
_cpu_sample() { awk '/^cpu /{idle=$5+$6; tot=0; for(i=2;i<=9;i++) tot+=$i; print tot, idle}' /proc/stat; }

mod_cpu() {
    local cores load1 per pct t1 i1 t2 i2
    cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 1)
    METRICS[cpu_cores]=$cores
    add INFO cpu.cores "$(t "CPU cores" "Cœurs CPU")" "$cores"
    if [[ -r /proc/stat ]]; then
        read -r t1 i1 < <(_cpu_sample); sleep 1; read -r t2 i2 < <(_cpu_sample)
        if (( t2 > t1 )); then
            pct=$(( (100 * ((t2 - t1) - (i2 - i1))) / (t2 - t1) ))
            (( pct < 0 )) && pct=0
            METRICS[cpu_pct]=$pct
            add "$(level "$pct" "$CPU_WARN" "$CPU_CRIT")" cpu.usage "$(t "CPU usage (1s sample)" "Usage CPU (mesure 1 s)")" "${pct}%" "" "top / htop"
        fi
    else
        add SKIP cpu.usage "$(t "CPU usage" "Usage CPU")" "$(t "/proc/stat unavailable" "/proc/stat indisponible")"
    fi
    if [[ -r /proc/loadavg ]]; then read -r load1 _ < /proc/loadavg
    else load1=$(uptime | sed 's/.*load average[s]*: *//' | awk -F'[, ]+' '{print $1}'); fi
    if [[ $load1 =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        per=$(awk -v l="$load1" -v c="$cores" 'BEGIN{printf "%d", l*100/c}')
        METRICS[load1]=$load1
        add "$(level "$per" "$LOAD_WARN" "$LOAD_CRIT")" cpu.load "$(t "Load average (1 min)" "Charge moyenne (1 min)")" "$load1 (${per}% $(t "per core" "par cœur"))" "" "uptime; vmstat 1 5"
    fi
}
