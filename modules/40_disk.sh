# shellcheck shell=bash
# Pseudo and image filesystems that would only add noise.
_skip_fs() { # source mount
    case $1 in tmpfs|devtmpfs|devfs|udev|shm|fdescfs|procfs|linprocfs|map) return 0 ;; esac
    case $2 in /dev|/dev/*|/proc|/proc/*|/sys|/sys/*|/run|/run/*|/snap/*|/var/lib/docker/*|/var/lib/containers/*) return 0 ;; esac
    local x; for x in $EXCLUDE_MOUNTS; do [[ $2 == "$x" ]] && return 0; done
    return 1
}

mod_disk() {
    local src size used avail pct mount max=0 n=0 seen=" " ipct
    while read -r src size used avail pct mount; do
        _skip_fs "$src" "$mount" && continue
        [[ $size =~ ^[0-9]+$ && $size -gt 1024 ]] || continue
        pct=${pct%\%}
        [[ $pct =~ ^[0-9]+$ ]] || continue
        # the same device bind-mounted several times is reported once
        [[ $src == /* && $seen == *" $src:$size "* ]] && continue
        seen+="$src:$size "
        (( n += 1 )); (( pct > max )) && max=$pct
        FS_ROWS+=("$(sanitize "$mount")${US}${pct}${US}${size}${US}${used}")
        add "$(level "$pct" "$DISK_WARN" "$DISK_CRIT")" "disk.space.$mount" "$(t Space Espace) $mount" \
            "${pct}% ($(human_kb "$used") / $(human_kb "$size"))" "" "du -xhd1 $(printf '%q' "$mount") | sort -h | tail"
    done < <(run_t df -P -k 2>/dev/null | tail -n +2)

    if (( n )); then METRICS[disk_max_pct]=$max
    else add SKIP disk.space "$(t "Filesystem usage" "Occupation disque")" "$(t "no filesystem reported by df" "aucun système de fichiers rapporté par df")"; fi

    if is_linux; then
        local bad=""
        while read -r src size used avail ipct mount; do
            _skip_fs "$src" "$mount" && continue
            ipct=${ipct%\%}
            [[ $ipct =~ ^[0-9]+$ ]] && (( ipct >= DISK_WARN )) && bad+="$mount=${ipct}% "
        done < <(run_t df -P -i 2>/dev/null | tail -n +2)
        if [[ -n $bad ]]; then add WARN disk.inodes "Inodes" "$bad" "" "find /path -xdev -type f | cut -d/ -f2-3 | sort | uniq -c | sort -n"
        else add OK disk.inodes "Inodes" "$(t "below threshold" "sous le seuil")"; fi

        local ro
        ro=$(awk '$3 ~ /^(ext[234]|xfs|btrfs|f2fs|jfs)$/ && $4 ~ /(^|,)ro(,|$)/ {print $1, $2}' /proc/mounts 2>/dev/null |
            while read -r src mount; do _skip_fs "$src" "$mount" || printf '%s ' "$mount"; done)
        if [[ -n $ro ]]; then add WARN disk.readonly "$(t "Read-only mounts" "Montages en lecture seule")" "$ro" "" "dmesg | grep -i 'remount'"
        else add OK disk.readonly "$(t "Read-only mounts" "Montages en lecture seule")" "$(t none aucun)"; fi
    fi
}
