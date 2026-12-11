# Perubahan PA3 pada repo nova-os

Dasar: `nova-os.zip` asli. Semua perubahan diuji sebatas sintaks, dry-run, dan uji fungsi `install_file` di sandbox
(bukan di Ubuntu/Pantheon VM). Penerapan nyata dan uji reboot tetap harus dilakukan di VM bersih.

## Diubah
| Berkas | Perubahan |
|---|---|
| `scripts/lib/common.sh` | `parse_mutation_args` menolak argumen tidak dikenal, mewajibkan `--confirm-snapshot` untuk penerapan nyata, dan membaca `--mode`. `install_file` menolak source hilang, melewati target yang sudah sesuai (idempotensi), dan membuat backup ke `/var/backups/nova-os-pa3/<waktu>/`. |
| `scripts/configure.sh` | Ditulis ulang: memakai `common.sh`, `require_root`, `require_supported_target`; preflight semua source; semua penulisan via `install_file`/`run_cmd`; akun+izin via `l1-akun.sh`; log via `l2-log.sh --pasang`; service dari repo; Plymouth + `update-initramfs -u` (mode vm). |
| `scripts/install.sh` | Memakai `common.sh`, dry-run, `add-apt-repository` (tanpa `[trusted=yes]`, tanpa PPA daily, tanpa sumber universe ganda), kunci Spotify `signed-by`, parser daftar paket yang aman terhadap komentar. |
| `packages/custom.list` | Ditambah komentar alasan pada baris tersendiri dan paket `ufw` (configure.sh dan lampiran L1 memerlukannya). |
| `assets/plymouth/nova-os/` | `debian.png` -> `wordmark.png` (isinya wordmark Nova OS) dan satu baris `Image()` di `nova-os.script`. `splash.script` tidak lagi dipasang. |
| `docs/architecture.md` | Ditambah keputusan PA3 (akun, izin, jaringan, greeter, Plymouth, sumber paket) dan matriks VM vs image. |

## Ditambah
`services/nova-os-health.sh`, `services/nova-os-feature-self-test.sh`, `configs/systemd/nova-os-health.service`,
`configs/lightdm/50-greeter.conf`, `configs/lightdm/recovery/50-greeter.conf`, `configs/bin|xdg|applications/nova-os-welcome*`,
`README.md` (panduan reproduksi), `tests/catat-target.sh`, `tests/test-lib.sh` (sebelumnya 0 byte), `tests/custom-test.sh`, `tests/pa3-03-akun-baru.sh`,
`docs/component-register.md`, `docs/pa3-03-pengguna-baru.md`.

## Dihapus
- `assets/project.env` (kembar `configs/project.env`).
- `configs/security/*` dan `configs/systemd/isolasi-service.conf` (salinan mentah templat lampiran; sumber resmi tetap `tools/lampiran/templates/`).
- Salinan `mimeapps.list` di `/etc/skel` (dipasang hanya ke `/etc/xdg`).
- Akun `nova-health` + `useradd`/`chown` manual (digantikan `nova-os-svc` dari `l1-akun.sh`).

## Harus kamu periksa sebelum dipakai
1. `configs/lightdm/50-greeter.conf` direkonstruksi dari `lightdm --show-config`. Bandingkan dengan `sudo cat /etc/lightdm/lightdm.conf.d/50-greeter.conf` di VM.
2. VM prototipe lama masih punya akun `nova-health` dan berkas `50-nova-os-locale.conf`; gunakan VM bersih (snapshot `pa3-clean`).
3. Konfirmasi ID `.desktop` dan key `io.elementary.dock launchers` (lihat `docs/component-register.md`).
4. `add-apt-repository ppa:elementary-os/stable` butuh akses ke keyserver Launchpad dari VM.
5. Belum diuji: apply nyata, reboot, Plymouth/greeter tampil, UFW, `l3-isolasi.sh pasang/uji` (sengaja tidak dipasang otomatis).
