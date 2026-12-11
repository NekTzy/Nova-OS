#!/usr/bin/env bash
# L2 — Mengukur dan membatasi pertumbuhan log (REQ-LOG-01, REQ-MON-01).
# Pakai: sudo ./l2-log.sh                 laporan pemakaian log (hanya membaca)
#        sudo ./l2-log.sh --pasang [--dry-run]
#             pasang batas journald dan aturan logrotate dari templates/
#        sudo ./l2-log.sh --uji-tumbuh    tulis ±4 MB ke /var/log/<OS_ID>/latihan.log,
#             paksa rotasi, lalu tunjukkan hasilnya. File latihan dihapus di akhir.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"
MODE="laporan"
for a in "$@"; do
  case "$a" in
    --pasang) MODE="pasang" ;;
    --uji-tumbuh) MODE="uji" ;;
    --dry-run) LAB_DRY_RUN="yes" ;;
    *) printf 'Opsi tidak dikenal: %s\n' "$a" >&2; exit 64 ;;
  esac
done
perlu_root
mulai_bukti L2 "log-${MODE}"

JCONF="/etc/systemd/journald.conf.d/50-${OS_ID}.conf"
LCONF="/etc/logrotate.d/${OS_ID}"

laporan() {
  printf '== Ruang disk yang dipakai log ==\n'
  lihat df -h /var/log
  lihat du -sh /var/log
  if [[ -d /var/log/journal || -d /run/log/journal ]]; then lihat journalctl --disk-usage; fi
  printf '\n== 10 file/folder terbesar di /var/log ==\n'
  du -ah /var/log 2>/dev/null | sort -rh | head -10
  if [[ -d "${LAB_VARLOG}" ]]; then lihat ls -la "${LAB_VARLOG}"; fi
  if systemd_aktif; then
    printf '\n== Unit paling banyak menulis journal (boot ini) ==\n'
    journalctl -b -o json --output-fields=_SYSTEMD_UNIT 2>/dev/null \
      | grep -o '"_SYSTEMD_UNIT":"[^"]*"' | sort | uniq -c | sort -rn | head -8 || true
    lihat journalctl -u "${CUSTOM_SERVICE}" -b --no-pager -n 5
  else
    tunda "systemd bukan PID 1 di lingkungan ini; jalankan laporan journal di VM"
  fi
  for f in "${JCONF}" "${LCONF}"; do
    if [[ -f "$f" ]]; then ok "REQ-LOG-01 batas log terpasang: ${f}"; else gagal "REQ-LOG-01 belum ada ${f} (jalankan --pasang)"; fi
  done
}

pasang() {
  pasang_template "${LAB_DIR}/templates/journald-produk.conf" "${JCONF}" 0644
  pasang_template "${LAB_DIR}/templates/logrotate-produk" "${LCONF}" 0644
  [[ "${LAB_DRY_RUN}" == "yes" ]] && return 0
  if systemd_aktif; then
    ubah systemctl restart systemd-journald
    lihat systemd-analyze cat-config systemd/journald.conf
  else
    tunda "restart systemd-journald dilewati (systemd bukan PID 1)"
  fi
  if id "${LAB_SVC_USER}" >/dev/null 2>&1; then
    if logrotate -d "${LCONF}" > /tmp/l2-logrotate-debug.$$ 2>&1; then
      ok "REQ-LOG-01 sintaks ${LCONF} valid (logrotate -d)"
    else
      gagal "REQ-LOG-01 logrotate menolak ${LCONF}"; cat /tmp/l2-logrotate-debug.$$
    fi
    rm -f /tmp/l2-logrotate-debug.$$
  else
    tunda "akun ${LAB_SVC_USER} belum ada; jalankan l1-akun.sh agar aturan 'su' valid"
  fi
}

uji_tumbuh() {
  [[ -d "${LAB_VARLOG}" ]] || { tunda "${LAB_VARLOG} belum ada; jalankan l1-akun.sh"; return; }
  [[ -f "${LCONF}" ]] || { tunda "${LCONF} belum ada; jalankan --pasang"; return; }
  local log="${LAB_VARLOG}/latihan.log" state="/tmp/l2-logrotate.state.$$"
  info "Menulis log latihan ±4 MB sebagai ${LAB_SVC_USER} (file dibuat oleh akun service, bukan root)"
  runuser -u "${LAB_SVC_USER}" -- sh -c 'cat > "$1"' sh "${log}" < <(
    awk -v id="${OS_ID}" -v t="$(date -Iseconds)" \
      'BEGIN { for (i = 1; i <= 60000; i++) printf "%s %s latihan baris %06d status=OK beban=%d\n", t, id, i, i % 97 }')
  lihat ls -lh "${log}"
  lihat logrotate --state "${state}" --force --verbose "${LCONF}"
  lihat ls -lh "${LAB_VARLOG}"
  if compgen -G "${LAB_VARLOG}/latihan.log.1*" >/dev/null; then ok "REQ-LOG-01 rotasi menghasilkan latihan.log.1"
  else gagal "REQ-LOG-01 rotasi tidak terjadi"; fi
  if [[ -f "${log}" ]] && [[ "$(stat -c '%U %a' "${log}")" == "${LAB_SVC_USER} 640" ]]; then
    ok "REQ-PERM-01 log baru dibuat ulang dengan pemilik ${LAB_SVC_USER} mode 640"
  else
    gagal "REQ-PERM-01 log baru tidak dibuat ulang sesuai aturan 'create'"
  fi
  info "Membersihkan file latihan"
  rm -f "${LAB_VARLOG}"/latihan.log* "${state}"
  if systemd_aktif; then
    info "Pembersihan journal yang sudah melewati batas (contoh, tidak dijalankan otomatis):"
    printf '    sudo journalctl --vacuum-size=200M\n'
  fi
}

case "${MODE}" in
  laporan) laporan ;;
  pasang) pasang ;;
  uji) uji_tumbuh ;;
esac
selesai
