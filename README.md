# SETALLOS

Cài đặt trên Termux (cần quyền root và license):

```sh
#!/bin/bash
cd /data/data/com.termux/files/home/
if [ -e "/data/data/com.termux/files/home/storage" ]; then
    rm -rf /data/data/com.termux/files/home/storage
fi
termux-setup-storage
yes | pkg update
yes | pkg upgrade

KEY="YOUR_KEY"

curl -fsSLo /tmp/setall-install https://github.com/dgbaodev2407/ReSETALLOS/releases/latest/download/install
chmod 755 /tmp/setall-install

run_root() {
    if [ "$(id -u)" = "0" ]; then
        sh -c "$*"
    else
        su -c "$*"
    fi
}

run_root "/tmp/setall-install -k $KEY"
rm -f /tmp/setall-install

stty echo
stty sane
reset
```

Thay `YOUR_KEY` bằng license key của bạn.

Thiết bị hỗ trợ: UGphone Android 10 (UG10).
