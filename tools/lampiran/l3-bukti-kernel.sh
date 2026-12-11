#!/usr/bin/env bash
# L3 — Bukti low-level: kernel, modul, boot, dan batas system call fitur produk
# (milestone M4, Pertemuan 13). Hanya membaca; tidak memuat/melepas modul apa pun.
# Pakai: sudo ./l3-bukti-kernel.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"
perlu_root
mulai_bukti L3 bukti-kernel

printf '== 1. Kernel yang berjalan ==\n'
lihat uname -srvm
lihat cat /proc/cmdline
taint="$(cat /proc/sys/kernel/tainted)"
printf '\nkernel.tainted = %s\n' "${taint}"
if [[ "${taint}" == "0" ]]; then ok "kernel tidak tainted (tidak ada modul di luar distribusi yang dimuat)"
else
  info "kernel tainted — uraikan bit-nya:"
  bits=( "P proprietary" "F force-load" "S SMP-unsafe" "R force-unload" "M machine-check" "B bad-page"
         "U user-request" "D oops" "A ACPI-override" "W warning" "C staging" "I firmware-workaround"
         "O out-of-tree" "E unsigned" "L soft-lockup" "K live-patch" "X auxiliary" "T randstruct" )
  for i in "${!bits[@]}"; do (( (taint >> i) & 1 )) && printf '  bit %2d: %s\n' "$i" "${bits[$i]}"; done
  info "Jelaskan penyebabnya di laporan (mis. modul latihan P13 yang pernah dimuat menimbulkan O/E)."
fi
lihat ls /lib/modules
if [[ -d "/lib/modules/$(uname -r)" ]]; then ok "modul untuk kernel $(uname -r) tersedia di image"
else gagal "/lib/modules/$(uname -r) tidak ada — kernel dan modul di image tidak cocok"; fi

printf '\n== 2. Modul yang dimuat ==\n'
if [[ -r /proc/modules ]]; then
  n_modul="$(wc -l < /proc/modules)"
  printf 'jumlah modul termuat: %s\n' "${n_modul}"
  ok "kernel mendukung modul; ${n_modul} modul termuat"
else
  n_modul="tidak-didukung"
  tunda "/proc/modules tidak ada: kernel ini dibangun tanpa dukungan modul (lingkungan sandbox, bukan VM kelas)"
fi
printf '\nModul yang dipakai perangkat jaringan dan disk:\n'
for dev in /sys/class/net/* /sys/block/*; do
  n="${dev##*/}"; [[ "$n" == lo || "$n" == loop* ]] && continue
  m="$(basename "$(readlink -f "${dev}/device/driver/module" 2>/dev/null)" 2>/dev/null || true)"
  [[ -n "$m" && "$m" != "." && "$m" != "module" ]] && printf '  %-12s -> %s\n' "$n" "$m"
done
if command -v modinfo >/dev/null; then
  for m in $( { awk '{print $1}' /proc/modules 2>/dev/null || true; } | grep -E '^(vbox|virtio|e1000|ahci|ext4)' | head -4 || true); do
    printf '\n$ modinfo -F version,description,filename %s\n' "$m"
    modinfo -F description "$m" 2>/dev/null | sed 's/^/  description: /'
    modinfo -F filename "$m" 2>/dev/null | sed 's/^/  filename:    /'
  done
fi

printf '\n== 3. Pesan kernel boot ini ==\n'
if systemd_aktif; then
  n_err="$(journalctl -k -b -p err --no-pager -q | wc -l)"
  printf 'pesan kernel prioritas err atau lebih tinggi: %s\n' "${n_err}"
  journalctl -k -b -p err --no-pager -q | tail -10
  info "Setiap error di atas harus dijelaskan: diabaikan (dengan alasan) atau dicatat sebagai defect."
  printf '\n== 4. Waktu boot ==\n'
  lihat systemd-analyze time
  printf '\n$ systemd-analyze blame | head -10\n'; systemd-analyze blame --no-pager 2>/dev/null | head -10
  printf '\n$ systemd-analyze critical-chain %s\n' "${CUSTOM_SERVICE}"
  systemd-analyze critical-chain "${CUSTOM_SERVICE}" --no-pager 2>&1 | tail -8
else
  lihat dmesg --level=err,crit,alert,emerg
  tunda "journal kernel dan waktu boot diambil di VM (systemd bukan PID 1 di sini)"
fi

printf '\n== 5. Batas user/kernel pada fitur produk (system call) ==\n'
fitur="${CUSTOM_FEATURE_COMMAND}"
if [[ -x "${fitur}" ]] && command -v strace >/dev/null; then
  pengguna="${SUDO_USER:-${EXPECTED_USER}}"
  printf '$ strace -f -c -o ringkas.txt %s   (sebagai %s)\n' "${fitur}" "${pengguna}"
  tmp="$(mktemp)"; chmod 0666 "${tmp}"
  if runuser -u "${pengguna}" -- strace -f -c -o "${tmp}" "${fitur}" >/dev/null 2>&1; then
    ok "fitur ${fitur##*/} selesai normal saat dilacak"
  else
    info "fitur keluar dengan status bukan 0 saat dilacak (catat dan jelaskan)"
  fi
  head -15 "${tmp}"; tail -1 "${tmp}"
  rm -f "${tmp}"
  info "Pilih 3 system call teratas dan jelaskan hubungannya dengan apa yang dilakukan fitur."
else
  tunda "strace atau ${fitur} tidak tersedia (sudo apt install strace)"
fi

printf '\n== 6. Ringkasan untuk laporan M4 ==\n'
printf 'kernel=%s modul=%s tainted=%s build_id=%s\n' "$(uname -r)" "${n_modul}" "${taint}" "${BUILD_ID}"
selesai
