#!/usr/bin/env bash
# Pemasangan paket Nova OS. Pemakaian:
#   sudo bash scripts/install.sh --dry-run --confirm-snapshot NAMA
#   sudo bash scripts/install.sh --confirm-snapshot NAMA
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${REPO_ROOT}/scripts/lib/common.sh"

require_root
require_supported_target
load_project_config "${REPO_ROOT}"
parse_mutation_args "$@"
export DEBIAN_FRONTEND=noninteractive

# Daftar paket: komentar (# ...) dan baris kosong dibuang; komentar di ujung baris juga aman.
mapfile -t PKGS < <(sed 's/#.*//' "${REPO_ROOT}/packages/custom.list" | awk 'NF{print $1}')
(( ${#PKGS[@]} > 0 )) || { echo "ERROR: packages/custom.list kosong" >&2; exit 1; }
echo "=== Paket (${#PKGS[@]}): ${PKGS[*]} ==="

add_spotify_repo() {
  install -d -m 0755 /etc/apt/keyrings
  curl -fsSL https://download.spotify.com/debian/pubkey_5384CE82BA52C83A.gpg \
    | gpg --dearmor --yes -o /etc/apt/keyrings/spotify.gpg
  chmod 0644 /etc/apt/keyrings/spotify.gpg
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/spotify.gpg] http://repository.spotify.com stable non-free" \
    > /etc/apt/sources.list.d/spotify.list
}

run_cmd apt-get update
run_cmd apt-get install -y --no-install-recommends curl ca-certificates gnupg software-properties-common

# Komponen universe resmi Ubuntu (menggantikan sources.list.d/nova-os-universe.list yang menduplikasi sumber bawaan).
run_cmd add-apt-repository -y universe
# PPA elementary STABLE dengan verifikasi tanda tangan (tanpa [trusted=yes]; PPA daily tidak dipakai).
run_cmd add-apt-repository -y ppa:elementary-os/stable

# Repo pihak ketiga (spotify-client). Pastikan diperbolehkan kebijakan kelas; hapus paket + fungsi ini bila tidak.
if [[ "${DRY_RUN}" == "true" ]]; then
  echo "[DRY-RUN] add_spotify_repo (kunci -> /etc/apt/keyrings/spotify.gpg, signed-by)"
else
  add_spotify_repo
fi

run_cmd apt-get update
if [[ "${DRY_RUN}" == "true" ]]; then
  echo "[DRY-RUN] debconf-set-selections: lightdm sebagai display manager bawaan"
else
  printf 'lightdm shared/default-x-display-manager select lightdm\n' | debconf-set-selections
fi
run_cmd apt-get install --no-install-recommends -y "${PKGS[@]}"
echo "=== Selesai ==="
