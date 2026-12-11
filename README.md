![Logo Nova OS](assets/nova-os/logo.png)

# NOVA OS (Pantheon Edition)

**Versi:** 1.0.0 (`nova-os-1.0.0-rc1`) | **Basis:** Ubuntu 24.04 LTS (Noble Numbat)

Distribusi Linux kustom berbasis desktop Pantheon dengan greeter `io.elementary.greeter` dan tema boot Plymouth `nova-os`.

---

## Pratinjau Visual

| Logo Nova OS | Wallpaper Desktop Pantheon |
| :---: | :---: |
| ![Logo Nova OS](assets/nova-os/logo.png)<br>`assets/nova-os/logo.png` | ![Wallpaper Nova OS](assets/nova-os/nova-os-wallpaper.png)<br>`assets/nova-os/nova-os-wallpaper.png` |

### Tampilan Boot Splash (Plymouth)

![Plymouth Boot Splash Nova OS](assets/plymouth/nova-os/plymouth_background_future.png)
`assets/plymouth/nova-os/plymouth_background_future.png`

---

# Nova OS - Panduan reproduksi PA3 (Pantheon + io.elementary.greeter + Plymouth nova-os)

Panduan ini dipakai penulis skrip dan **anggota peninjau** untuk menerapkan produk pada VM bersih.
Kerjakan berurutan. Setiap langkah punya **hasil yang diharapkan** dan **bukti yang disimpan** di `evidence/`.
Jika ada langkah yang gagal, simpan lognya, jangan dihapus: kegagalan yang tercatat adalah temuan yang sah.

Semua perintah dijalankan di Ubuntu VM (bukan di host, bukan di chroot Cubic).

## Langkah 0 - Siapkan VM bersih (di host VirtualBox)

1. Klon baseline yang belum memiliki produk tim (bukan VM prototipe PA2).
2. Buat snapshot bernama `pa3-clean` (menu Snapshots, atau `VBoxManage snapshot "<nama-vm>" take pa3-clean`).
3. Catat spesifikasi VM (CPU, RAM, disk) dan versi Ubuntu. Minimal disk: lihat `VM_MIN_DISK_GIB` di `configs/project.env`.
4. Boot VM. Buat/login akun utama `kelompok3` (sama dengan `EXPECTED_USER`).

Bukti: nama snapshot dan spesifikasi VM (catat di `evidence/PA3-vm.txt`).

## Langkah 1 - Ambil source dan tetapkan versi

Pindahkan repo ke VM dengan `scp` atau git. Jangan memakai shared folder sebagai prasyarat yang tidak dicatat.

```bash
cd ~/nova-os-revisi
mkdir -p evidence/arsip-prototipe
mv evidence/PA3-configure-run*.log evidence/PA3-test-lampiran.log evidence/arsip-prototipe/ 2>/dev/null
git init 2>/dev/null; git config user.name "Kelompok 3"; git config user.email "kelompok3@example.invalid"
git add -A && git commit -m "PA3: source untuk penerapan VM bersih"
git tag v1.0.0-pa3
{ git rev-parse HEAD; git describe --tags; } | tee evidence/PA3-commit.txt
cat /etc/os-release | tee evidence/PA3-os-sebelum.txt
{ lscpu | grep 'Model name'; free -h | sed -n 2p; df -h / | tail -1; } | tee evidence/PA3-vm.txt
```
Harapan: hash commit tercetak dan tag `v1.0.0-pa3` ada. `/etc/os-release` masih milik Ubuntu (belum Nova OS).

## Langkah 2 - Periksa source tanpa mengubah sistem

```bash
for f in scripts/*.sh scripts/lib/common.sh tests/*.sh tools/lampiran/*.sh tools/lampiran/tests/*.sh \
         services/*.sh configs/bin/nova-os-welcome; do bash -n "$f" && echo "OK $f"; done
bash tools/lampiran/tests/test-lampiran.sh 2>&1 | tee evidence/PA3-test-lampiran.log | tail -3
```
Harapan: semua `OK`. Di VM yang memiliki `kelompok3` dan `ufw`, test lampiran seharusnya tanpa FAIL.
Jika `ufw` belum ada, `install.sh` pada Langkah 3 akan memasangnya.

## Langkah 3 - Pasang paket

```bash
set -o pipefail
sudo bash scripts/install.sh --dry-run --confirm-snapshot pa3-clean 2>&1 | tee evidence/PA3-install-dry.log
sudo bash scripts/install.sh --confirm-snapshot pa3-clean 2>&1 | tee evidence/PA3-install.log
echo "install_exit=${PIPESTATUS[0]}" | tee -a evidence/PA3-install.log
```
Harapan: `install_exit=0`. Periksa sumber paket: `apt-cache policy io.elementary.greeter` menunjukkan PPA `elementary-os/stable`.
Jika `add-apt-repository` gagal (jaringan/keyserver), catat sebagai temuan reproduksi.

