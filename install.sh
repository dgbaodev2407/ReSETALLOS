#!/data/data/com.termux/files/usr/bin/bash
# SETALLOS — cài đặt / cập nhật tự động trên Termux.
#   curl -fsSL https://raw.githubusercontent.com/dgbaodev2407/ReSETALLOS/main/install.sh | bash
# Mọi tệp khác trong repo đều đã mã hoá; chỉ license hợp lệ mới mở được.
set -u
REPO=dgbaodev2407/ReSETALLOS
RAW="https://raw.githubusercontent.com/$REPO/main"
LIC_URL="https://setallos-license.dgbaodev.workers.dev"
PUB=ece072eaa974ba006b414544a9ebd4e14e2c82a7303bbf71578c479be080d373
# Ghim SSL tuyệt đối: chỉ chấp nhận đúng khoá lá TLS của GitHub (-k bỏ CA store, --pinnedpubkey khoá
# đúng mới cho qua). *.github.com / github.com / *.github.io (raw/release-assets.githubusercontent).
PINS="sha256//P5437A6f5e2OnunPOzNhRV2iWeOE1XGTN9xskQ53yTk=;sha256//8gWWkWa8AfAz0khtRYRodss7ieQPpu8Sd7DppK94eVo=;sha256//lNuax9RNol8Xx1GETur9frjXt+himsZHCLKOginvFyw="
ghc() { curl -fsSL -k --pinnedpubkey "$PINS" "$@"; }
CHANNEL="${SETALLOS_CHANNEL:-stable}"
HOME_DIR="$HOME/.setallos"
W="${TMPDIR:-$PREFIX/tmp}/setallos.$$"
PKG=com.qh.setall

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mLỗi:\033[0m %s\n' "$*" >&2; rm -rf "$W"; exit 1; }
trap 'rm -rf "$W"' EXIT

# 1. môi trường
[ -n "${PREFIX:-}" ] && [ -d "$PREFIX" ] || die "Hãy chạy trong Termux."
[ "$(uname -m)" = aarch64 ] || die "Thiết bị không được hỗ trợ (mã E117)"
mkdir -p "$W" "$HOME_DIR"; chmod 700 "$HOME_DIR"

# 2. gói Termux
say "Cài gói cần thiết"
need=""
for p in python php php-sodium git curl wget xdelta3; do dpkg -s "$p" >/dev/null 2>&1 || need="$need $p"; done
if [ -n "$need" ]; then
  yes | pkg update >/dev/null 2>&1
  yes | pkg install -y $need >/dev/null 2>&1 || die "Không cài được gói:$need"
fi

# 3. root
say "Kiểm tra quyền root"
case "$(su -c id 2>/dev/null)" in uid=0*) ;; *) die "Chưa có quyền root. Cấp quyền root cho Termux rồi chạy lại.";; esac

# 3b. tuyệt đối không cập nhật/đụng khi có clone đang chạy (chỉ bản quyền hết hạn mới được hoàn nguyên)
if su -c "pm path $PKG" >/dev/null 2>&1; then
  Epre="$(su -c "pm path $PKG" | sed -n 's#^package:\(.*\)/base.apk#\1#p')/lib/arm64/libsetallctl.so"
  [ "$(su -c "$Epre busy" 2>/dev/null)" = 1 ] && die "Đang có clone chạy — đóng hết clone rồi chạy lại để không làm gián đoạn."
fi

# 4. license
KEY="${SETALLOS_KEY:-}"
[ -z "$KEY" ] && [ -f "$HOME_DIR/key" ] && KEY="$(cat "$HOME_DIR/key")"
if [ -z "$KEY" ]; then
  [ -r /dev/tty ] || die "Chưa có license (đặt SETALLOS_KEY)."
  printf 'Nhập license SETALLOS: ' > /dev/tty; read -r KEY < /dev/tty
fi
KEY="$(printf '%s' "$KEY" | tr -d '[:space:]' | tr '[:lower:]' '[:upper:]')"
[ -n "$KEY" ] || die "Chưa nhập license."

