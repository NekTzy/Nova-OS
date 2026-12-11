#!/usr/bin/env bash
# Self-test fitur lokal. Dapat dijalankan oleh akun biasa (tidak memerlukan root).
set -euo pipefail
grep -qx 'ID=nova-os' /etc/os-release
grep -qx 'ID=nova-os' /etc/trpl-custom-os-release
glib-compile-schemas --dry-run /usr/share/glib-2.0/schemas/
/usr/local/bin/nova-os-health
