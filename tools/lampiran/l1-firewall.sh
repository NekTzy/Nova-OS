#!/usr/bin/env bash
# L1 — Menerapkan kebijakan firewall produk dengan UFW (REQ-SEC-01).
# Pakai: sudo ./l1-firewall.sh [--dry-run]
# Kebijakan: tolak semua koneksi masuk, izinkan keluar, buka hanya EXPECTED_OPEN_TCP_PORTS.
# Aturan lama yang tidak dikenal TIDAK dihapus otomatis; skrip hanya melaporkannya.
# Akses lewat SSH? Pastikan port 22 tercantum di EXPECTED_OPEN_TCP_PORTS sebelum menjalankan.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"
for a in "$@"; do
  case "$a" in --dry-run) LAB_DRY_RUN="yes" ;; *) printf 'Opsi tidak dikenal: %s\n' "$a" >&2; exit 64 ;; esac
done
perlu_root
mulai_bukti L1 firewall
command -v ufw >/dev/null || { tunda "ufw belum terpasang (sudo apt install ufw)"; selesai; }

for port in ${EXPECTED_OPEN_TCP_PORTS:-}; do
  value_in_list_lab "${port}" "${ALLOWED_LISTEN_TCP_PORTS:-}" || \
    { gagal "port ${port} ada di EXPECTED_OPEN_TCP_PORTS tetapi tidak di ALLOWED_LISTEN_TCP_PORTS"; }
done
(( LAB_FAIL == 0 )) || selesai

ubah ufw default deny incoming
ubah ufw default allow outgoing
for port in ${EXPECTED_OPEN_TCP_PORTS:-}; do
  ubah ufw allow "${port}/tcp" comment "${OS_ID} fitur produk"
done
ubah ufw --force enable

if [[ "${LAB_DRY_RUN}" != "yes" ]]; then
  out="$(ufw status verbose)"
  printf '%s\n' "${out}"
  grep -Eqi '^Status:[[:space:]]+active' <<<"${out}" && ok "REQ-SEC-01 UFW aktif" || gagal "REQ-SEC-01 UFW tidak aktif"
  grep -Eqi 'deny \(incoming\)' <<<"${out}" && ok "REQ-SEC-01 default incoming = deny" || gagal "REQ-SEC-01 default incoming bukan deny"
  # Laporkan aturan ALLOW yang tidak berasal dari kebijakan produk.
  while read -r rule; do
    p="${rule%%/*}"; p="${p%% *}"
    if value_in_list_lab "${p}" "${EXPECTED_OPEN_TCP_PORTS:-}"; then ok "REQ-SEC-01 aturan sesuai kebijakan: ${rule}"
    else gagal "REQ-SEC-01 aturan di luar kebijakan: ${rule} (hapus dengan 'ufw delete' atau tambahkan ke project.env beserta alasan)"; fi
  done < <(ufw status | awk '/ALLOW/ && !/\(v6\)/ {print $1}')
  info "Uji dari HOST (bukan dari VM): nc -vz <IP-VM> <port>. Port yang tidak dibuka harus timeout/ditolak."
fi
selesai
