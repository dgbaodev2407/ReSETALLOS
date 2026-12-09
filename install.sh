#!/bin/bash
set -eu

REPO="dgbaodev2407/ReSETALLOS"
P="${PREFIX:-/data/data/com.termux/files/usr}"
T="$P/tmp/setall-install"
mkdir -p "$(dirname "$T")"
curl -fsSL "https://github.com/$REPO/releases/latest/download/install.bin" -o "$T"
chmod 755 "$T"

if [ "$(id -u)" = 0 ]; then
    exec "$T"
else
    # su thường xoá PREFIX/PATH; truyền lại để installer nhận diện đúng Termux.
    exec su -c "PREFIX='$P' PATH='/system/bin:/system/xbin:$P/bin' '$T'"
fi
