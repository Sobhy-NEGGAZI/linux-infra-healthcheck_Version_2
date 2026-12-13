#!/usr/bin/env bash
# Install:   sudo ./install.sh [--timer]      Remove: sudo ./install.sh --uninstall
# PREFIX and DESTDIR are honoured (packaging).
set -euo pipefail
PREFIX=${PREFIX:-/usr/local}
DESTDIR=${DESTDIR:-}
SRC=$(cd "$(dirname "$0")" && pwd)
LIB="$DESTDIR$PREFIX/lib/linux-infra-healthcheck"
BIN="$DESTDIR$PREFIX/bin/healthcheck"
UNITS="$DESTDIR/etc/systemd/system"

if [[ ${1:-} == --uninstall ]]; then
    if [[ -z $DESTDIR ]] && command -v systemctl >/dev/null; then
        systemctl disable --now healthcheck.timer 2>/dev/null || true
    fi
    rm -rf -- "$LIB"
    rm -f -- "$BIN" "$UNITS/healthcheck.service" "$UNITS/healthcheck.timer"
    echo "Removed. Kept: /etc/healthcheck.conf and /var/lib/healthcheck"
    exit 0
fi

mkdir -p "$LIB" "$DESTDIR$PREFIX/bin" "$DESTDIR/etc"
cp -R "$SRC/bin" "$SRC/lib" "$SRC/modules" "$LIB/"
chmod 755 "$LIB/bin/healthcheck"
ln -sf "$PREFIX/lib/linux-infra-healthcheck/bin/healthcheck" "$BIN"
[[ -e $DESTDIR/etc/healthcheck.conf ]] || cp "$SRC/etc/healthcheck.conf.example" "$DESTDIR/etc/healthcheck.conf"

if [[ ${1:-} == --timer ]]; then
    mkdir -p "$UNITS"
    sed "s|@PREFIX@|$PREFIX|g" "$SRC/systemd/healthcheck.service" > "$UNITS/healthcheck.service"
    cp "$SRC/systemd/healthcheck.timer" "$UNITS/"
    if [[ -z $DESTDIR ]]; then
        systemctl daemon-reload
        systemctl enable --now healthcheck.timer
    fi
fi
echo "Installed: run 'sudo healthcheck'"
