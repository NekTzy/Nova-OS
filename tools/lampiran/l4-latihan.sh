#!/usr/bin/env bash
# L4 — Latihan diagnosis gangguan pada Custom OS kelompok (persiapan demo M6 dan defense).
# Satu anggota (PEMASANG) memasang gangguan; anggota lain (PENDIAGNOSIS) mencari akar masalah
# memakai alur L4: gejala -> hipotesis -> perintah -> bukti -> akar masalah -> perbaikan -> verifikasi.
#
# Pakai: sudo ./l4-latihan.sh daftar                 area gangguan (tanpa membocorkan penyebab)
#        sudo ./l4-latihan.sh pasang D1..D8|acak     pasang satu gangguan (hanya satu aktif)
#        sudo ./l4-latihan.sh status                 ada/tidak gangguan aktif (tanpa nama)
#        sudo ./l4-latihan.sh bongkar                tampilkan gangguan aktif dan petunjuk pemeriksa
#        sudo ./l4-latihan.sh pulihkan               kembalikan keadaan persis seperti sebelum dipasang
#
# HANYA untuk VM latihan yang memiliki snapshot. Ambil snapshot "sebelum-L4" lebih dulu.
# Pendiagnosis boleh memperbaiki sendiri; setelah itu tetap jalankan 'pulihkan' agar
# berkas cadangan latihan dibersihkan (pulihkan aman dijalankan pada sistem yang sudah diperbaiki).
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"
AKSI="${1:-}"; PILIH="${2:-}"
case "${AKSI}" in daftar|pasang|status|bongkar|pulihkan) ;; *) sed -n '2,15p' "$0"; exit 64 ;; esac
perlu_root

STATE="/var/backups/${OS_ID}-latihan"
UNIT="${CUSTOM_SERVICE}"
DROPIN_DIR="/etc/systemd/system/${UNIT}.d"

declare -A AREA=(
  [D1]="Service produk tidak mau berjalan"
  [D2]="Service produk tidak mau berjalan"
  [D3]="Service produk tidak berjalan setelah reboot"
  [D4]="Pemeriksaan keamanan gagal"
  [D5]="Pemeriksaan jaringan/keamanan gagal"
  [D6]="Pemeriksaan identitas gagal"
  [D7]="Sesi desktop pengguna tidak lengkap"
  [D8]="Akun baru tidak mendapat tampilan produk"
)
declare -A KUNCI=(
  [D1]="Drop-in 90-latihan.conf mengganti ExecStart ke path yang tidak ada. Bukti: status=203/EXEC, 'No such file', systemctl cat."
  [D2]="Bit eksekusi MONITOR_COMMAND dicabut (mode 0644). Bukti: status=203/EXEC 'Permission denied', ls -l."
  [D3]="Service di-disable: aktif sekarang, tidak start saat boot. Bukti: systemctl is-enabled = disabled, tests/system-test.sh."
  [D4]="File world-writable di /var/lib/${OS_ID}. Bukti: find -perm -0002, tests/security-test.sh."
  [D5]="Unit transient membuka port TCP 8088 di 0.0.0.0. Bukti: ss -lntp, systemctl status unit pemilik PID."
  [D6]="Hostname diganti sehingga tidak cocok EXPECTED_HOSTNAME_PATTERN. Bukti: hostnamectl, tests/system-test.sh."
  [D7]="Baris Exec= autostart sesi menunjuk program yang tidak ada. Bukti: grep Exec, jalankan manual, ~/.xsession-errors."
  [D8]="xfce4-panel.xml di /etc/skel dipindahkan; akun lama aman, akun baru memakai panel bawaan. Bukti: akun uji baru, ls /etc/skel."
)
URUT=(D1 D2 D3 D4 D5 D6 D7 D8)

butuh_systemd() { systemd_aktif || { tunda "skenario ini memerlukan systemd sebagai PID 1 (VM)"; selesai; }; }
aktif() { if [[ -f "${STATE}/aktif" ]]; then cat "${STATE}/aktif"; fi; }
simpan() { # simpan salinan persis (isi, mode, pemilik) sebelum diubah
  local p="$1"; install -d -m 0700 "${STATE}/salinan"
  if [[ -e "$p" ]]; then cp -a --parents "$p" "${STATE}/salinan/"; else printf '%s\n' "$p" >> "${STATE}/tidak-ada"; fi
}
kembalikan_salinan() {
  if [[ -f "${STATE}/tidak-ada" ]]; then while read -r p; do rm -f "$p"; done < "${STATE}/tidak-ada"; fi
  # Kembalikan HANYA berkas yang disalin, satu per satu. Jangan menyalin direktori
  # salinan ke / karena atribut direktori cadangan (0700) akan ikut menimpa atribut /.
  local f
  if [[ -d "${STATE}/salinan" ]]; then
    while IFS= read -r -d '' f; do
      cp -a "${f}" "/${f#"${STATE}/salinan/"}"
    done < <(find "${STATE}/salinan" \( -type f -o -type l \) -print0)
  fi
}
autostart_produk() { compgen -G "/etc/xdg/autostart/${OS_ID}*.desktop" | head -1 || true; }
SKEL_PANEL="/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"

