#!/usr/bin/env bash
# Pemeriksaan kesehatan lokal Nova OS. Hanya membaca; tidak membuka jaringan.
set -euo pipefail
[[ -f /usr/share/backgrounds/nova-os-wallpaper.png ]]
[[ -f /usr/share/pixmaps/nova-os-mark.svg ]]
[[ -f /etc/trpl-custom-os-release ]]
[[ -d /etc/nova-os && -d /var/lib/nova-os ]]
echo "OK"
