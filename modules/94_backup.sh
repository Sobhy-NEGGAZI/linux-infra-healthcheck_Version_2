# shellcheck shell=bash
# BACKUP_PATHS="/srv/backup:26 /var/dumps:170"  (directory:max_age_hours)
mod_backup() {
    local item dir hours
    [[ -n $BACKUP_PATHS ]] || { add INFO backup.none "$(t "Backup freshness" "Fraîcheur des sauvegardes")" "$(t "not configured (BACKUP_PATHS)" "non configuré (BACKUP_PATHS)")"; return; }
    for item in $BACKUP_PATHS; do
        dir=${item%:*}; hours=${item##*:}
        [[ $hours =~ ^[0-9]+$ && $item == *:* ]] || { dir=$item; hours=26; }
        if [[ ! -d $dir || ! -r $dir ]]; then
            add CRIT "backup.$dir" "Backup $dir" "$(t "directory missing or unreadable" "dossier absent ou illisible")"
        elif [[ -n $(find "$dir" -type f -size +0 -mmin "-$(( hours * 60 ))" 2>/dev/null | head -n1) ]]; then
            add OK "backup.$dir" "Backup $dir" "$(t "recent file within" "fichier récent de moins de") ${hours}h"
        else
            add CRIT "backup.$dir" "Backup $dir" "$(t "no file newer than" "aucun fichier de moins de") ${hours}h" "" "$(t "Check the backup job and test a restore." "Vérifiez la tâche de sauvegarde et testez une restauration.")"
        fi
    done
}
