# Component Register - Nova OS 1.0.0 (PA3-01)

Dasar penyusunan: `scripts/configure.sh`, `scripts/install.sh`, `packages/custom.list`, `configs/`, `assets/`.
Kolom **Jenis**: `TIM` = aset/konfigurasi buatan tim, `UBUNTU` = komponen bawaan/repo Ubuntu,
`PIHAK3` = paket dari repo luar (PPA/Spotify), `DATA` = data pengguna yang TIDAK boleh dibawa ke rilis.
Kolom **Status** diisi sesudah diverifikasi di VM (v = sudah, ? = belum, ! = ada masalah, lihat Temuan).

## 1. Berkas yang dipasang ke sistem

| ID | Area | Source (repo) | Target | Mode/pemilik | Jenis | Cara verifikasi | Pemulihan | Status |
|---|---|---|---|---|---|---|---|---|
| F01 | Identitas OS | `configs/os-release` | `/etc/os-release` | 0644 root | TIM | `grep ID=nova-os /etc/os-release` | `/etc/os-release` lama dari backup (symlink ke `../usr/lib/os-release`, catat sebelum ditimpa) | ? |
| F02 | Identitas tambahan | `configs/os-release` | `/etc/trpl-custom-os-release` | 0644 root | TIM | cocok dengan `project.env` dan self-test | hapus berkas | ? |
| F03 | Aset sistem | `assets/nova-os/*` | `/usr/share/nova-os/` | 0644 root (folder 0755) | TIM | `welcome.html`, `logo.svg`, `banner.txt` terbaca | hapus folder | ? |
| F04 | Wallpaper | `assets/nova-os/nova-os-wallpaper.png` | `/usr/share/backgrounds/nova-os-wallpaper.png` | 0644 root | TIM | sama dengan `BRANDING_WALLPAPER_PATH` | hapus berkas | ? |
| F05 | Ikon sistem | `assets/nova-os/logo.svg` | `/usr/share/pixmaps/nova-os-mark.svg` | 0644 root | TIM | sama dengan `BRANDING_LOGO_PATH` dan `LOGO=` di os-release | hapus berkas | ? |
| F06 | Wallpaper bawaan elementary | symlink | `/usr/share/backgrounds/elementaryos-default` | symlink | TIM (menimpa path paket?) | `readlink -f`; `dpkg -S` path ini | kembalikan target semula | ! |
| F07 | Konfigurasi proyek | `configs/project.env` | `/etc/nova-os/project.env` | 0644 root | TIM | `diff` dengan repo | hapus berkas | ? |
| F08 | Default wallpaper | `configs/zzzz_nova-os-wallpaper.gschema.override` | `/usr/share/glib-2.0/schemas/` + `glib-compile-schemas` | 0644 root | TIM | `GSETTINGS_BACKEND=memory gsettings get org.gnome.desktop.background picture-uri` | hapus override, kompilasi ulang schema | ? |
| F09 | Default dock | `configs/zz_nova-os-dock.gschema.override` | `/usr/share/glib-2.0/schemas/` | 0644 root | TIM | `gsettings get io.elementary.dock launchers`; ID `.desktop` ada di `/usr/share/applications` | sama dengan F08 | ? |
| F10 | MIME default sistem | `configs/mimeapps.list` | `/etc/xdg/mimeapps.list` | 0644 root | TIM | `xdg-mime query default video/mp4` pada akun baru | hapus berkas | ? |
| F11 | Template akun | `configs/skel/.bashrc` | `/etc/skel/.bashrc` | 0644 root | TIM | akun baru menerima banner | kembalikan dari backup | ? |
| F12 | Template akun | `configs/skel/.config/neofetch/config.conf` | `/etc/skel/.config/neofetch/config.conf` | 0644 root | TIM | ada di home akun baru | hapus berkas | ? |
| F13 | Template akun (duplikat F10) | `configs/mimeapps.list` | `/etc/skel/.config/mimeapps.list` | 0644 root | TIM | - | **HAPUS dari configure.sh** (salinan ganda) | ! |
| F14 | Batas log | `configs/security/journald-produk.conf` | `/etc/systemd/journald.conf.d/nova-os.conf` | 0644 root | TIM | `systemctl show systemd-journald -p ...`; `journalctl --disk-usage` | hapus, restart journald | ? |
| F15 | Rotasi log | `configs/security/logrotate-produk` | `/etc/logrotate.d/nova-os` | 0644 root | TIM | `logrotate -d /etc/logrotate.d/nova-os` | hapus berkas | ! |
| F16 | Skrip kesehatan | (heredoc di configure.sh) | `/usr/local/bin/nova-os-health` | 0755 root | TIM | `nova-os-health` mencetak `OK` | hapus berkas | ! |
| F17 | Skrip self-test fitur | (heredoc di configure.sh) | `/usr/local/bin/nova-os-feature-self-test` | 0755 root | TIM | dijalankan sebagai akun biasa | hapus berkas | ! |
| F18 | Unit service | (heredoc di configure.sh) | `/etc/systemd/system/nova-os-health.service` | 0644 root | TIM | `systemctl show -p User -p NoNewPrivileges -p ProtectSystem`; `journalctl -u` | `systemctl disable`, hapus unit, `daemon-reload` | ! |
| F19 | Isolasi service (hasil L3) | `configs/systemd/isolasi-service.conf` | belum dipasang | - | TIM | - | - | ! |
| F20 | Tema Plymouth | `assets/plymouth/nova-os/*` | `/usr/share/plymouth/themes/nova-os/` | 0644 root | TIM (turunan GPL-2+ "futureprototype") | `lsinitramfs /boot/initrd.img-$(uname -r) \| grep nova-os`; boot nyata | `update-alternatives --set` ke tema lama + `update-initramfs -u`; atau snapshot | ! |
| F21 | Greeter LightDM | `/etc/lightdm/lightdm.conf.d/50-greeter.conf` (HANYA di VM) | sama | 0644 root | TIM | `lightdm --show-config`; login nyata | berkas cadangan greeter-gtk dari TTY | ! |
| F22 | Locale greeter | (printf di configure.sh) | `/etc/lightdm/lightdm.conf.d/50-nova-os-locale.conf` | root | TIM | `lightdm --show-config` menampilkan sumbernya | hapus berkas | ! |
| F23 | Sambutan (PA3-03) | `configs/bin`, `configs/xdg`, `configs/applications` | `/usr/local/lib/nova-os`, `/etc/xdg/autostart`, `/usr/share/applications` | 0755 / 0644 | TIM | akun baru melihat sambutan sekali | hapus ketiga berkas | ? |

