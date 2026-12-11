#!/usr/bin/env bash
# L1 — Menerapkan kebijakan akun, group, dan direktori produk (REQ-USER-01, REQ-PERM-01).
# Pakai:  sudo ./l1-akun.sh [--dry-run]     terapkan kebijakan (idempoten, aman diulang)
#         sudo ./l1-akun.sh --hapus         hapus group/akun latihan yang dibuat skrip ini
# Kebijakan bawaan (ubah di bagian KEBIJAKAN bila desain tim berbeda, lalu catat alasannya):
#   /etc/<OS_ID>      root:root           0755  konfigurasi, hanya root yang menulis
#   /var/lib/<OS_ID>  root:<OS_ID>-tim    2770  data bersama anggota group (setgid)
#   /var/log/<OS_ID>  <OS_ID>-svc:adm     0750  log file milik akun service
#   akun <OS_ID>-svc  akun sistem, tanpa home, shell nologin, tidak punya password
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"

HAPUS="no"
for a in "$@"; do
  case "$a" in
    --dry-run) LAB_DRY_RUN="yes" ;;
    --hapus) HAPUS="yes" ;;
    *) printf 'Opsi tidak dikenal: %s\n' "$a" >&2; exit 64 ;;
  esac
done
perlu_root
mulai_bukti L1 akun

# ---- KEBIJAKAN ---------------------------------------------------------------
# format: path|pemilik|group|mode
KEBIJAKAN=(
  "${LAB_ETC}|root|root|0755"
  "${LAB_VARLIB}|root|${LAB_GROUP}|2770"
  "${LAB_VARLOG}|${LAB_SVC_USER}|adm|0750"
)
# ------------------------------------------------------------------------------

if [[ "${HAPUS}" == "yes" ]]; then
  info "Menghapus objek latihan L1. Direktori dan isinya TIDAK dihapus."
  if id "${LAB_SVC_USER}" >/dev/null 2>&1; then ubah userdel "${LAB_SVC_USER}"; fi
  if getent group "${LAB_GROUP}" >/dev/null; then ubah groupdel "${LAB_GROUP}"; fi
  selesai
fi

info "Group bersama: ${LAB_GROUP}; akun service: ${LAB_SVC_USER}; pengguna utama: ${EXPECTED_USER}"

if getent group "${LAB_GROUP}" >/dev/null; then
  info "group ${LAB_GROUP} sudah ada"
else
  ubah groupadd --system "${LAB_GROUP}"
fi

if id "${LAB_SVC_USER}" >/dev/null 2>&1; then
  info "akun ${LAB_SVC_USER} sudah ada"
else
  ubah useradd --system --no-create-home --home-dir /nonexistent \
    --shell /usr/sbin/nologin --gid "${LAB_GROUP}" \
    --comment "${OS_NAME} service account" "${LAB_SVC_USER}"
fi

if id "${EXPECTED_USER}" >/dev/null 2>&1; then
  if id -nG "${EXPECTED_USER}" | tr ' ' '\n' | grep -qx "${LAB_GROUP}"; then
    info "${EXPECTED_USER} sudah anggota ${LAB_GROUP}"
  else
    ubah usermod -aG "${LAB_GROUP}" "${EXPECTED_USER}"
    info "Keanggotaan group baru berlaku setelah ${EXPECTED_USER} logout/login (atau 'newgrp ${LAB_GROUP}')."
  fi
else
  tunda "pengguna ${EXPECTED_USER} belum ada; buat lewat installer/first-boot, bukan password di script"
fi

for baris in "${KEBIJAKAN[@]}"; do
  IFS='|' read -r path pemilik grup mode <<<"${baris}"
  if [[ ! -d "${path}" ]]; then ubah install -d "${path}"; fi
  ubah chown "${pemilik}:${grup}" "${path}"
  ubah chmod "${mode}" "${path}"
done

if [[ "${LAB_DRY_RUN}" != "yes" ]]; then
  for baris in "${KEBIJAKAN[@]}"; do
    IFS='|' read -r path pemilik grup mode <<<"${baris}"
    aktual="$(stat -c '%U|%G|%04a' "${path}")"
    if [[ "${aktual}" == "${pemilik}|${grup}|${mode}" ]]; then
      ok "REQ-PERM-01 ${path} = ${pemilik}:${grup} ${mode}"
    else
      gagal "REQ-PERM-01 ${path} = ${aktual//|/ }, seharusnya ${pemilik}:${grup} ${mode}"
    fi
  done
  lihat namei -l "${LAB_VARLIB}"
  lihat getent passwd "${LAB_SVC_USER}"
  lihat id "${EXPECTED_USER}"
fi
selesai
