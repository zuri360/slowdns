# Server SlowDNS

[Bahasa Indonesia](#bahasa-indonesia) | [English](#english)

## Bahasa Indonesia

### 1. Siapkan VPS dan Berkas

Gunakan VPS Linux dengan systemd. Delegasikan subdomain SlowDNS ke nameserver
VPS. Pastikan port UDP `53` tersedia dan diizinkan pada firewall VPS dan panel
penyedia server. Untuk port ini, siapkan `iptables` jika menggunakan IPv4 dan
`ip6tables` jika menggunakan IPv6.

Masuk ke VPS sebagai root, lalu buat folder pemasangan.

```sh
mkdir -p /root/slowdns
```

Ekstrak paket sesuai arsitektur VPS, lalu unggah `install.sh` dan `slowdns`
ke folder tersebut. Folder dan berkas pemasangan harus dimiliki root dan
hanya bisa diubah oleh root.

```text
/root/slowdns/
  install.sh
  slowdns
```

### 2. Jalankan Installer

```sh
bash /root/slowdns/install.sh
```

Pilih **1. Install**, lalu isi pengaturan berikut. Tekan Enter untuk memakai
nilai yang ditampilkan dalam kurung siku.

| Pengaturan | Isi dengan |
| --- | --- |
| Listener IP | Tekan Enter untuk memakai `auto` dan mendengarkan di IPv4 dan IPv6 yang tersedia. Isi satu IP VPS jika ingin memakai alamat itu saja. |
| UDP port | `53`. |
| SlowDNS domain | Subdomain yang sudah didelegasikan, misalnya `dns.example.org`. |
| SSH/upstream destination | `127.0.0.1:22` jika SSH berjalan pada port `22` di VPS yang sama. |

Installer membuat konfigurasi dan pasangan kunci, lalu menjalankan layanan
`slowdns`. Konfigurasi dan kunci tersimpan di folder `/root/slowdns`. Biarkan
`install.sh` di folder tersebut selama layanan digunakan.

Dengan pengaturan bawaan, server mendukung **TXT**, **NULL**, **ST**, **FT**,
**RX**, **VX**, **TU**, **HC**, **BX**, **LC**, **BO**, **KO**, **TA**, dan **RU**.

Untuk memilih alamat IPv6 tertentu, isi `2001:db8::7` atau `[2001:db8::7]`
pada **Listener IP**. Jika port sudah terpakai, pilih alamat IP VPS lain
yang portnya tersedia.

Jalankan perintah berikut untuk melihat bantuan installer.

```sh
bash /root/slowdns/install.sh --help
```

`-help` dan `-h` juga tersedia. Gunakan `install` untuk langsung memasang
tanpa membuka menu.

### 3. Melihat Public Key

Jalankan perintah berikut untuk melihat public key server.

```sh
cat /root/slowdns/server.pub
```

Simpan private key `server.key` di VPS.

### 4. Memeriksa Layanan

```sh
systemctl status slowdns
journalctl -u slowdns -f
```

Perintah pertama menampilkan status layanan. Perintah kedua menampilkan log
secara langsung. Tekan Ctrl+C untuk berhenti melihat log.

### 5. Memasang Ulang

Hentikan layanan SlowDNS sebelum mengganti berkas instalasi.

```sh
systemctl stop slowdns.service
```

Setelah layanan berhenti, unggah `install.sh` dan `slowdns` versi baru ke folder
pemasangan semula. Pertahankan `slowdns.env`, `server.key`, dan `server.pub`.

Jika ingin mengembalikan pilihan tipe server ke bawaan, setel `-record-type auto`
di `SLOWDNS_EXTRA_ARGS` dalam `slowdns.env`. Jalankan `/root/slowdns/slowdns --help`
untuk melihat pilihan yang tersedia.

Jalankan kembali installer dari folder pemasangan semula dan pilih **Install**.
Installer memakai pengaturan dan kunci yang tersimpan. Koneksi aktif terputus
sementara selama pemasangan ulang.

### 6. Menghapus Layanan

```sh
bash /root/slowdns/install.sh uninstall
```

Layanan dihentikan dan dihapus. Berkas konfigurasi, kunci, installer, dan
`slowdns` tetap tersimpan di folder pemasangan.

## English

### 1. Prepare the VPS and Files

Use a Linux VPS with systemd. Delegate your SlowDNS subdomain to the VPS
nameserver. Make sure UDP port `53` is available and allowed in the VPS firewall
and your server provider's panel. For this port, have `iptables` available for
IPv4 and `ip6tables` for IPv6, depending on the addresses you use.

Log in to the VPS as root, then create the installation folder.

```sh
mkdir -p /root/slowdns
```

Extract the package for your VPS architecture, then upload `install.sh` and
`slowdns` to that folder. The installation folder and files must be owned by
root and writable only by root.

```text
/root/slowdns/
  install.sh
  slowdns
```

### 2. Run the Installer

```sh
bash /root/slowdns/install.sh
```

Choose **1. Install**, then enter the settings below. Press Enter to use the
value shown in square brackets.

| Setting | Enter |
| --- | --- |
| Listener IP | Press Enter to use `auto` and listen on available IPv4 and IPv6. Enter one VPS IP to listen only on that address. |
| UDP port | `53`. |
| SlowDNS domain | The delegated subdomain, such as `dns.example.org`. |
| SSH/upstream destination | `127.0.0.1:22` if SSH runs on port `22` on the same VPS. |

The installer creates the configuration and key pair, then starts `slowdns`.
The configuration and keys are saved in `/root/slowdns`. Keep `install.sh` in
that folder while the service is in use.

With the default settings, the server supports **TXT**, **NULL**, **ST**,
**FT**, **RX**, **VX**, **TU**, **HC**, **BX**, **LC**, **BO**, **KO**, **TA**, and **RU**.

To listen on a specific IPv6 address, enter `2001:db8::7` or `[2001:db8::7]`
for **Listener IP**. If the port is already in use, choose another VPS IP
address where it is available.

Run the following command to see installer help.

```sh
bash /root/slowdns/install.sh --help
```

`-help` and `-h` also work. Use `install` to install directly without
opening the menu.

### 3. View the Public Key

Run the following command to see the server's public key.

```sh
cat /root/slowdns/server.pub
```

Keep the private key `server.key` on the VPS.

### 4. Check the Service

```sh
systemctl status slowdns
journalctl -u slowdns -f
```

The first command shows the service status. The second follows the live logs.
Press Ctrl+C to stop viewing the logs.

### 5. Reinstall

Stop the SlowDNS service before replacing the installation files.

```sh
systemctl stop slowdns.service
```

Once the service stops, upload the new `install.sh` and `slowdns` to the
original installation folder. Keep `slowdns.env`, `server.key`, and `server.pub`.

To restore default server type selection, set `-record-type auto` in
`SLOWDNS_EXTRA_ARGS` in `slowdns.env`. Run `/root/slowdns/slowdns --help`
to see the available options.

Run the installer again from the original installation folder and choose
**Install**. The installer uses your saved settings and keys. Active
connections are briefly interrupted during reinstallation.

### 6. Uninstall

```sh
bash /root/slowdns/install.sh uninstall
```

The service is stopped and removed. The configuration, keys, installer, and
`slowdns` remain in the installation folder.