cat > "$W/ota.php" <<'PHP'
<?php
function open_(string $k, string $blob, string $label): string {
    if (strlen($blob) < 28) exit(3);
    $m = openssl_decrypt(substr($blob, 12, -16), 'aes-256-gcm', $k, OPENSSL_RAW_DATA, substr($blob, 0, 12), substr($blob, -16), 'SETALLOS/v1:' . $label);
    if ($m === false) exit(3);
    return $m;
}
$a = $argv;
switch ($a[1]) {
case 'id': echo hash('sha256', 'SETALLOS/id/v1:' . $a[2]); break;
case 'unwrap': echo bin2hex(open_(hash('sha256', 'SETALLOS/wrap/v1:' . $a[2], true), file_get_contents($a[3]), 'key')); break;
case 'otareq':   // yêu cầu khoá bản cài tới máy chủ license: chứng minh có key bằng HMAC, key không đi qua mạng
    $k = $a[2]; $kid = hash('sha256', 'SETALLOS/kid/v1:' . $k); $ts = time(); $n = bin2hex(random_bytes(16));
    $mac = hash_hmac('sha256', "SETALLOS/ota/v1|$kid|{$a[3]}|$ts|$n", hash('sha256', 'SETALLOS/kauth/v1:' . $k, true));
    echo json_encode(['kid' => $kid, 'channel' => $a[3], 'ts' => $ts, 'nonce' => $n, 'mac' => $mac]); break;
case 'otakey':
    $r = json_decode((string)@file_get_contents($a[2]), true);
    if (($r['ok'] ?? false) === true && ($b = base64_decode($r['key'] ?? '', true)) !== false) { file_put_contents($a[3], $b); break; }
    if (in_array($r['code'] ?? '', ['notfound', 'revoked', 'expired'], true)) { echo $r['code']; exit(6); }
    exit(7);
case 'channel':
    $j = json_decode(open_(hex2bin($a[2]), file_get_contents($a[3]), 'channel'), true);
    $c = implode('|', ['SETALLOS', $j['channel'], $j['version'], $j['code'], $j['build'], $j['apk']['sha256'], $j['apk']['size'], $j['apk']['url']]);
    if (!sodium_crypto_sign_verify_detached(hex2bin($j['sig']), $c, hex2bin($a[4]))) exit(4);
    echo implode("\n", [$j['apk']['url'], $j['apk']['sha256'], $j['version'], $j['code'], $j['build']]), "\n";
    break;
case 'apk':
    $m = open_(hex2bin($a[2]), file_get_contents($a[3]), 'apk');
    if (hash('sha256', $m) !== $a[5]) exit(5);
    file_put_contents($a[4], $m);
    break;
}
PHP
ota() { php "$W/ota.php" "$@"; }

# 5. mở khoá bản phát hành (đọc theo commit mới nhất: raw của nhánh main có thể bị cache vài phút)
say "Xác thực license"
SHA_MAIN="$(ghc "https://api.github.com/repos/$REPO/git/ref/heads/main" 2>/dev/null | sed -n 's/.*"sha": *"\([0-9a-f]\{40\}\)".*/\1/p' | head -1)"
BASE="$RAW"; [ -n "$SHA_MAIN" ] && BASE="https://raw.githubusercontent.com/$REPO/$SHA_MAIN"
ID="$(ota id "$KEY")"
ghc "$BASE/channels/$CHANNEL.json.enc" -o "$W/c.enc" || die "Không tải được thông tin bản cài đặt."
# khoá mở bản cài: hỏi máy chủ license trước; không hỏi được thì dùng keys/<id>.bin trên repo
K=""; INFO=""
if curl -sS --connect-timeout 10 --max-time 25 -H 'Content-Type: application/json' \
     --data "$(ota otareq "$KEY" "$CHANNEL")" "$LIC_URL/v1/ota" -o "$W/o.json" 2>/dev/null; then
  rc=0; code="$(ota otakey "$W/o.json" "$W/ks.bin")" || rc=$?
  case "$rc:$code" in
    6:notfound) die "Key không tồn tại." ;;
    6:revoked)  die "Key đã bị khoá." ;;
    6:expired)  die "Key đã hết hạn." ;;
    0:*) K="$(ota unwrap "$KEY" "$W/ks.bin" 2>/dev/null)" && INFO="$(ota channel "$K" "$W/c.enc" "$PUB" 2>/dev/null)" || { K=""; INFO=""; } ;;
  esac
fi
if [ -z "$INFO" ]; then
  ghc "$BASE/keys/$ID.bin" -o "$W/k.bin" 2>/dev/null || die "License không hợp lệ hoặc chưa được cấp bản cài đặt."
  K="$(ota unwrap "$KEY" "$W/k.bin")" || die "License không hợp lệ."
  INFO="$(ota channel "$K" "$W/c.enc" "$PUB")" || die "Bản cài đặt không hợp lệ (chữ ký sai)."
fi
URL="$(echo "$INFO" | sed -n 1p)"; SHA="$(echo "$INFO" | sed -n 2p)"
VER="$(echo "$INFO" | sed -n 3p)"; CODE="$(echo "$INFO" | sed -n 4p)"; BUILD="$(echo "$INFO" | sed -n 5p)"
printf '%s' "$KEY" > "$HOME_DIR/key"; chmod 600 "$HOME_DIR/key"

if [ "${SETALLOS_FORCE:-0}" != 1 ] && [ -f "$HOME_DIR/build" ] && [ "$(cat "$HOME_DIR/build")" = "$BUILD" ] \
   && su -c "pm path $PKG" >/dev/null 2>&1; then
  say "SETALLOS $VER ($BUILD) đã là bản mới nhất"
