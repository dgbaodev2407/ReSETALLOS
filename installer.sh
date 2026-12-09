#!/bin/bash
set -eu
R="dgbaodev2407/ReSETALLOS"
P="${PREFIX:-/data/data/com.termux/files/usr}"
T="$P/tmp/setall-install"
mkdir -p "$(dirname "$T")"
curl -fsSL "https://github.com/$R/releases/latest/download/install.bin" -o "$T"
chmod 755 "$T"
if [ "$(id -u)" = 0 ]; then
    exec "$T"
elif [ -r /dev/tty ]; then
    exec su -c "PREFIX='$P' PATH='/system/bin:/system/xbin:$P/bin' '$T'" </dev/tty
else
    exec su -c "PREFIX='$P' PATH='/system/bin:/system/xbin:$P/bin' '$T'"
fi
