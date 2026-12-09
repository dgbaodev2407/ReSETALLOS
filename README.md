# SETALLOS

Cài đặt trên Termux (cần quyền root và license):

```sh
curl -fsSLo /tmp/install https://github.com/dgbaodev2407/ReSETALLOS/releases/latest/download/install
chmod +x /tmp/install
/tmp/install -k YOUR_KEY
```

Hoặc:
```sh
export SETALL_KEY=YOUR_KEY
/tmp/install
```

Sau khi cài, trong Termux:

```
setall update    cập nhật bản mới
setall repair    cài lại
setall status    trạng thái
setall check     kiểm tra thiết bị
setall log       nhật ký
```

Thiết bị hỗ trợ: UGphone Android 10 (UG10).