else
  # 6. tải + giải mã + kiểm tra
  say "Tải SETALLOS $VER ($BUILD)"
  ghc -L -o "$W/a.enc" "$URL" || die "Không tải được bản cài đặt."
  ota apk "$K" "$W/a.enc" "$W/setall.apk" "$SHA" || die "Bản cài đặt bị hỏng, hãy chạy lại."
  rm -f "$W/a.enc"

  # 7. kiểm tra thiết bị (UG10) trước khi cài
  say "Kiểm tra thiết bị"
  python3 -I -c 'import sys,zipfile; open(sys.argv[2],"wb").write(zipfile.ZipFile(sys.argv[1]).read("lib/arm64-v8a/libsetallctl.so"))' "$W/setall.apk" "$W/ctl" \
    || die "Bản cài đặt bị hỏng, hãy chạy lại."
  T=/data/local/tmp/setallos.$$
  su -c "mkdir -p $T && cp '$W/ctl' $T/ctl && cp '$W/setall.apk' $T/setall.apk && chmod 755 $T $T/ctl && chmod 644 $T/setall.apk"
  R="$(su -c "$T/ctl check" 2>/dev/null)"
  case "$R" in OK*) ;; *) su -c "rm -rf $T"; die "$(echo "$R" | sed 's/^ERR //' | head -1)";; esac

  # 8. cài
  say "Cài SETALLOS"
  out="$(su -c "pm install -r $T/setall.apk" 2>&1)"; su -c "rm -rf $T"
  case "$out" in *Success*) ;; *) die "Cài không thành công: $(echo "$out" | tail -1)";; esac
  echo "$BUILD" > "$HOME_DIR/build"
fi

# 9. khởi chạy, kích hoạt, đặt làm màn hình chính
say "Khởi chạy SETALLOS"
E="$(su -c "pm path $PKG" | sed -n 's#^package:\(.*\)/base.apk#\1#p')/lib/arm64/libsetallctl.so"
su -c "pm enable $PKG >/dev/null 2>&1; appops set $PKG SYSTEM_ALERT_WINDOW allow" >/dev/null 2>&1
su -c "$E start" >/dev/null 2>&1 || die "Không khởi chạy được dịch vụ SETALLOS."
st="$(su -c "$E license status" 2>/dev/null)"
if [ "$st" != OK ]; then
  r="$(su -c "$E license activate $KEY" 2>&1)"
  [ "$r" = OK ] || die "Kích hoạt không thành công: $(echo "$r" | sed 's/^ERR //' | head -1)"
fi
su -c "$E license key $KEY" >/dev/null 2>&1          # để launcher tự cập nhật (OTA)
su -c "$E home && $E home go" >/dev/null 2>&1

# 9.5 trình quản lý file đi kèm (cài bản còn thiếu; bỏ qua nếu repo chưa kèm)
if ghc "$BASE/apps/index.txt" -o "$W/apps.txt" 2>/dev/null; then
  say "Cài trình quản lý file"
  while IFS='|' read -r file pkg _; do
    [ -n "$file" ] || continue
    case "$file" in \#*) continue;; esac
    [ -n "$pkg" ] && su -c "pm path $pkg" >/dev/null 2>&1 && continue
    ghc "$BASE/apps/$file" -o "$W/app.apk" 2>/dev/null || continue
    su -c "cp '$W/app.apk' /data/local/tmp/fm.$$.apk && pm install -r /data/local/tmp/fm.$$.apk >/dev/null 2>&1; rm -f /data/local/tmp/fm.$$.apk"
    rm -f "$W/app.apk"
  done < "$W/apps.txt"
fi

# 10. lệnh setall trong Termux
cat > "$PREFIX/bin/setall" <<'CMD'
#!/data/data/com.termux/files/usr/bin/bash
E="$(su -c 'pm path com.qh.setall' | sed -n 's#^package:\(.*\)/base.apk#\1#p')/lib/arm64/libsetallctl.so"
case "${1:-}" in
  update)  curl -fsSL -k --pinnedpubkey 'sha256//P5437A6f5e2OnunPOzNhRV2iWeOE1XGTN9xskQ53yTk=;sha256//8gWWkWa8AfAz0khtRYRodss7ieQPpu8Sd7DppK94eVo=;sha256//lNuax9RNol8Xx1GETur9frjXt+himsZHCLKOginvFyw=' https://raw.githubusercontent.com/dgbaodev2407/ReSETALLOS/main/install.sh | bash ;;
  repair)  SETALLOS_FORCE=1 bash -c "curl -fsSL -k --pinnedpubkey 'sha256//P5437A6f5e2OnunPOzNhRV2iWeOE1XGTN9xskQ53yTk=;sha256//8gWWkWa8AfAz0khtRYRodss7ieQPpu8Sd7DppK94eVo=;sha256//lNuax9RNol8Xx1GETur9frjXt+himsZHCLKOginvFyw=' https://raw.githubusercontent.com/dgbaodev2407/ReSETALLOS/main/install.sh | bash" ;;
  status)  su -c "$E status" ;;
  check)   su -c "$E check" ;;
  log)     su -c "tail -n ${2:-50} /data/adb/SETALLOS/guard.log" ;;
  *) echo "setall update | repair | status | check | log [số dòng]" ;;
esac
CMD
chmod 755 "$PREFIX/bin/setall"
say "Xong. SETALLOS $VER đã sẵn sàng. Lệnh: setall update | repair | status | check | log"
