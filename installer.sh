#!/bin/bash
cd /data/data/com.termux/files/home/
if [ -e "/data/data/com.termux/files/home/storage" ]; then
    rm -rf /data/data/com.termux/files/home/storage
fi
termux-setup-storage
yes | pkg update
yes | pkg upgrade

T="$PREFIX/tmp/setall-install"
curl -fsSLo "$T" https://github.com/dgbaodev2407/ReSETALLOS/releases/latest/download/install
chmod 755 "$T"

run_root() {
    if [ "$(id -u)" = "0" ]; then
        sh -c "$*"
    else
        su -c "$*"
    fi
}

run_root "$T"
rm -f "$T"
