#!/usr/bin/env bash
# L1 — Inventaris jaringan dan paparan port (REQ-NET-01, REQ-SEC-01). Hanya membaca.
# Pakai: ./l1-jaringan.sh                 laporan; sudo memberi nama proses pada setiap port
#        sudo ./l1-jaringan.sh --uji-port-liar [PORT]
#            uji negatif: membuka listener sementara (default 8088) selama uji berlangsung,
#            memastikan pemeriksaan menandainya sebagai port tak diizinkan, lalu menutupnya.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lab-lib.sh"

UJI_LIAR="no"; PORT_LIAR="8088"
while (( $# )); do
  case "$1" in
    --uji-port-liar) UJI_LIAR="yes"; if [[ "${2:-}" =~ ^[0-9]+$ ]]; then PORT_LIAR="$2"; shift; fi ;;
    *) printf 'Opsi tidak dikenal: %s\n' "$1" >&2; exit 64 ;;
  esac
  shift
done
mulai_bukti L1 "jaringan$( [[ ${UJI_LIAR} == yes ]] && printf -- '-port-liar')"

pid_liar=""
if [[ "${UJI_LIAR}" == "yes" ]]; then
  [[ ${EUID} -eq 0 ]] || { printf '[BLOCKED] --uji-port-liar perlu sudo.\n' >&2; exit 3; }
  info "Membuka listener latihan pada 0.0.0.0:${PORT_LIAR} sebagai nobody"
  runuser -u nobody -- python3 -m http.server "${PORT_LIAR}" --bind 0.0.0.0 --directory /nonexistent \
    >/dev/null 2>&1 &
  pid_liar=$!
  trap '[[ -n "${pid_liar}" ]] && kill "${pid_liar}" 2>/dev/null; true' EXIT
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    ss -lntH "sport = :${PORT_LIAR}" | grep -q . && break; sleep 0.3
  done
fi

printf '== Antarmuka dan alamat ==\n'
lihat ip -brief address
printf '\n== Rute ==\n'
lihat ip route
if ip route show default | grep -q '^default'; then ok "REQ-NET-01 default route tersedia"; else gagal "REQ-NET-01 default route tidak ada"; fi

printf '\n== DNS ==\n'
if command -v resolvectl >/dev/null && systemd_aktif; then lihat resolvectl dns; else lihat cat /etc/resolv.conf; fi
if getent ahosts "${NETWORK_TEST_HOST}" >/dev/null 2>&1; then
  ok "REQ-NET-01 DNS dapat me-resolve ${NETWORK_TEST_HOST}"
else
  gagal "REQ-NET-01 DNS gagal me-resolve ${NETWORK_TEST_HOST} (cek NAT VM, resolv.conf, atau mode offline produk)"
fi

printf '\n== Port TCP yang mendengarkan ==\n'
DITANDAI=()
printf '%-24s %-7s %-14s %s\n' "ALAMAT" "PORT" "STATUS" "PROSES"
while read -r alamat proses; do
  port="${alamat##*:}"; host="${alamat%:*}"; host="${host#[}"; host="${host%]}"
  [[ "${port}" =~ ^[0-9]+$ ]] || continue
  case "${host}" in
    127.*|::1) status="loopback" ;;
    *) if value_in_list_lab "${port}" "${ALLOWED_LISTEN_TCP_PORTS:-}"; then status="diizinkan"; else status="TAK-DIIZINKAN"; fi ;;
  esac
  printf '%-24s %-7s %-14s %s\n' "${host}" "${port}" "${status}" "${proses:--}"
  case "${status}" in
    diizinkan) ok "REQ-SEC-01 port ${port} ada di ALLOWED_LISTEN_TCP_PORTS" ;;
    TAK-DIIZINKAN) DITANDAI+=("${port}"); gagal "REQ-SEC-01 port ${port} mendengarkan di ${host} tetapi tidak ada di ALLOWED_LISTEN_TCP_PORTS" ;;
  esac
done < <(ss -lntpH 2>/dev/null | awk '{p=""; for(i=6;i<=NF;i++) p=p $i; match(p,/"[^"]+"/); print $4, (RSTART? substr(p,RSTART+1,RLENGTH-2):"-")}')

for port in ${EXPECTED_OPEN_TCP_PORTS:-}; do
  if ss -lntH "sport = :${port}" | grep -q .; then ok "REQ-NET-01 port fitur ${port} mendengarkan"
  else gagal "REQ-NET-01 port fitur ${port} tidak mendengarkan"; fi
done

printf '\n== Firewall ==\n'
if command -v ufw >/dev/null; then
  if [[ ${EUID} -eq 0 ]]; then lihat ufw status verbose; else info "ufw status perlu sudo"; fi
else
  gagal "REQ-SEC-01 ufw tidak terpasang"
fi

if [[ "${UJI_LIAR}" == "yes" ]]; then
  printf '\n== Kesimpulan uji negatif ==\n'
  if value_in_list_lab "${PORT_LIAR}" "${DITANDAI[*]:-}"; then
    info "Uji negatif BERHASIL: port liar ${PORT_LIAR} ditandai TAK-DIIZINKAN."
    info "tests/network-test.sh memakai aturan yang sama dan akan FAIL REQ-SEC-01 selama port ini terbuka."
    LAB_FAIL=$((LAB_FAIL - 1))
    ok "REQ-SEC-01 pemeriksaan mampu mendeteksi port tak diizinkan"
  else
    gagal "REQ-SEC-01 port liar tidak terdeteksi; periksa ALLOWED_LISTEN_TCP_PORTS dan perintah ss"
  fi
  kill "${pid_liar}" 2>/dev/null || true; wait "${pid_liar}" 2>/dev/null || true; pid_liar=""
  info "Listener latihan ditutup. FAIL lain di atas adalah temuan nyata yang harus ditindaklanjuti."
fi
selesai
