#!/bin/bash
set -eu

REPO="dgbaodev2407/ReSETALLOS"
T="${PREFIX:-/data/data/com.termux/files/usr}/tmp/setall-install"
mkdir -p "$(dirname "$T")"
curl -fsSL "https://github.com/$REPO/releases/latest/download/install.bin" -o "$T"
chmod 755 "$T"

if [ "$(id -u)" = 0 ]; then
    exec "$T"
else
    exec su -c "$T"
fi
