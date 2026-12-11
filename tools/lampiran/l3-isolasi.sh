#!/usr/bin/env bash
# L3 — Isolasi dan pembatasan service produk dengan systemd/cgroup (REQ-SVC-01, REQ-SEC-01).
# Pakai: sudo ./l3-isolasi.sh periksa              skor paparan + properti + batas cgroup
#        sudo ./l3-isolasi.sh pasang [--dry-run]   pasang drop-in templates/isolasi-service.conf
#        sudo ./l3-isolasi.sh uji                  restart service + uji perilaku sandbox dan batas
#        sudo ./l3-isolasi.sh lepas                hapus drop-in (kembali ke unit asli)
# Langkah yang benar: periksa (sebelum) -> pasang -> uji -> periksa (sesudah). Simpan keempat bukti.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"
AKSI="${1:-}"; shift || true
for a in "$@"; do
  case "$a" in --dry-run) LAB_DRY_RUN="yes" ;; *) printf 'Opsi tidak dikenal: %s\n' "$a" >&2; exit 64 ;; esac
done
case "${AKSI}" in periksa|pasang|uji|lepas) ;; *) sed -n '2,7p' "$0"; exit 64 ;; esac
perlu_root
mulai_bukti L3 "isolasi-${AKSI}"

UNIT="${CUSTOM_SERVICE}"
DROPIN="/etc/systemd/system/${UNIT}.d/50-isolasi.conf"
UNIT_FILE="/etc/systemd/system/${UNIT}"
[[ -f "${UNIT_FILE}" || -f "/usr/lib/systemd/system/${UNIT}" ]] || { tunda "unit ${UNIT} belum terpasang (terapkan overlay produk dulu)"; selesai; }

skor() {
  local out
  if systemd_aktif; then out="$(systemd-analyze security "${UNIT}" --no-pager 2>&1 || true)"
  else out="$(systemd-analyze security --offline=yes "${UNIT}" 2>&1 || true)"; fi
  printf '%s\n' "${out}" | grep -E '^(✗|✓)' | grep '✗' | head -15 || true
  printf '%s\n' "${out}" | tail -1
  SKOR="$(printf '%s\n' "${out}" | tail -1 | grep -oE '[0-9]+\.[0-9]+' | head -1)"
}

periksa() {
  printf '== Skor paparan systemd (0 = sangat terisolasi, 10 = terbuka) ==\n'
  printf '(baris ✗ = perlindungan yang BELUM aktif, 15 teratas)\n'
  skor
  [[ -f "${DROPIN}" ]] && info "drop-in isolasi terpasang: ${DROPIN}" || info "drop-in isolasi belum terpasang"
  if awk -v s="${SKOR:-10}" 'BEGIN{exit !(s <= 4.0)}'; then ok "REQ-SEC-01 skor paparan ${SKOR} <= 4.0"
  else gagal "REQ-SEC-01 skor paparan ${SKOR:-?} > 4.0 (target kelas; pasang drop-in lalu ukur ulang)"; fi
  if systemd_aktif; then
    lihat systemctl show "${UNIT}" -p User -p DynamicUser -p ProtectSystem -p ProtectHome -p PrivateTmp \
      -p NoNewPrivileges -p MemoryMax -p CPUQuotaPerSecUSec -p TasksMax -p ControlGroup
    local cg; cg="$(systemctl show "${UNIT}" -p ControlGroup --value)"
    if [[ -n "${cg}" && -d "/sys/fs/cgroup${cg}" ]]; then
      printf '\nBatas yang diterapkan kernel pada cgroup %s:\n' "${cg}"
      for f in memory.max memory.current pids.max pids.current cpu.max; do
        [[ -r "/sys/fs/cgroup${cg}/${f}" ]] && printf '  %-15s %s\n' "${f}" "$(cat "/sys/fs/cgroup${cg}/${f}")"
      done
    else
      info "service tidak sedang memiliki proses (oneshot yang sudah selesai), sehingga cgroup-nya kosong; batas tetap tercatat pada properti di atas"
    fi
  else
    tunda "systemd bukan PID 1: properti runtime dan cgroup diperiksa di VM"
  fi
}

pasang() {
  pasang_template "${LAB_DIR}/templates/isolasi-service.conf" "${DROPIN}" 0644
  if command -v systemd-analyze >/dev/null; then
    if systemd-analyze verify "${UNIT_FILE}" 2>&1 | grep -v 'Unit .* not found' | grep -q .; then
      lihat systemd-analyze verify "${UNIT_FILE}"
    fi
  fi
  if [[ "${LAB_DRY_RUN}" != "yes" ]] && systemd_aktif; then ubah systemctl daemon-reload; fi
  info "Lanjutkan dengan: sudo $0 uji"
}

lepas() {
  if [[ -f "${DROPIN}" ]]; then
    ubah mv "${DROPIN}" "${DROPIN}.dilepas-$(date +%Y%m%d%H%M%S)"
    systemd_aktif && ubah systemctl daemon-reload
    ok "drop-in dilepas; unit kembali ke konfigurasi asli"
  else info "drop-in tidak terpasang"; fi
}