## 2. Tindakan sistem (bukan berkas)

| ID | Tindakan | Di mana | Verifikasi | Pemulihan | Mode image (PA4)? |
|---|---|---|---|---|---|
| A01 | `update-locale LANG=... LC_ALL=...` | configure.sh bagian 3 | `locale`, `/etc/default/locale` | kembalikan isi lama | tunda |
| A02 | `useradd --system nova-health` | bagian 7 | `getent passwd nova-health` | `userdel nova-health` | boleh |
| A03 | `chown -R nova-health` pada `/var/lib/nova-os`, `/var/log/nova-os` | bagian 7 | `stat -c '%U:%G %a'` | chown ke root | boleh |
| A04 | `systemctl enable --now nova-os-health.service` | bagian 8 (vm) | `systemctl is-enabled`, `journalctl -u` | `disable --now` | enable saja, tanpa `--now` |
| A05 | `ufw default deny incoming` + `ufw --force enable` | bagian 8 | `ufw status verbose`, `ss -lntup` | `ufw disable` / snapshot | sunting konfigurasi, jangan jalankan ufw |
| A06 | `update-alternatives --set default.plymouth` | bagian 9 | `update-alternatives --display default.plymouth` | pilih tema lama | tunda ke PA4 |
| A07 | `update-initramfs -u` | **belum ada di skrip** | `lsinitramfs ... \| grep nova-os` | pilih tema lama + ulangi | tunda ke PA4 |
| A08 | `glib-compile-schemas` | bagian 4 | self-test (`--dry-run`) | hapus override + kompilasi ulang | boleh |

