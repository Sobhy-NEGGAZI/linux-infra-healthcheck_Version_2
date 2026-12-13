# shellcheck shell=bash
mod_memory() {
    local total=0 avail=0 stotal=0 sfree=0 pct page
    if [[ -r /proc/meminfo ]]; then
        read -r total avail stotal sfree < <(awk '
            /^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} /^MemFree:/{f=$2} /^Buffers:/{b=$2}
            /^Cached:/{c=$2} /^SwapTotal:/{st=$2} /^SwapFree:/{sf=$2}
            END{if(a=="")a=f+b+c; print t+0, a+0, st+0, sf+0}' /proc/meminfo)
    elif have sysctl && sysctl -n vm.stats.vm.v_page_size >/dev/null 2>&1; then
        page=$(sysctl -n vm.stats.vm.v_page_size)
        total=$(( $(sysctl -n hw.physmem) / 1024 ))
        avail=$(( ($(sysctl -n vm.stats.vm.v_free_count) + $(sysctl -n vm.stats.vm.v_inactive_count)) * page / 1024 ))
    fi
    if (( total == 0 )); then
        add SKIP memory.ram "$(t "RAM usage" "Usage RAM")" "$(t "not available on this system" "indisponible sur ce système")"
        return
    fi
    pct=$(( (total - avail) * 100 / total ))
    METRICS[mem_pct]=$pct
    add "$(level "$pct" "$MEM_WARN" "$MEM_CRIT")" memory.ram "$(t "RAM usage" "Usage RAM")" \
        "${pct}% ($(human_kb $(( total - avail ))) / $(human_kb "$total"))" "" "ps aux --sort=-%mem | head"
    if (( stotal > 0 )); then
        pct=$(( (stotal - sfree) * 100 / stotal ))
        METRICS[swap_pct]=$pct
        add "$(level "$pct" "$SWAP_WARN" "$SWAP_CRIT")" memory.swap "Swap" \
            "${pct}% ($(human_kb $(( stotal - sfree ))) / $(human_kb "$stotal"))" "" "vmstat 1 5"
    else
        add INFO memory.swap "Swap" "$(t "not configured" "non configuré")"
    fi
}
human_kb() { awk -v k="$1" 'BEGIN{split("KiB MiB GiB TiB PiB",u," "); i=1; while(k>=1024&&i<5){k/=1024;i++} printf "%.1f %s",k,u[i]}'; }
