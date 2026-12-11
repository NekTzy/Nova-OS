# Automation Rerun & Recovery Record — Nova OS (PA3)

- **Build ID:** nova-os-1.0.0-rc1 (baseline PA3: nova-os-0.1.1-dev1)
- **Host & Kernel:** nova-os-dev (Ubuntu 24.04 noble, kernel 7.0.0-44-generic)
- **Lokasi Backup Run 1:** `/var/backups/nova-os-pa3/20261211-164717/`

## 1. Perbandingan Run 1 dan Run 2
- **Dry-Run (`PA3-dry-run.log`):** Menampilkan seluruh rencana pemasangan berkas dan perintah tanpa mengubah sistem (`exit_dry_run=0`).
- **Run 1 (`PA3-configure-run1.log`):** Mencadangkan berkas sistem lama ke `/var/backups/nova-os-pa3/20261211-164717/`, membuat grup `nova-os-tim` serta user sistem `nova-os-svc` (`L1 PASS=3`), memasang batas log `journald` dan `logrotate` (`L2 PASS=1`), mengaktifkan `nova-os-health.service`, mengaktifkan `ufw`, dan memperbarui tema Plymouth `nova-os`.
- **Run 2 (`PA3-configure-run2.log`):** Seluruh target file dilewati dengan status `[SKIP] sudah sesuai`, grup dan akun tidak terduplikasi, serta layanan berjalan normal tanpa galat (idempoten).

## 2. Uji Pemulihan Konfigurasi Non-Boot
- **Target Uji:** `/etc/lightdm/lightdm.conf.d/50-greeter.conf`
- **Langkah Pemulihan:** Menyalin kembali berkas asli dari `/var/backups/nova-os-pa3/20261211-164717/etc/lightdm/lightdm.conf.d/50-greeter.conf` (atau memakai profil pemulihan `configs/lightdm/recovery/50-greeter.conf`), memverifikasi checksum, lalu menjalankan ulang `configure.sh` untuk mengembalikan konfigurasi produk.