## 3. Paket (`packages/custom.list`)

Alasan ditulis di sini karena `install.sh` membaca daftar dengan `grep -vE '^\s*(#|$)'`: komentar di akhir baris
paket TIDAK dibuang dan akan merusak `apt-get install`. Bila ingin komentar, tulis pada baris tersendiri.

| Paket | Sumber (verifikasi `apt-cache policy`) | Jenis | Alasan |
|---|---|---|---|
| elementary-desktop | PPA elementary-os/stable | PIHAK3 | desktop Pantheon sebagai produk utama |
| io.elementary.greeter | PPA elementary-os/stable (terkonfirmasi di VM) | PIHAK3 | layar login Pantheon |
| vlc | Ubuntu (universe/main) | UBUNTU | pemutar video bawaan dock |
| lollypop | Ubuntu (universe) | UBUNTU | pemutar musik |
| gthumb | Ubuntu | UBUNTU | penampil gambar |
| audacity | Ubuntu (universe) | UBUNTU | penyuntingan audio |
| handbrake | Ubuntu (universe) | UBUNTU | konversi video |
| ffmpeg | Ubuntu | UBUNTU | kodek/alat media |
| gstreamer1.0-libav | Ubuntu | UBUNTU | kodek untuk aplikasi GStreamer |
| spotify-client | repository.spotify.com (non-free) | PIHAK3 | layanan musik; **tanyakan apakah repo luar ini sesuai kebijakan kelas** |
| neofetch | Ubuntu (universe) | UBUNTU | banner info sistem di terminal |
| chafa | Ubuntu (universe) | UBUNTU | kemungkinan backend gambar neofetch (KONFIRMASI atau hapus) |
| curl, gpg | Ubuntu | UBUNTU | mengambil dan memasang kunci repo; sudah dipasang oleh `install.sh`, duplikat di daftar |

## 4. Data pengguna yang tidak boleh masuk rilis

Home akun `kelompok3` (termasuk `.bash_history`, `.ssh`, `.gnupg`, `.cache`, `.mozilla`/profil browser, keyring),
`/home` secara umum, folder bersama VirtualBox, dan hasil `dconf dump /` utuh. Satu-satunya sumber default
pengguna adalah `configs/skel/` dan `gschema.override`. Audit: `grep -rIn '/home/\|kelompok3' configs/` (hasil
saat ini: hanya komentar bawaan neofetch).

## 5. Temuan dan pekerjaan manual yang masih harus diotomasi

1. F21: `50-greeter.conf` hanya ada di VM, tidak ada di repo. Salin ke `configs/lightdm/50-greeter.conf`.
2. A07: `update-initramfs -u` belum ada, tema Plymouth tidak akan tampil saat boot.
3. F15: `logrotate-produk` masih berisi `@OS_ID@` dan `@SVC_USER@`.
4. F16-F18: heredoc di dalam `configure.sh`; pindahkan ke `services/` dan `configs/systemd/`.
5. F19: `isolasi-service.conf` belum dipasang atau belum diputuskan tidak dipakai (catat alasannya).
6. F06/F13: periksa kepemilikan path paket dan hapus salinan MIME ganda.
7. install.sh: `[trusted=yes]` pada PPA, PPA daily, dan sumber universe ganda.

## 6. Tugas individu (isi per anggota)

| Anggota | Perubahan milik anggota lain yang ditelusuri | Source -> target | Perintah pemeriksa | Hasil |
|---|---|---|---|---|
| | | | | |
