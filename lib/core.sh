# shellcheck shell=bash
# core.sh — result model, i18n, config and portable helpers.

VERSION="2.0.0"
US=$'\x1f'   # field separator (never appears in sanitised data)

# Result store: "module US status US id US title US value US detail US hint"
RESULTS=()
# Numeric metrics for charts and Prometheus, e.g. METRICS[cpu_pct]=12
declare -A METRICS=()
# Filesystem rows: "mount US pct US size_kb US used_kb"
FS_ROWS=()
declare -A COUNT=([OK]=0 [INFO]=0 [WARN]=0 [CRIT]=0 [SKIP]=0)

# t "English" "Français"
t() { if [[ ${UI_LANG:-en} == fr ]]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }

have() { command -v "$1" >/dev/null 2>&1; }
is_root() { [[ ${EUID:-$(id -u)} -eq 0 ]]; }
is_linux() { [[ $OS_FAMILY == Linux ]]; }

# Run an external command with a time limit when `timeout` exists.
run_t() {
    if have timeout; then timeout "${CMD_TIMEOUT:-15}" "$@"; else "$@"; fi
}

# Strip control characters (terminal-escape injection from logs, names...).
sanitize() {
    local s=${1//$'\n'/; }
    s=${s//$'\t'/ }
    printf '%s' "${s//[[:cntrl:]]/}"
}

# add STATUS id title value [detail] [hint]   (module = $CURRENT_MODULE)
add() {
    local st=$1 id=$2
    RESULTS+=("${CURRENT_MODULE}${US}${st}${US}${id}${US}$(sanitize "$3")${US}$(sanitize "$4")${US}$(sanitize "${5:-}")${US}$(sanitize "${6:-}")")
    COUNT[$st]=$(( COUNT[$st] + 1 ))
}

# level VALUE WARN CRIT -> OK|WARN|CRIT  (integers, higher is worse)
level() {
    if   (( $1 >= $3 )); then echo CRIT
    elif (( $1 >= $2 )); then echo WARN
    else echo OK; fi
}

# Health score 0-100: OK=1, WARN=0.5, CRIT=0. INFO and SKIP are ignored.
score() {
    local n=$(( COUNT[OK] + COUNT[WARN] + COUNT[CRIT] ))
    (( n == 0 )) && { echo 100; return; }
    echo $(( (COUNT[OK] * 100 + COUNT[WARN] * 50) / n ))
}

overall_status() {
    if   (( COUNT[CRIT] > 0 )); then echo CRIT
    elif (( COUNT[WARN] > 0 )); then echo WARN
    else echo OK; fi
}

# Nagios-compatible exit codes.
exit_code() {
    case $(overall_status) in CRIT) echo 2 ;; WARN) echo 1 ;; *) echo 0 ;; esac
}

# Configuration is parsed, never sourced: a config file cannot execute code.
CONFIG_KEYS=" CPU_WARN CPU_CRIT MEM_WARN MEM_CRIT SWAP_WARN SWAP_CRIT DISK_WARN DISK_CRIT LOAD_WARN LOAD_CRIT CERT_WARN_DAYS CERT_CRIT_DAYS CERT_PATHS SERVICES BACKUP_PATHS DNS_TEST LOG_WARN LOG_CRIT CMD_TIMEOUT EXCLUDE_MOUNTS "

set_defaults() {
    CPU_WARN=80;  CPU_CRIT=95
    MEM_WARN=80;  MEM_CRIT=92
    SWAP_WARN=40; SWAP_CRIT=80
    DISK_WARN=80; DISK_CRIT=90
    LOAD_WARN=100; LOAD_CRIT=200      # % of one core, per core
    CERT_WARN_DAYS=30; CERT_CRIT_DAYS=7
    CERT_PATHS="/etc/letsencrypt/live/*/fullchain.pem /etc/pki/tls/certs/localhost.crt"
    SERVICES=""
    BACKUP_PATHS=""
    DNS_TEST="github.com"
    LOG_WARN=20; LOG_CRIT=200
    CMD_TIMEOUT=15
    EXCLUDE_MOUNTS=""
}

load_config() {
    local file=$1 line key val
    [[ -r $file ]] || { echo "healthcheck: cannot read config: $file" >&2; return 1; }
    while IFS= read -r line || [[ -n $line ]]; do
        [[ $line =~ ^[[:space:]]*(#|$) ]] && continue
        [[ $line =~ ^[[:space:]]*([A-Z_]+)=(.*)$ ]] || { echo "healthcheck: ignored line: $line" >&2; continue; }
        key=${BASH_REMATCH[1]} val=${BASH_REMATCH[2]}
        val=${val%"${val##*[![:space:]]}"}
        if [[ $val == \"*\" || $val == \'*\' ]]; then val=${val:1:${#val}-2}; fi
        if [[ $CONFIG_KEYS != *" $key "* ]]; then
            echo "healthcheck: unknown key ignored: $key" >&2; continue
        fi
        if [[ $key =~ (WARN|CRIT|DAYS|TIMEOUT) && ! $val =~ ^[0-9]{1,6}$ ]]; then
            echo "healthcheck: $key must be an integer, ignored: $val" >&2; continue
        fi
        [[ $key =~ (WARN|CRIT|DAYS|TIMEOUT) ]] && val=$((10#$val))   # "08" is not octal
        printf -v "$key" '%s' "$val"
    done < "$file"
}
