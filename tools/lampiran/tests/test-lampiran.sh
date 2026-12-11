#!/usr/bin/env bash
# Pemeriksaan statis dan dry-run untuk tools/lampiran. Tidak memerlukan root dan tidak mengubah sistem.
# Pakai (dari root repository): bash tools/lampiran/tests/test-lampiran.sh
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
lulus=0; gagal=0
cek() { local ket="$1"; shift; if "$@" >/tmp/test-lampiran.$$ 2>&1; then printf '[PASS] %s\n' "$ket"; lulus=$((lulus+1));
        else printf '[FAIL] %s\n' "$ket"; sed 's/^/       /' /tmp/test-lampiran.$$ | head -15; gagal=$((gagal+1)); fi; }
boleh_blocked() { "$@"; local rc=$?; [[ $rc -eq 0 || $rc -eq 2 ]]; }

for f in "${DIR}"/*.sh; do cek "sintaks bash ${f##*/}" bash -n "$f"; done
if command -v shellcheck >/dev/null; then
  cek "shellcheck (tingkat warning)" shellcheck -x -S warning "${DIR}"/*.sh
else
  printf '[INFO] shellcheck tidak terpasang; dilewati (sudo apt install shellcheck)\n'
fi
cek "tidak ada placeholder template yang tertinggal setelah render" bash -c "
  source '${DIR}/lab-lib.sh' >/dev/null
  shopt -s nullglob; n=0
  for t in '${DIR}'/templates/*; do n=\$((n+1)); out=\$(render_template \"\$t\") || exit 1
    grep -q '@[A-Z_]*@' <<<\"\$out\" && { echo \"placeholder tertinggal: \$t\"; exit 1; }; done
  (( n >= 3 )) || { echo 'template tidak ditemukan'; exit 1; }"
cek "skrip tidak pernah menyalin direktori cadangan ke / secara utuh" bash -c "! grep -nE 'cp -a [^ ]*/\\.\" /' '${DIR}'/*.sh"
cek "dry-run l1-akun.sh" bash "${DIR}/l1-akun.sh" --dry-run
cek "dry-run l1-firewall.sh" bash "${DIR}/l1-firewall.sh" --dry-run
cek "dry-run l2-log.sh --pasang" boleh_blocked bash "${DIR}/l2-log.sh" --pasang --dry-run
cek "dry-run l3-isolasi.sh pasang" boleh_blocked bash "${DIR}/l3-isolasi.sh" pasang --dry-run
rm -f /tmp/test-lampiran.$$
printf 'RINGKASAN: PASS=%d FAIL=%d\n' "$lulus" "$gagal"
(( gagal == 0 ))