# Jalankan perintah uji di sandbox transient dengan properti yang sama dengan drop-in.
sandbox() {
  local props=()
  while IFS= read -r baris; do
    [[ "${baris}" =~ ^[A-Za-z]+= ]] || continue
    case "${baris}" in ReadWritePaths=*) ;; *) props+=(-p "${baris}") ;; esac
  done < <(render_template "${LAB_DIR}/templates/isolasi-service.conf")
  # Pakai identitas yang sama dengan unit: DynamicUser=yes atau User=<akun>.
  local user dyn
  user="$(systemctl show "${UNIT}" -p User --value)"; dyn="$(systemctl show "${UNIT}" -p DynamicUser --value)"
  if [[ "${dyn}" == "yes" ]]; then props+=(-p DynamicUser=yes)
  elif [[ -n "${user}" ]]; then props+=(-p "User=${user}"); fi
  systemd-run --quiet --wait --pipe --collect "${props[@]}" "$@" 2>&1
}

uji() {
  systemd_aktif || { tunda "uji perilaku memerlukan systemd sebagai PID 1 (VM)"; return; }
  [[ -f "${DROPIN}" ]] || gagal "drop-in belum terpasang; hasil uji mencerminkan unit tanpa isolasi"
  local mulai; mulai="$(date '+%Y-%m-%d %H:%M:%S')"
  ubah systemctl restart "${UNIT}"
  sleep 1
  if systemctl is-active --quiet "${UNIT}"; then ok "REQ-SVC-01 ${UNIT} aktif setelah isolasi"
  else gagal "REQ-SVC-01 ${UNIT} gagal setelah isolasi"; lihat systemctl status "${UNIT}" --no-pager; fi
  if journalctl -u "${UNIT}" --since "${mulai}" --no-pager | grep -q "${CUSTOM_SERVICE_HEALTH_PATTERN}"; then
    ok "REQ-LOG-01 penanda ${CUSTOM_SERVICE_HEALTH_PATTERN} muncul setelah restart"
  else gagal "REQ-LOG-01 penanda ${CUSTOM_SERVICE_HEALTH_PATTERN} tidak muncul; baca journalctl -u ${UNIT} -b"; fi

  printf '\n== Uji perilaku sandbox (perintah dijalankan dengan properti drop-in yang sama) ==\n'
  local out
  out="$(sandbox /bin/sh -c 'echo x > /etc/coba-tulis' || true)"
  grep -qi 'read-only' <<<"${out}" && ok "ProtectSystem: menulis /etc ditolak (${out##*: })" || gagal "ProtectSystem: /etc masih dapat ditulis: ${out}"
  out="$(sandbox /bin/sh -c 'ls /home 2>&1; ls /root 2>&1' || true)"
  [[ -z "$(grep -v -iE 'permission denied|no such file|cannot' <<<"${out}")" ]] && ok "ProtectHome: isi /home dan /root tidak terlihat" || gagal "ProtectHome: isi home terlihat: ${out}"
  out="$(sandbox /bin/sh -c 'ls /dev | wc -l' || true)"
  (( ${out//[^0-9]/} < 30 )) && ok "PrivateDevices: hanya ${out//[^0-9]/} entri di /dev" || gagal "PrivateDevices: /dev berisi ${out} entri"
  out="$(sandbox /bin/sh -c 'id -u' || true)"
  [[ "${out//[^0-9]/}" != "0" ]] && ok "Identitas service: proses berjalan sebagai UID ${out//[^0-9]/}, bukan root" || gagal "proses berjalan sebagai root"
  out="$(sandbox /usr/bin/python3 -c 'import socket; socket.socket(socket.AF_INET, socket.SOCK_STREAM)' || true)"
  grep -qiE 'not supported|denied|Errno 97' <<<"${out}" && ok "RestrictAddressFamilies: socket TCP ditolak" || gagal "socket TCP masih dapat dibuat: ${out}"

  printf '\n== Uji batas cgroup ==\n'
  local ctrl; ctrl="$(cat /sys/fs/cgroup/cgroup.controllers 2>/dev/null || true)"
  if grep -qw memory <<<"${ctrl}"; then
    out="$(sandbox /usr/bin/python3 -c 'b = bytearray(200 * 1024 * 1024); print("alokasi 200MB berhasil")' || true)"
    if grep -q 'berhasil' <<<"${out}"; then gagal "MemoryMax: alokasi 200MB lolos"; else ok "MemoryMax: alokasi 200MB dihentikan kernel (OOM di cgroup service)"; fi
  else
    tunda "controller memory cgroup v2 tidak tersedia di lingkungan ini; uji MemoryMax di VM Ubuntu"
  fi
  if grep -qw pids <<<"${ctrl}"; then
    out="$(sandbox /bin/sh -c 'n=0; while [ $n -lt 40 ]; do sleep 5 & n=$((n+1)); done 2>&1; wait' || true)"
    grep -qiE 'resource temporarily unavailable|cannot fork' <<<"${out}" && ok "TasksMax: proses ke-17 dst. ditolak" || gagal "TasksMax: 40 proses dapat dibuat"
  else
    tunda "controller pids cgroup v2 tidak tersedia; uji TasksMax di VM Ubuntu"
  fi
}

case "${AKSI}" in
  periksa) periksa ;;
  pasang) pasang ;;
  uji) uji ;;
  lepas) lepas ;;
esac
selesai
