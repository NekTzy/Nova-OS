#!/usr/bin/env bash
# Pustaka uji minimal untuk tests/*.sh. Di-source. Ganti dengan test-lib resmi starter bila tersedia.
TEST_PASS=0; TEST_FAIL=0
REPO_ROOT_TEST="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

load_test_config() {
  # shellcheck disable=SC1091
  if [[ -r /etc/nova-os/project.env ]]; then source /etc/nova-os/project.env
  else source "${REPO_ROOT_TEST}/configs/project.env"; fi
}
pass() { printf '[PASS] %s\n' "$1"; TEST_PASS=$((TEST_PASS+1)); }
fail() { printf '[FAIL] %s\n' "$1"; TEST_FAIL=$((TEST_FAIL+1)); }
finish() {
  printf '\nRINGKASAN: PASS=%s FAIL=%s\n' "${TEST_PASS}" "${TEST_FAIL}"
  (( TEST_FAIL == 0 ))
}