pasang() {
  local id="$1"
  [[ -n "$(aktif)" ]] && { gagal "masih ada gangguan aktif; jalankan 'pulihkan' dulu"; selesai; }
  install -d -m 0700 "${STATE}"; rm -rf "${STATE:?}/salinan" "${STATE}/tidak-ada"
  case "${id}" in
    D1) butuh_systemd; simpan "${DROPIN_DIR}/90-latihan.conf"
        install -d "${DROPIN_DIR}"
        printf '[Service]\nExecStart=\nExecStart=%s.lama\n' "${MONITOR_COMMAND}" > "${DROPIN_DIR}/90-latihan.conf"
        systemctl daemon-reload; systemctl restart "${UNIT}" 2>/dev/null || true ;;
    D2) butuh_systemd; simpan "${MONITOR_COMMAND}"
        chmod a-x "${MONITOR_COMMAND}"; systemctl restart "${UNIT}" 2>/dev/null || true ;;
    D3) butuh_systemd; systemctl is-enabled "${UNIT}" > "${STATE}/d3-enabled" 2>/dev/null || true
        systemctl disable "${UNIT}" 2>/dev/null ;;
    D4) local f="${LAB_VARLIB}/cache-sesi.tmp"; simpan "$f"; install -d "${LAB_VARLIB}"
        printf 'sesi=latihan\n' > "$f"; chmod 0666 "$f" ;;
    D5) butuh_systemd
        systemctl reset-failed "${OS_ID}-sinkron.service" 2>/dev/null || true
        systemd-run --unit="${OS_ID}-sinkron" --description="Sinkronisasi cache ${OS_NAME}" \
          -p DynamicUser=yes /usr/bin/python3 -m http.server 8088 --bind 0.0.0.0 --directory /usr/share >/dev/null ;;
    D6) hostname > "${STATE}/d6-hostname"; simpan /etc/hostname
        if ! { systemd_aktif && hostnamectl set-hostname ubuntu-lab 2>/dev/null; }; then
          hostname ubuntu-lab; printf 'ubuntu-lab\n' > /etc/hostname
        fi ;;
    D7) local a; a="$(autostart_produk)"
        [[ -n "$a" ]] || { tunda "tidak ada /etc/xdg/autostart/${OS_ID}*.desktop (terapkan overlay produk)"; selesai; }
        simpan "$a"; sed -i -E 's|^(Exec=[^ ]+)|\1-v2|' "$a" ;;
    D8) [[ -f "${SKEL_PANEL}" ]] || { tunda "${SKEL_PANEL} tidak ada (terapkan overlay produk)"; selesai; }
        simpan "${SKEL_PANEL}"; rm -f "${SKEL_PANEL}" ;;
    *) gagal "skenario tidak dikenal: ${id}"; selesai ;;
  esac
  printf '%s\n' "${id}" > "${STATE}/aktif"; chmod 0600 "${STATE}/aktif"
  date -Iseconds > "${STATE}/waktu"
  ok "gangguan terpasang. Area: ${AREA[$id]}"
  info "Pendiagnosis: mulai dari gejala, bukan dari skrip ini. Catat waktu mulai: $(date +%H:%M)."
}

pulihkan() {
  local id; id="$(aktif)"
  [[ -n "${id}" ]] || { info "tidak ada gangguan aktif"; return; }
  case "${id}" in
    D1|D2) kembalikan_salinan; systemctl daemon-reload; systemctl reset-failed "${UNIT}" 2>/dev/null || true
           systemctl restart "${UNIT}" || true ;;
    D3) [[ "$(cat "${STATE}/d3-enabled" 2>/dev/null)" == "enabled" ]] && systemctl enable "${UNIT}" 2>/dev/null ;;
    D4|D7|D8) kembalikan_salinan ;;
    D5) systemctl stop "${OS_ID}-sinkron.service" 2>/dev/null || true
        systemctl reset-failed "${OS_ID}-sinkron.service" 2>/dev/null || true ;;
    D6) local h; h="$(cat "${STATE}/d6-hostname")"
        if ! { systemd_aktif && hostnamectl set-hostname "$h" 2>/dev/null; }; then hostname "$h"; fi
        kembalikan_salinan ;;
  esac
  ok "keadaan sebelum ${id} dipulihkan"
  rm -rf "${STATE:?}/salinan" "${STATE}/tidak-ada" "${STATE}"/d?-* "${STATE}/aktif" "${STATE}/waktu"
  info "Verifikasi dengan test starter: sudo tests/run-all.sh (atau test yang relevan)"
}

case "${AKSI}" in
  daftar)
    printf '%-4s %s\n' ID AREA; for id in "${URUT[@]}"; do printf '%-4s %s\n' "$id" "${AREA[$id]}"; done
    printf '\nD1, D2, D3, dan D5 memerlukan systemd (VM). D7 diperiksa lewat login desktop; D8 lewat akun baru.\n' ;;
  pasang)
    [[ -n "${PILIH}" ]] || { gagal "sebutkan D1..D8 atau acak"; selesai; }
    if [[ "${PILIH}" == "acak" ]]; then
      if systemd_aktif; then pool=("${URUT[@]}"); else pool=(D4 D6 D7 D8); fi
      PILIH="${pool[RANDOM % ${#pool[@]}]}"
      mulai_bukti L4 "pasang-acak"
      pasang "${PILIH}"
      info "Skenario dirahasiakan. Jangan membuka ${STATE}."
    else
      mulai_bukti L4 "pasang-${PILIH}"
      pasang "${PILIH}"
    fi ;;
  status)
    if [[ -n "$(aktif)" ]]; then info "ADA gangguan aktif sejak $(cat "${STATE}/waktu")"; else info "tidak ada gangguan aktif"; fi ;;
  bongkar)
    id="$(aktif)"; [[ -n "${id}" ]] || { info "tidak ada gangguan aktif"; selesai; }
    mulai_bukti L4 "bongkar-${id}"
    printf 'Gangguan aktif : %s (%s)\nDipasang       : %s\nKunci pemeriksa: %s\n' \
      "${id}" "${AREA[$id]}" "$(cat "${STATE}/waktu")" "${KUNCI[$id]}" ;;
  pulihkan)
    mulai_bukti L4 "pulihkan"
    pulihkan ;;
esac
selesai
