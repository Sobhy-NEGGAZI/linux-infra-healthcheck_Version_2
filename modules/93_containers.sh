# shellcheck shell=bash
mod_containers() {
    local rt out total bad found=0
    for rt in docker podman; do
        have "$rt" || continue
        out=$(run_t "$rt" ps -a --format '{{.Names}}|{{.Status}}' 2>/dev/null) || {
            add SKIP "containers.$rt" "$rt" "$(t "daemon unreachable or no permission" "démon inaccessible ou droits insuffisants")"; found=1; continue; }
        found=1
        total=$(awk 'NF{c++} END{print c+0}' <<<"$out")
        bad=$(awk -F'|' 'tolower($2) ~ /unhealthy|restarting|dead|exited \([1-9]/ {printf "%s ", $1}' <<<"$out")
        if [[ -n $bad ]]; then add WARN "containers.$rt" "$rt ($total)" "$(t "in trouble" "en anomalie"): $bad" "" "$rt logs <name>"
        else add OK "containers.$rt" "$rt ($total)" "$(t "no unhealthy container" "aucun conteneur en anomalie")"; fi
    done
    (( found )) || add INFO containers.none "$(t Containers Conteneurs)" "$(t "no Docker / Podman" "ni Docker ni Podman")"
}
