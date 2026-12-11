#!/usr/bin/env bash
# shellcheck disable=SC2034  # variabel LAB_* dipakai oleh skrip l1–l4 yang men-source pustaka ini
# Pustaka bersama Lampiran L1–L4 Custom OS. File ini di-source, tidak dijalankan langsung.
# Letakkan folder lampiran/ di dalam repository starter, misalnya tools/lampiran/.
# Pustaka mencari root repository (folder yang memuat scripts/lib/common.sh dan
# configs/project.env), lalu memakai parser resmi starter. project.env tidak pernah dieksekusi.

set -Eeuo pipefail

LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_DRY_RUN="no"
LAB_EVIDENCE_FILE=""

cari_root_repo() {
  local d="${PROJECT_ROOT_OVERRIDE:-${LAB_DIR}}"
  while [[ "${d}" != "/" && -n "${d}" ]]; do
    if [[ -f "${d}/scripts/lib/common.sh" && -f "${d}/configs/project.env" ]]; then
      printf '%s\n' "${d}"; return 0
    fi
    d="$(dirname "${d}")"
  done
  return 1
}

if ! LAB_ROOT="$(cari_root_repo)"; then
  printf '[BLOCKED] Root repository starter tidak ditemukan atau configs/project.env belum ada.\n' >&2
  printf '          Salin folder lampiran/ ke dalam repository (mis. tools/lampiran/) lalu ulangi.\n' >&2
  exit 3
fi
# shellcheck disable=SC1091
source "${LAB_ROOT}/scripts/lib/common.sh"
load_project_config

# Nama turunan yang dipakai semua lampiran. Boleh diubah lewat environment bila tim
# memiliki konvensi lain; tuliskan keputusannya di docs/architecture.md.
LAB_GROUP="${LAB_GROUP:-${OS_ID}-tim}"
LAB_SVC_USER="${LAB_SVC_USER:-${OS_ID}-svc}"
LAB_ETC="/etc/${OS_ID}"
LAB_VARLIB="/var/lib/${OS_ID}"
LAB_VARLOG="/var/log/${OS_ID}"
LAB_BACKUP="/var/backups/${OS_ID}"

info()  { printf '[INFO] %s\n' "$*"; }
ok()    { printf '[PASS] %s\n' "$*"; LAB_PASS=$((LAB_PASS + 1)); }
gagal() { printf '[FAIL] %s\n' "$*" >&2; LAB_FAIL=$((LAB_FAIL + 1)); }
tunda() { printf '[BLOCKED] %s\n' "$*" >&2; LAB_BLOCKED=$((LAB_BLOCKED + 1)); }
LAB_PASS=0; LAB_FAIL=0; LAB_BLOCKED=0

# Akhiri skrip: exit 1 bila ada FAIL, 2 bila hanya BLOCKED, 0 bila semua PASS.
selesai() {
  printf '\nRINGKASAN: PASS=%d FAIL=%d BLOCKED=%d\n' "${LAB_PASS}" "${LAB_FAIL}" "${LAB_BLOCKED}"
  if [[ -n "${LAB_EVIDENCE_FILE}" ]]; then printf 'Bukti tersimpan: %s\n' "${LAB_EVIDENCE_FILE}"; fi
  if (( LAB_FAIL > 0 )); then exit 1; fi
  if (( LAB_BLOCKED > 0 )); then exit 2; fi
  exit 0
}

perlu_root() {
  if [[ ${EUID} -ne 0 && "${LAB_DRY_RUN}" != "yes" ]]; then
    printf '[BLOCKED] Jalankan dengan sudo (atau tambahkan --dry-run untuk melihat rencana).\n' >&2
    exit 3
  fi
}

value_in_list_lab() {
  local needle="$1" item
  for item in $2; do [[ "${item}" == "${needle}" ]] && return 0; done
  return 1
}

systemd_aktif() { [[ -d /run/systemd/system ]]; }