Satu perintah wajib diperiksa manual setelah ini: `cat /etc/lightdm/lightdm.conf.d/50-greeter.conf` jika berkas itu sudah ada
(dari prototipe), lalu bandingkan dengan `configs/lightdm/50-greeter.conf` di repo. Selisih harus diputuskan sebelum lanjut.

## Langkah 4 - Rencana (dry-run) dan keadaan sebelum

```bash
bash tests/catat-target.sh > evidence/PA3-keadaan-SEBELUM.txt
sudo bash scripts/configure.sh --dry-run --confirm-snapshot pa3-clean 2>&1 | tee evidence/PA3-configure-dry.log
echo "dry_exit=${PIPESTATUS[0]}"
bash tests/catat-target.sh > evidence/PA3-keadaan-DRYRUN.txt
diff evidence/PA3-keadaan-SEBELUM.txt evidence/PA3-keadaan-DRYRUN.txt && echo "dry-run tidak mengubah target"
```
Harapan: `dry_exit=0`, diff kosong. Baca log: setiap `[DRY-RUN] install ... <source> <tujuan>` harus menunjuk source dan tujuan yang benar.

Uji penolakan (simpan hasilnya):
```bash
sudo bash scripts/configure.sh --dryrun --confirm-snapshot x; echo "exit=$?"     # harus 64
sudo bash scripts/configure.sh; echo "exit=$?"                                    # harus 64 (tanpa snapshot)
cp -r . /tmp/uji-negatif && rm /tmp/uji-negatif/assets/plymouth/nova-os/logo_circle.png
sudo bash /tmp/uji-negatif/scripts/configure.sh --dry-run --confirm-snapshot x; echo "exit=$?"  # harus 1, preflight gagal
rm -rf /tmp/uji-negatif
```

## Langkah 5 - Penerapan run 1

Pastikan snapshot `pa3-clean` benar-benar ada di VirtualBox (skrip hanya menerima pengakuanmu).

```bash
set -o pipefail
sudo bash scripts/configure.sh --confirm-snapshot pa3-clean 2>&1 | tee evidence/PA3-configure-run1.log
echo "configure_exit=${PIPESTATUS[0]}" | tee -a evidence/PA3-configure-run1.log
bash tests/catat-target.sh > evidence/PA3-keadaan-SESUDAH-run1.txt
```
Harapan: `configure_exit=0`. Log memuat `[APPLY]` untuk berkas baru dan `[BACKUP]` untuk berkas yang diganti (misalnya
`/etc/os-release`). Catat lokasi backup `/var/backups/nova-os-pa3/<waktu>/`. Catat juga baris `[INFO] tema Plymouth sebelumnya`.

Pemeriksaan langsung (simpan keluarannya):
```bash
update-alternatives --display default.plymouth | tee evidence/PA3-plymouth.txt
lsinitramfs /boot/initrd.img-$(uname -r) | grep nova-os | tee -a evidence/PA3-plymouth.txt
lightdm --show-config | grep -iE 'greeter-session|user-session' | tee evidence/PA3-lightdm.txt
systemctl show nova-os-health.service -p User -p Group -p NoNewPrivileges -p ProtectSystem -p Result | tee evidence/PA3-service.txt
```
Harapan: `lsinitramfs` menampilkan berkas `nova-os`, `greeter-session=io.elementary.greeter`, `User=nova-os-svc`, `Result=success`.

## Langkah 6 - Reboot dan bukti runtime

```bash
sudo reboot
```
Ambil screenshot: **(a)** splash Plymouth saat boot, **(b)** layar login io.elementary.greeter, **(c)** desktop akun baru (Langkah 7).
Jika tidak sempat memotret splash, rekam layar VM atau jelaskan batas pengamatannya di laporan. Jangan menyatakan splash
berhasil hanya dari `lsinitramfs`.

Jika layar login tidak muncul: pindah ke TTY (Ctrl+Alt+F3), lalu
```bash
sudo cp ~/nova-os-revisi/configs/lightdm/recovery/50-greeter.conf /etc/lightdm/lightdm.conf.d/50-greeter.conf
sudo systemctl restart lightdm
```
Catat kejadian ini sebagai temuan dan jangan menandainya PASS.

## Langkah 7 - Uji akun baru dan tes penerimaan

