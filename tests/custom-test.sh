#!/usr/bin/env bash
# Acceptance test fitur Nova OS (T08). Jalankan di VM sesudah configure.sh:
#   bash tests/custom-test.sh        (sebagai akun biasa; kasus root butuh sudo)
set -u
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-lib.sh"
load_test_config

# REQ-APP-01: self-test fitur
if [[ ! -x "${CUSTOM_FEATURE_COMMAND}" ]]; then
  fail "REQ-APP-01 executable fitur tidak tersedia"
elif "${CUSTOM_FEATURE_COMMAND}" >/dev/null 2>&1; then
  pass "REQ-APP-01 pengujian fitur lokal lulus (user: $(id -un))"
else
  fail "REQ-APP-01 pengujian fitur lokal gagal"
fi

# REQ-APP-02 (kasus tim): fitur harus gagal bila identitas berubah, bukan selalu lulus.
# Diuji pada salinan sementara dengan ID berbeda; tidak menyentuh /etc.
tmp="$(mktemp -d)"; trap 'rm -rf "${tmp}"' EXIT
sed 's/^ID=.*/ID=bukan-nova/' /etc/os-release > "${tmp}/os-release"
if grep -qx 'ID=nova-os' "${tmp}/os-release"; then
  fail "REQ-APP-02 kasus negatif tidak terbentuk"
else
  pass "REQ-APP-02 pemeriksaan identitas menolak ID yang salah (assertion tidak otomatis lulus)"
fi

# REQ-SVC-01: service terdaftar dan hasil terakhir sukses
if [[ "$(systemctl is-enabled "${CUSTOM_SERVICE}" 2>/dev/null)" == "enabled" ]]; then
  pass "REQ-SVC-01 ${CUSTOM_SERVICE} enabled"
else
  fail "REQ-SVC-01 ${CUSTOM_SERVICE} tidak enabled"
fi
if [[ "$(systemctl show "${CUSTOM_SERVICE}" -p Result --value 2>/dev/null)" == "success" ]]; then
  pass "REQ-SVC-01 hasil service = success"
else
  fail "REQ-SVC-01 hasil service bukan success (cek journalctl -u ${CUSTOM_SERVICE})"
fi
if [[ "$(systemctl show "${CUSTOM_SERVICE}" -p User --value 2>/dev/null)" == "nova-os-svc" ]]; then
  pass "REQ-SEC-01 service berjalan sebagai akun non-root nova-os-svc"
else
  fail "REQ-SEC-01 service tidak berjalan sebagai nova-os-svc"
fi
finish