# Mulai merekam bukti. Semua keluaran berikutnya disalin ke evidence/lampiran/<Lx>/.
mulai_bukti() {
  local lampiran="$1" nama="$2" dir stamp
  stamp="$(date +%Y%m%d-%H%M%S)"
  dir="${LAB_ROOT}/evidence/lampiran/${lampiran}"
  if [[ "${LAB_DRY_RUN}" == "yes" ]]; then
    info "dry-run: bukti tidak disimpan"
    return 0
  fi
  mkdir -p "${dir}"
  LAB_EVIDENCE_FILE="${dir}/${stamp}-${nama}.txt"
  exec > >(tee -a "${LAB_EVIDENCE_FILE}") 2>&1
  printf '# Bukti %s — %s\n' "${lampiran}" "${nama}"
  printf 'waktu=%s\nhost=%s\nbuild_id=%s\nkernel=%s\nuser=%s\n' \
    "$(date -Iseconds)" "$(hostname)" "${BUILD_ID}" "$(uname -r)" "${SUDO_USER:-$(id -un)}"
  if [[ -r /etc/trpl-custom-os-release ]]; then
    printf 'identitas_runtime=%s\n' "$(tr '\n' ' ' < /etc/trpl-custom-os-release)"
  fi
  printf '\n'
}

# Tampilkan perintah lalu jalankan; dipakai untuk perintah baca (read-only).
tampil_perintah() {
  local a out=""
  for a in "$@"; do
    if [[ "$a" =~ [[:space:]] ]]; then out+="'$a' "; else out+="$a "; fi
  done
  printf '%s' "${out% }"
}

lihat() {
  printf '\n$ %s\n' "$(tampil_perintah "$@")"
  "$@" 2>&1 || printf '(exit=%d)\n' "$?"
}

# Jalankan perintah yang mengubah sistem; hormati --dry-run.
ubah() {
  if [[ "${LAB_DRY_RUN}" == "yes" ]]; then
    printf '[DRY-RUN] %s\n' "$(tampil_perintah "$@")"
  else
    printf '[RUN] %s\n' "$(tampil_perintah "$@")"
    "$@"
  fi
}

# Render template: @OS_ID@, @GROUP@, @SVC_USER@, @SERVICE@ diganti nilai project.env.
render_template() {
  local src="$1"
  sed -e "s|@OS_ID@|${OS_ID}|g" -e "s|@GROUP@|${LAB_GROUP}|g" \
      -e "s|@SVC_USER@|${LAB_SVC_USER}|g" -e "s|@SERVICE@|${CUSTOM_SERVICE}|g" "${src}"
}

# Pasang hasil render ke target dengan mode tertentu; cadangkan bila isi berbeda.
pasang_template() {
  local src="$1" target="$2" mode="$3" tmp
  tmp="$(mktemp)"
  render_template "${src}" > "${tmp}"
  if [[ -f "${target}" ]] && cmp -s "${tmp}" "${target}"; then
    info "sudah sesuai: ${target}"
    rm -f "${tmp}"; return 0
  fi
  if [[ "${LAB_DRY_RUN}" == "yes" ]]; then
    printf '[DRY-RUN] pasang %s -> %s (mode %s)\n' "${src##*/}" "${target}" "${mode}"
    if [[ -f "${target}" ]]; then diff -u "${target}" "${tmp}" | sed 's/^/    /' || true
    else sed 's/^/    + /' "${tmp}"; fi
    rm -f "${tmp}"; return 0
  fi
  if [[ -f "${target}" ]]; then
    cp -a "${target}" "${target}.bak-$(date +%Y%m%d%H%M%S)"
  fi
  install -D -m "${mode}" "${tmp}" "${target}"
  rm -f "${tmp}"
  printf '[RUN] terpasang %s (mode %s)\n' "${target}" "${mode}"
}

trap 'printf "[ERROR] baris %s: %s\n" "${LINENO}" "${BASH_COMMAND}" >&2' ERR
