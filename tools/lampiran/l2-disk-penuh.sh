#!/usr/bin/env bash
# L2 — Simulasi disk penuh dan inode habis secara AMAN pada disk virtual kecil (REQ-MON-01).
# Disk sistem tidak disentuh: skrip membuat file image, memasangnya sebagai loop device,
# lalu memenuhi isinya. Semua dilepas kembali di akhir, juga bila skrip dihentikan.
# Pakai: sudo ./l2-disk-penuh.sh [--ukuran 64M] [--inode 256]
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"
UKURAN="64M"; INODE="256"
while (( $# )); do
  case "$1" in
    --ukuran) UKURAN="${2:?}"; shift ;;
    --inode) INODE="${2:?}"; shift ;;
    *) printf 'Opsi tidak dikenal: %s\n' "$1" >&2; exit 64 ;;
  esac
  shift
done
[[ "${UKURAN}" =~ ^[0-9]+M$ && "${UKURAN%M}" -ge 16 && "${UKURAN%M}" -le 512 ]] || { echo "--ukuran 16M..512M" >&2; exit 64; }
[[ "${INODE}" =~ ^[0-9]+$ && "${INODE}" -ge 64 && "${INODE}" -le 4096 ]] || { echo "--inode 64..4096" >&2; exit 64; }
perlu_root
mulai_bukti L2 disk-penuh

IMG="/var/tmp/${OS_ID}-latihan-disk.img"
MNT="/mnt/${OS_ID}-latihan"
LOOP=""
bersihkan() {
  trap - ERR
  set +e
  if mountpoint -q "${MNT}" 2>/dev/null; then umount "${MNT}"; fi
  local l
  for l in ${LOOP} $(losetup -j "${IMG}" -O NAME -n 2>/dev/null); do losetup -d "${l}" 2>/dev/null; done
  rm -f "${IMG}"; rmdir "${MNT}" 2>/dev/null
  printf '[INFO] disk latihan dilepas dan dihapus\n'
}
trap bersihkan EXIT
trap 'exit 130' INT TERM

if mountpoint -q "${MNT}" 2>/dev/null || [[ -e "${IMG}" ]]; then
  info "Sisa percobaan sebelumnya ditemukan; dibersihkan dahulu"
  bersihkan
fi
info "Membuat disk virtual ${UKURAN} dengan ${INODE} inode di ${IMG}"
truncate -s "${UKURAN}" "${IMG}"
LOOP="$(losetup --find --show "${IMG}")"
mkfs.ext4 -q -F -N "${INODE}" -L latihan "${LOOP}"
install -d "${MNT}"
mount "${LOOP}" "${MNT}"
PELAKU="${LAB_SVC_USER}"
id "${PELAKU}" >/dev/null 2>&1 || { PELAKU="nobody"; info "akun ${LAB_SVC_USER} belum ada (l1-akun.sh); memakai nobody"; }
install -d -o "${PELAKU}" -m 0750 "${MNT}/log" "${MNT}/cache"
lihat lsblk -o NAME,SIZE,MOUNTPOINT "${LOOP}"
lihat df -h "${MNT}"
lihat df -i "${MNT}"
printf '\n$ tune2fs -l %s | grep -E "Reserved block count|Block count|Inode count"\n' "${LOOP}"
tune2fs -l "${LOOP}" | grep -E "^(Reserved block count|Block count|Inode count)"

# Meniru service: menulis satu burst log 1 MB sebagai akun service (bukan root).
sebagai_service() { runuser -u "${PELAKU}" -- sh -c "$1" 2>&1; }
tulis_log() { sebagai_service "head -c 1048576 /dev/zero | tr '\\0' 'x' >> '${MNT}/log/service.log'"; }

printf '\n== Skenario A: ruang (blok) habis ==\n'
if pesan="$(tulis_log)"; then ok "sebelum penuh: service dapat menulis log"; else gagal "sebelum penuh sudah gagal: ${pesan}"; fi
info "Service yang lepas kendali menulis file besar (sebagai ${PELAKU})"
printf '\n$ runuser -u %s -- dd if=/dev/zero of=%s/log/debug-dump.bin bs=1M\n' "${PELAKU}" "${MNT}"
sebagai_service "dd if=/dev/zero of='${MNT}/log/debug-dump.bin' bs=1M status=none" || true
lihat df -h "${MNT}"
if pesan="$(tulis_log)"; then gagal "log masih dapat ditulis padahal disk penuh"
else ok "gejala terlihat pada service: ${pesan##*: }"; fi
if printf 'catatan admin\n' > "${MNT}/catatan-root.txt" 2>/dev/null; then
  ok "root MASIH dapat menulis: blok cadangan (reserved) ext4 menyelamatkan admin untuk memperbaiki"
  rm -f "${MNT}/catatan-root.txt"
fi
info "Diagnosis: cari pemakan ruang terbesar"
lihat du -xh --max-depth=2 "${MNT}"
info "Pemulihan: hapus/kecilkan penyebab, BUKAN log service yang sedang dipakai"
rm -f "${MNT}/log/debug-dump.bin"
if pesan="$(tulis_log)"; then ok "setelah pemulihan: service kembali dapat menulis log"; else gagal "masih gagal: ${pesan}"; fi
lihat df -h "${MNT}"

printf '\n== Skenario B: inode habis (df -h masih terlihat lega) ==\n'
info "Service membuat banyak file kecil (cache/sesi) sebagai ${PELAKU}"
printf '\n$ runuser -u %s -- sh -c "while :> cache/fN; do N=N+1; done"\n' "${PELAKU}"
n="$(sebagai_service "n=0; while true 2>/dev/null > \"${MNT}/cache/f\$n\"; do n=\$((n+1)); [ \$n -lt 100000 ] || break; done; echo \$n" || true)"
info "berhasil membuat ${n} file kecil sebelum gagal"
lihat df -h "${MNT}"
lihat df -i "${MNT}"
if tulis_log >/dev/null; then info "menambah isi file yang SUDAH ada masih berhasil (tidak butuh inode baru)"; fi
if pesan="$(sebagai_service "true > '${MNT}/log/rotasi-baru.log'")"; then gagal "file baru masih dapat dibuat"
else ok "gejala terlihat: file baru gagal dibuat (${pesan##*: }) walaupun df -h masih lega"; fi
info "Diagnosis: folder dengan jumlah file terbanyak"
printf '\n$ find %s -xdev -type f | cut -d/ -f1-4 | sort | uniq -c | sort -rn | head\n' "${MNT}"
find "${MNT}" -xdev -type f | cut -d/ -f1-4 | sort | uniq -c | sort -rn | head
rm -rf "${MNT}/cache"
if sebagai_service "true > '${MNT}/log/rotasi-baru.log'" >/dev/null; then ok "setelah pemulihan: file baru dapat dibuat kembali"; fi
lihat df -i "${MNT}"

printf '\n== Kondisi disk sistem yang sebenarnya (bandingkan dengan monitoring produk) ==\n'
lihat df -h / /var
lihat df -i / /var
selesai
