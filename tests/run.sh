#!/usr/bin/env bash
# Dependency-free test suite:  ./tests/run.sh
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
HC="$ROOT/bin/healthcheck"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0 FAIL=0

ok()   { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
ko()   { FAIL=$((FAIL+1)); printf '  FAIL %s  %s\n' "$1" "${2:-}"; }
eq()   { if [[ $2 == "$3" ]]; then ok "$1"; else ko "$1" "(expected '$2', got '$3')"; fi; }
has()  { if [[ $2 == *"$3"* ]]; then ok "$1"; else ko "$1" "(missing '$3')"; fi; }

# shellcheck source=lib/core.sh
source "$ROOT/lib/core.sh"
# shellcheck source=lib/report.sh
source "$ROOT/lib/report.sh"

echo "core"
eq "level below warn"      OK   "$(level 79 80 90)"
eq "level at warn"         WARN "$(level 80 80 90)"
eq "level at crit"         CRIT "$(level 90 80 90)"
eq "score mixes statuses"  50   "$(COUNT[OK]=1; COUNT[WARN]=0; COUNT[CRIT]=1; score)"
eq "control chars removed" "a[31mb" "$(sanitize $'a\e[31mb')"
eq "json escapes quotes"   '"a\"b\\c"' "$(json_str 'a"b\c')"
eq "json is script-safe"   '"\u003c/script\u003e"' "$(json_str '</script>')"
eq "csv formula defused"   "\"'=1+1\"" "$(csv_field '=1+1')"

echo "config"
set_defaults
# shellcheck disable=SC2016  # literal on purpose
printf 'DISK_WARN=08\nDISK_CRIT=$(touch %s/pwned)\nSERVICES="ssh cron"\nEVIL=1\n' "$TMP" > "$TMP/c.conf"
load_config "$TMP/c.conf" 2>/dev/null
eq "integer value loaded"      8          "$DISK_WARN"
eq "non-integer rejected"      90         "$DISK_CRIT"
eq "quoted list loaded"        "ssh cron" "$SERVICES"
eq "config is never executed"  no         "$([[ -e $TMP/pwned ]] && echo yes || echo no)"

echo "modules (with fixtures)"
mkdir -p "$TMP/ssh/sshd_config.d"
printf 'PermitRootLogin yes\n' > "$TMP/ssh/sshd_config"
printf 'PermitRootLogin no\n'  > "$TMP/ssh/sshd_config.d/10-hardening.conf"
out=$(SSH_DIR="$TMP/ssh" "$HC" -m security -f csv --lang en)
has "sshd drop-in wins over main file" "$out" '"SSH PermitRootLogin","no"'

mkdir "$TMP/bin"
cat > "$TMP/bin/df" <<'DF'
#!/bin/sh
case "$*" in
  *-i*) printf 'h\n/dev/a 100 1 99 1%% /data\n' ;;
  *)    printf 'h\n/dev/a 1000000 950000 50000 95%% /data\ntmpfs 9000 9000 0 100%% /dev/shm\n' ;;
esac
DF
chmod +x "$TMP/bin/df"
out=$(PATH="$TMP/bin:$PATH" "$HC" -m disk -f csv); rc=$?
eq  "full disk exits 2"  2 "$rc"
has "full disk is CRIT"  "$out" 'disk,CRIT,"disk.space./data"'
eq  "tmpfs is ignored"   0 "$(grep -c '/dev/shm' <<<"$out")"

printf 'EXCLUDE_MOUNTS="/data"\n' > "$TMP/x.conf"
out=$(PATH="$TMP/bin:$PATH" "$HC" -m disk -f csv -c "$TMP/x.conf")
eq  "excluded mount is ignored" 0 "$(grep -c 'disk.space./data' <<<"$out")"

echo "command line"
"$HC" --help >/dev/null;            eq "--help exits 0" 0 $?
"$HC" --nope >/dev/null 2>&1;       eq "unknown option exits 3" 3 $?
"$HC" -m nothere >/dev/null 2>&1;   eq "unknown module exits 3" 3 $?
"$HC" -m >/dev/null 2>&1;           eq "missing value exits 3" 3 $?

echo "full run and reports"
"$HC" --web -d "$TMP/r" -f json > "$TMP/o.json" 2>/dev/null; rc=$?
if (( rc <= 2 )); then ok "full audit completes"; else ko "full audit completes" "rc=$rc"; fi
if command -v python3 >/dev/null; then
    python3 -I -c 'import json,sys; json.load(open(sys.argv[1]))' "$TMP/o.json"; eq "JSON is valid" 0 $?
fi
"$HC" --web -d "$TMP/r" >/dev/null 2>&1
eq  "history keeps both runs" 2 "$(wc -l < "$TMP/r/history.jsonl" | tr -d ' ')"
eq  "dashboard is private"    1 "$(find "$TMP/r/index.html" -perm 600 | wc -l | tr -d ' ')"
eq  "placeholders replaced"   0 "$(grep -cE '^__DATA__$|lang="__LANG__"' "$TMP/r/index.html")"
"$HC" --web -d "$TMP/r" --keep 1 >/dev/null 2>&1
eq  "--keep trims history"    1 "$(wc -l < "$TMP/r/history.jsonl" | tr -d ' ')"
for f in terminal csv md prom; do
    "$HC" -m memory -f "$f" >/dev/null 2>&1; rc=$?
    if (( rc <= 2 )); then ok "format $f"; else ko "format $f" "rc=$rc"; fi
done

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
