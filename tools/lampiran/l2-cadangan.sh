#!/usr/bin/env bash
# L2 — Cadangan dan pemulihan konfigurasi/data produk (REQ-MON-01, dukungan PA4 known issues).
# Pakai: sudo ./l2-cadangan.sh buat                 buat arsip + checksum
#        sudo ./l2-cadangan.sh daftar               tampilkan arsip yang ada
#        sudo ./l2-cadangan.sh latihan              drill: cadangkan -> rusak -> pulihkan -> bandingkan
#        sudo ./l2-cadangan.sh pulihkan ARSIP [--dry-run]
#             verifikasi checksum, lalu pulihkan ke / (file lama dicadangkan dulu)
# Yang dicadangkan: /etc/<OS_ID>, /var/lib/<OS_ID>, unit CUSTOM_SERVICE beserta drop-in-nya.
# Data pribadi pengguna (/home) TIDAK termasuk dan tidak boleh masuk image rilis.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"
AKSI="${1:-}"; shift || true
ARSIP_PILIH=""
for a in "$@"; do
  case "$a" in
    --dry-run) LAB_DRY_RUN="yes" ;;
    -*) printf 'Opsi tidak dikenal: %s\n' "$a" >&2; exit 64 ;;
    *) ARSIP_PILIH="$a" ;;
  esac
done
case "${AKSI}" in buat|daftar|latihan|pulihkan) ;; *) sed -n '2,9p' "$0"; exit 64 ;; esac
perlu_root
mulai_bukti L2 "cadangan-${AKSI}"

sumber() {
  local p
  for p in "${LAB_ETC}" "${LAB_VARLIB}" "/etc/systemd/system/${CUSTOM_SERVICE}" "/etc/systemd/system/${CUSTOM_SERVICE}.d"; do
    if [[ -e "$p" ]]; then printf "%s\n" "${p#/}"; fi
  done
}

buat() {
  local stamp arsip daftar
  stamp="$(date +%Y%m%d-%H%M%S)"
  arsip="${LAB_BACKUP}/cadangan-${OS_ID}-${stamp}.tar.gz"
  mapfile -t daftar < <(sumber)
  (( ${#daftar[@]} )) || { gagal "tidak ada yang dapat dicadangkan"; return 0; }
  install -d -m 0700 "${LAB_BACKUP}"
  tar --create --gzip --preserve-permissions --numeric-owner --acls --xattrs \
      --file "${arsip}" --directory / "${daftar[@]}"
  ( cd "${LAB_BACKUP}" && sha256sum "${arsip##*/}" > "${arsip##*/}.sha256" )
  chmod 0600 "${arsip}" "${arsip}.sha256"
  lihat tar --list --verbose --file "${arsip}"
  lihat cat "${arsip}.sha256"
  ok "cadangan dibuat: ${arsip}"
  ARSIP_TERAKHIR="${arsip}"
}

verifikasi() {
  local arsip="$1"
  [[ -f "${arsip}" && -f "${arsip}.sha256" ]] || { gagal "arsip atau checksum tidak ada: ${arsip}"; return 1; }
  if ( cd "$(dirname "${arsip}")" && sha256sum --check --strict --quiet "${arsip##*/}.sha256" ); then
    ok "checksum cocok: ${arsip##*/}"
  else
    gagal "checksum TIDAK cocok; arsip rusak atau diubah — jangan dipulihkan"; return 1
  fi
}

pulihkan() {
  local arsip="$1" target="${2:-/}" pengaman
  verifikasi "${arsip}" || return 0   # FAIL sudah dicatat; jangan lanjut memulihkan
  if [[ "${target}" == "/" ]]; then
    pengaman="${LAB_BACKUP}/sebelum-pulih-$(date +%Y%m%d-%H%M%S).tar.gz"
    if [[ "${LAB_DRY_RUN}" == "yes" ]]; then
      printf '[DRY-RUN] isi yang akan ditimpa:\n'; tar --list --file "${arsip}" | sed 's|^|    /|'
      return 0
    fi
    mapfile -t daftar < <(sumber)
    if (( ${#daftar[@]} )); then
      tar --create --gzip --file "${pengaman}" --directory / "${daftar[@]}"
      info "keadaan sebelum pemulihan disimpan di ${pengaman}"
    fi
  fi
  ubah tar --extract --gzip --preserve-permissions --numeric-owner --acls --xattrs \
       --file "${arsip}" --directory "${target}"
  if [[ "${target}" == "/" ]] && systemd_aktif; then
    ubah systemctl daemon-reload
    info "Periksa service: systemctl status ${CUSTOM_SERVICE}"
  fi
}

case "${AKSI}" in
  buat) buat ;;
  daftar) lihat ls -la "${LAB_BACKUP}" ;;
  pulihkan)
    [[ -n "${ARSIP_PILIH}" ]] || { gagal "sebutkan arsip: sudo $0 pulihkan ${LAB_BACKUP}/cadangan-...tar.gz"; selesai; }
    pulihkan "${ARSIP_PILIH}" / ;;
  latihan)
    [[ -d "${LAB_ETC}" ]] || { tunda "${LAB_ETC} belum ada; jalankan l1-akun.sh atau terapkan overlay produk"; selesai; }
    penanda="${LAB_ETC}/latihan-cadangan.conf"
    printf 'MODE="normal"\n' > "${penanda}"; chmod 0644 "${penanda}"
    buat
    info "Merusak konfigurasi: isi diubah dan mode dilonggarkan"
    printf 'MODE="RUSAK"\n' > "${penanda}"; chmod 0666 "${penanda}"
    lihat stat -c '%A %U:%G %n' "${penanda}"
    tmp="$(mktemp -d)"
    pulihkan "${ARSIP_TERAKHIR}" "${tmp}"
    lihat diff -r "${tmp}${LAB_ETC}" "${LAB_ETC}"
    info "Memulihkan ke sistem"
    pulihkan "${ARSIP_TERAKHIR}" /
    if grep -qx 'MODE="normal"' "${penanda}" && [[ "$(stat -c %a "${penanda}")" == "644" ]]; then
      ok "isi dan mode konfigurasi kembali seperti saat dicadangkan"
    else
      gagal "pemulihan tidak mengembalikan isi/mode"
    fi
    lihat stat -c '%A %U:%G %n' "${penanda}"
    rm -rf "${tmp}" "${penanda}"
    info "File latihan dihapus. Arsip tetap di ${LAB_BACKUP} sebagai bukti." ;;
esac
selesai
