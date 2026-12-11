# Nova OS 0.1.1 — Spesifikasi Sistem
- **Base:** Ubuntu 24.04 LTS (amd64)
- **Desktop & Display Manager:** Pantheon (`elementary-desktop`) & LightDM (`io.elementary.greeter`, locale `en_US.UTF-8`)
- **Aplikasi Media Bawaan (APT):** VLC, Lollypop, gThumb, Audacity, HandBrake, FFmpeg, GStreamer libav, Spotify (`repository.spotify.com`)
- **Konfigurasi Otomatis:** GSettings override (`zz_nova-os-wallpaper`, `zz_nova-os-dock`), asosiasi MIME `/etc/xdg/mimeapps.list`, dan templat `/etc/skel`

## Keputusan PA3
- **Akun service:** `nova-os-svc` (primary group `nova-os-tim`), dibuat oleh `tools/lampiran/l1-akun.sh`. Menggantikan akun
  `nova-health` pada prototipe PA2 agar tidak ada dua akun dengan izin direktori yang berbenturan.
  Mengganti nama: set `LAB_SVC_USER` dan ubah `User=`/`Group=` di `configs/systemd/nova-os-health.service`.
- **Izin:** `/etc/nova-os` root:root 0755; `/var/lib/nova-os` root:nova-os-tim 2770; `/var/log/nova-os` nova-os-svc:adm 0750 (kebijakan L1).
- **Jaringan:** tidak ada port produk. UFW: deny incoming, allow outgoing. Service tidak membuka listener.
- **Greeter:** `io.elementary.greeter` (PPA elementary-os/stable) dipilih lewat `configs/lightdm/50-greeter.conf`.
  Pemulihan dari TTY memakai `configs/lightdm/recovery/50-greeter.conf` (lightdm-gtk-greeter tetap terpasang).
- **Plymouth:** tema `nova-os` (turunan GPL-2+ dari tema "futureprototype"), dipilih via `update-alternatives` + `update-initramfs -u` (mode vm).
- **Sumber paket:** Ubuntu noble (main/universe), PPA elementary-os/stable (bertanda tangan, tanpa `[trusted=yes]`), repo Spotify (signed-by).
- **Penanganan error:** preflight source sebelum perubahan; argumen tidak dikenal ditolak; skrip lampiran berstatus BLOCKED dicatat sebagai temuan.

## Matriks runtime VM vs image (PA3-09)
| Operasi | VM (mode vm) | Image Cubic (mode image, PA4) |
|---|---|---|
| Pasang paket | langsung | di chroot, tanpa service aktif |
| Salin berkas (aset, greeter, skel, gschema) | langsung | boleh |
| Akun/group (l1-akun) | langsung | boleh; keanggotaan pengguna menunggu first boot |
| `systemctl enable --now`, `ufw` | langsung | hanya `enable` (`--root=/`); ufw menunggu first boot |
| `glib-compile-schemas` | langsung | boleh |
| `update-alternatives` Plymouth | langsung | boleh |
| `update-initramfs -u` | langsung | ditunda ke PA4 |
| Default dconf/dock, sambutan | uji akun baru | uji setelah ISO diboot |
