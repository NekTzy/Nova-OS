#!/usr/bin/env bash
# L1 — Membuktikan kebijakan izin dengan uji POSITIF dan NEGATIF (REQ-USER-01, REQ-PERM-01).
# Pakai: sudo ./l1-uji-izin.sh
# Uji dijalankan sebagai akun lain memakai runuser, sehingga hasilnya bukan hak root.
# Setiap berkas uji dihapus kembali. Jalankan sesudah l1-akun.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"
perlu_root
mulai_bukti L1 uji-izin

sebagai() { local u="$1"; shift; runuser -u "$u" -- "$@" >/dev/null 2>&1; }
harus_bisa() { local u="$1" ket="$2"; shift 2
  if sebagai "$u" "$@"; then ok "$ket"; else gagal "$ket (ditolak padahal seharusnya boleh)"; fi; }
harus_ditolak() { local u="$1" ket="$2"; shift 2
  if sebagai "$u" "$@"; then gagal "$ket (BERHASIL padahal seharusnya ditolak)"; else ok "$ket"; fi; }

uji="uji-izin-$$"
anggota="${EXPECTED_USER}"
bukan_anggota="nobody"

for d in "${LAB_ETC}" "${LAB_VARLIB}" "${LAB_VARLOG}"; do
  [[ -d "$d" ]] || { tunda "direktori ${d} belum ada; jalankan l1-akun.sh"; }
done
id "${LAB_SVC_USER}" >/dev/null 2>&1 || tunda "akun ${LAB_SVC_USER} belum ada; jalankan l1-akun.sh"
id "${anggota}" >/dev/null 2>&1 || tunda "pengguna ${anggota} belum ada"
if (( LAB_BLOCKED > 0 )); then selesai; fi

info "Pengujian keanggotaan memakai database group saat ini (runuser membaca ulang group)."

# Konfigurasi: hanya root menulis, semua boleh membaca.
harus_ditolak "${anggota}" "REQ-PERM-01 ${anggota} tidak dapat menulis ${LAB_ETC}" touch "${LAB_ETC}/${uji}"
harus_ditolak "${LAB_SVC_USER}" "REQ-PERM-01 ${LAB_SVC_USER} tidak dapat menulis ${LAB_ETC}" touch "${LAB_ETC}/${uji}"
harus_bisa "${anggota}" "REQ-PERM-01 ${anggota} dapat membaca daftar ${LAB_ETC}" ls "${LAB_ETC}"

# Data bersama: anggota group boleh menulis, file baru mewarisi group (setgid).
if harus_bisa "${anggota}" "REQ-USER-01 anggota ${LAB_GROUP} dapat menulis ${LAB_VARLIB}" touch "${LAB_VARLIB}/${uji}"; then :; fi
if [[ -e "${LAB_VARLIB}/${uji}" ]]; then
  g="$(stat -c %G "${LAB_VARLIB}/${uji}")"
  [[ "$g" == "${LAB_GROUP}" ]] && ok "REQ-PERM-01 file baru mewarisi group ${LAB_GROUP} (setgid)" \
                              || gagal "REQ-PERM-01 file baru ber-group ${g}, bukan ${LAB_GROUP}"
  rm -f "${LAB_VARLIB}/${uji}"
fi
harus_ditolak "${bukan_anggota}" "REQ-PERM-01 ${bukan_anggota} (bukan anggota) tidak dapat membaca ${LAB_VARLIB}" ls "${LAB_VARLIB}"

# Log: akun service menulis, pengguna biasa tidak.
harus_bisa "${LAB_SVC_USER}" "REQ-LOG-01 ${LAB_SVC_USER} dapat menulis ${LAB_VARLOG}" touch "${LAB_VARLOG}/${uji}"
rm -f "${LAB_VARLOG}/${uji}"
harus_ditolak "${bukan_anggota}" "REQ-PERM-01 ${bukan_anggota} tidak dapat menulis ${LAB_VARLOG}" touch "${LAB_VARLOG}/${uji}"

# Akun service tidak untuk login interaktif.
shell="$(getent passwd "${LAB_SVC_USER}" | cut -d: -f7)"
case "${shell}" in
  */nologin|*/false) ok "REQ-USER-01 ${LAB_SVC_USER} tidak dapat login interaktif (${shell})" ;;
  *) gagal "REQ-USER-01 ${LAB_SVC_USER} memakai shell ${shell}" ;;
esac
pw="$(getent shadow "${LAB_SVC_USER}" | cut -d: -f2)"
[[ "${pw}" == "!"* || "${pw}" == "*" ]] && ok "REQ-USER-01 ${LAB_SVC_USER} tidak memiliki password" \
                                         || gagal "REQ-USER-01 ${LAB_SVC_USER} memiliki password"

# Tidak ada konten world-writable pada SECURITY_PATHS (sama dengan tests/security-test.sh).
for p in ${SECURITY_PATHS}; do
  if [[ ! -e "$p" ]]; then gagal "REQ-PERM-01 ${p} tidak ada"; continue; fi
  ww="$(find "$p" -xdev -perm -0002 ! -type l -print 2>/dev/null | head -5)"
  [[ -z "${ww}" ]] && ok "REQ-PERM-01 tidak ada world-writable di ${p}" || gagal "REQ-PERM-01 world-writable di ${p}: ${ww//$'\n'/ }"
done

lihat stat -c '%A %U:%G %n' "${LAB_ETC}" "${LAB_VARLIB}" "${LAB_VARLOG}"
printf '\nSUID/SGID di /usr/local (seharusnya kosong untuk produk ini):\n'
find /usr/local -xdev \( -perm -4000 -o -perm -2000 \) -type f -print 2>/dev/null || true
selesai