```bash
sudo bash tests/pa3-03-akun-baru.sh 2>&1 | tee evidence/PA3-akun-baru.log            # membuat lalu menghapus akun uji
bash tests/custom-test.sh 2>&1 | tee evidence/PA3-custom-test.log                   # sebagai akun biasa
sudo bash tools/lampiran/l1-uji-izin.sh 2>&1 | tee evidence/PA3-uji-izin.log
```
Lalu buat akun uji yang tetap ada untuk screenshot desktop:
```bash
sudo adduser ujibaru
```
Logout, login sebagai `ujibaru`, dan potret: wallpaper, dock, halaman sambutan (muncul sekali), banner terminal.
Di sesi itu jalankan juga `dconf dump /io/elementary/dock/ | tee evidence/PA3-dock-akunbaru.txt`.
Bukti akun lama tidak berubah: `sha256sum ~kelompok3/.bashrc` dicatat sebelum Langkah 5 dan sesudahnya (harus sama).

## Langkah 8 - Run 2 (pengulangan)

```bash
set -o pipefail
sudo bash scripts/configure.sh --confirm-snapshot pa3-clean 2>&1 | tee evidence/PA3-configure-run2.log
echo "configure_exit=${PIPESTATUS[0]}" | tee -a evidence/PA3-configure-run2.log
bash tests/catat-target.sh > evidence/PA3-keadaan-SESUDAH-run2.txt
diff evidence/PA3-keadaan-SESUDAH-run1.txt evidence/PA3-keadaan-SESUDAH-run2.txt && echo "target identik"
echo "APPLY di run2: $(grep -c '\[APPLY\]' evidence/PA3-configure-run2.log)"
```
Harapan: `configure_exit=0`, target identik, dan `APPLY di run2: 0` (semua `[SKIP]`). Catat tiap perbedaan dan
jelaskan (misalnya `update-locale` atau UFW yang dijalankan ulang tanpa mengubah hasil). Pastikan juga: banner tidak ganda,
dock tidak bertambah, pilihan `kelompok3` tidak berubah. `exit 0` saja belum membuktikan idempotensi.

## Langkah 9 - Keamanan, resource, dan isolasi (PA3-08)

```bash
sudo ufw status verbose | tee evidence/PA3-ufw.txt
ss -lntup | tee evidence/PA3-port.txt
journalctl -u nova-os-health.service -b --no-pager | tee evidence/PA3-journal.txt
sudo bash tools/lampiran/l3-isolasi.sh periksa | tee evidence/PA3-isolasi-0.txt
sudo bash tools/lampiran/l3-isolasi.sh pasang  | tee evidence/PA3-isolasi-1.txt
sudo bash tools/lampiran/l3-isolasi.sh uji     | tee evidence/PA3-isolasi-2.txt
sudo bash tools/lampiran/l3-isolasi.sh periksa | tee evidence/PA3-isolasi-3.txt
df -h / ; free -h ; journalctl --disk-usage
```
Jika `l3-isolasi.sh uji` menunjukkan service gagal, itu temuan: catat dan ubah templat dengan alasan teknis (jangan melemahkan
tanpa alasan). Catat satu batasan yang belum selesai.

## Langkah 10 - Uji pemulihan (PA3-08)

Pada **salinan VM atau setelah snapshot**, pilih satu konfigurasi non-boot:
1. Simpan hash `/etc/xdg/mimeapps.list`, ubah `configs/mimeapps.list` di repo, jalankan `configure.sh`, periksa hash dan fungsi.
2. Kembalikan source (`git checkout configs/mimeapps.list`), jalankan lagi, periksa hash kembali ke awal.
3. Baca lokasi `[BACKUP]` dari log. Backup hanya berisi berkas lama yang diganti, bukan keadaan seluruh VM.

Untuk Plymouth: `sudo update-alternatives --set default.plymouth <tema-lama>` lalu `sudo update-initramfs -u`. Untuk kegagalan boot/login yang
tidak bisa diakses, pulihkan snapshot `pa3-clean`.

## Langkah 11 - Anggota peninjau

Anggota yang **bukan** penulis skrip mengikuti panduan ini dari Langkah 0 pada salinan baseline lain. Peninjau mencatat:
langkah yang tidak jelas, langkah manual tambahan yang diperlukan, dan perbedaan hasil dengan run penulis.
Simpan di `evidence/PA3-review-<nama>.md` dan perbarui `docs/component-register.md` (kolom Status).

## Selesai PA3 bila

- Run 1 dan run 2 sukses dengan exit code tercatat dan target identik.
- Splash, greeter, dan akun baru terbukti dengan screenshot (bukan akun `kelompok3`).
- `pa3-03-akun-baru.sh` dan `custom-test.sh` lulus pada VM bersih.
- Peninjau berhasil mereproduksi dan temuan dicatat.
- Commit/tag dan bukti PA3-01 sampai PA3-09 terkumpul.

Baru setelah itu bahan siap dibawa ke Cubic (PA4).
