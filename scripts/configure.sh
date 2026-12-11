#!/usr/bin/env bash
# Konfigurasi Nova OS. Pemakaian:
#   sudo bash scripts/configure.sh --dry-run --confirm-snapshot NAMA
#   sudo bash scripts/configure.sh --confirm-snapshot NAMA [--mode vm|image]
# Semua penulisan ke sistem melalui run_cmd/install_file agar dry-run tidak mengubah apa pun.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${REPO_ROOT}/scripts/lib/common.sh"

require_root
require_supported_target
load_project_config "${REPO_ROOT}"
parse_mutation_args "$@"

# Akun service dan group diatur oleh tools/lampiran/l1-akun.sh. Ubah hanya lewat variabel ini
# (dan catat keputusannya di docs/architecture.md); jangan membuat akun kedua di skrip ini.
export LAB_SVC_USER="${LAB_SVC_USER:-${OS_ID}-svc}"
export LAB_GROUP="${LAB_GROUP:-${OS_ID}-tim}"

lampiran() {  # lampiran <skrip> [argumen...]; dry-run diteruskan ke skrip lampiran
  local s="${REPO_ROOT}/tools/lampiran/$1" rc=0; shift
  if [[ "${DRY_RUN}" == "true" ]]; then bash "${s}" "$@" --dry-run || rc=$?; else bash "${s}" "$@" || rc=$?; fi
  case "${rc}" in
    0) ;;
    2) echo "[WARN] ${s##*/} selesai dengan status BLOCKED (bagian yang belum bisa diperiksa); catat sebagai temuan" >&2 ;;
    *) echo "ERROR: ${s##*/} gagal (exit ${rc})" >&2; exit "${rc}" ;;
  esac
}

echo "=== Mengonfigurasi ${OS_NAME} (mode: ${MODE}, dry-run: ${DRY_RUN}, snapshot: ${SNAPSHOT_NAME:-n/a}) ==="
echo "    sumber: ${REPO_ROOT}  build: ${BUILD_ID}"

# Preflight: semua source harus ada SEBELUM perubahan pertama (T02/bagian 5).
PLY_SRC="${REPO_ROOT}/assets/plymouth/nova-os"
PLY_FILES=(nova-os.plymouth nova-os.script logo.png logo_circle.png wordmark.png \
           plymouth_background_future.png password_dot.png password_dot16.png \
           password_field.png password_field16.png)
PREFLIGHT=(
  configs/os-release configs/project.env configs/mimeapps.list
  configs/zzzz_nova-os-wallpaper.gschema.override configs/zz_nova-os-dock.gschema.override
  configs/skel/.bashrc configs/skel/.config/neofetch/config.conf
  configs/lightdm/50-greeter.conf
  configs/systemd/nova-os-health.service
  services/nova-os-health.sh services/nova-os-feature-self-test.sh
  configs/bin/nova-os-welcome configs/xdg/nova-os-welcome.autostart.desktop
  configs/applications/nova-os-welcome.desktop
  assets/nova-os/nova-os-wallpaper.png assets/nova-os/logo.svg
)
for f in "${PLY_FILES[@]}"; do PREFLIGHT+=("assets/plymouth/nova-os/${f}"); done
missing=0
for f in "${PREFLIGHT[@]}"; do
  [[ -f "${REPO_ROOT}/${f}" ]] || { echo "ERROR preflight: source tidak ada: ${f}" >&2; missing=1; }
done
(( missing == 0 )) || { echo "Preflight gagal; tidak ada perubahan sistem dilakukan." >&2; exit 1; }

# 1. Identitas OS
install_file "${REPO_ROOT}/configs/os-release" /etc/os-release 0644 root root
install_file "${REPO_ROOT}/configs/os-release" /etc/trpl-custom-os-release 0644 root root

# 2. Aset branding (mode 0644 untuk data, 0755 untuk direktori; bukan 0777)
run_cmd install -d -m 0755 /usr/share/nova-os /usr/share/backgrounds /usr/share/pixmaps /etc/nova-os
while IFS= read -r -d '' f; do
  install_file "${f}" "/usr/share/nova-os/$(basename "${f}")" 0644 root root
done < <(find "${REPO_ROOT}/assets/nova-os" -maxdepth 1 -type f -print0 | sort -z)
install_file "${REPO_ROOT}/assets/nova-os/nova-os-wallpaper.png" "${BRANDING_WALLPAPER_PATH}" 0644 root root
install_file "${REPO_ROOT}/assets/nova-os/logo.svg" "${BRANDING_LOGO_PATH}" 0644 root root
install_file "${REPO_ROOT}/configs/project.env" /etc/nova-os/project.env 0644 root root
# Symlink wallpaper bawaan elementary: lewati bila path itu berkas biasa. Periksa pemilik paket: dpkg -S <path>
if [[ -e /usr/share/backgrounds/elementaryos-default && ! -L /usr/share/backgrounds/elementaryos-default ]]; then
  echo "[WARN] /usr/share/backgrounds/elementaryos-default bukan symlink; dilewati"
else
  run_cmd ln -sfn "${BRANDING_WALLPAPER_PATH}" /usr/share/backgrounds/elementaryos-default
fi

# 3. Akun, group, dan izin direktori produk (lampiran L1; menggantikan useradd/chown manual)
run_cmd install -d -m 0755 /var/lib/nova-os /var/log/nova-os
lampiran l1-akun.sh

# 4. Bahasa dan greeter LightDM (source: configs/lightdm/50-greeter.conf)
run_cmd update-locale LANG=en_US.UTF-8
run_cmd install -d -m 0755 /etc/lightdm/lightdm.conf.d
install_file "${REPO_ROOT}/configs/lightdm/50-greeter.conf" /etc/lightdm/lightdm.conf.d/50-greeter.conf 0644 root root
# Berkas lama prototipe yang digantikan:
if [[ -f /etc/lightdm/lightdm.conf.d/50-nova-os-locale.conf ]]; then
  run_cmd rm -f /etc/lightdm/lightdm.conf.d/50-nova-os-locale.conf
fi

# 5. MIME dan GSettings override (default sistem; pilihan pengguna tetap menang)
install_file "${REPO_ROOT}/configs/mimeapps.list" /etc/xdg/mimeapps.list 0644 root root
install_file "${REPO_ROOT}/configs/zzzz_nova-os-wallpaper.gschema.override" \
  /usr/share/glib-2.0/schemas/zzzz_nova-os-wallpaper.gschema.override 0644 root root
install_file "${REPO_ROOT}/configs/zz_nova-os-dock.gschema.override" \
  /usr/share/glib-2.0/schemas/zz_nova-os-dock.gschema.override 0644 root root
run_cmd glib-compile-schemas /usr/share/glib-2.0/schemas/

# 6. Template akun baru (/etc/skel; hanya akun yang dibuat sesudah ini)
install_file "${REPO_ROOT}/configs/skel/.bashrc" /etc/skel/.bashrc 0644 root root
install_file "${REPO_ROOT}/configs/skel/.config/neofetch/config.conf" \
  /etc/skel/.config/neofetch/config.conf 0644 root root

# 7. Halaman sambutan (PA3-03): skrip pengguna, autostart sekali, peluncur menu
run_cmd install -d -m 0755 /usr/local/lib/nova-os
install_file "${REPO_ROOT}/configs/bin/nova-os-welcome" /usr/local/lib/nova-os/nova-os-welcome 0755 root root
install_file "${REPO_ROOT}/configs/xdg/nova-os-welcome.autostart.desktop" \
  /etc/xdg/autostart/nova-os-welcome.desktop 0644 root root
install_file "${REPO_ROOT}/configs/applications/nova-os-welcome.desktop" \
  /usr/share/applications/nova-os-welcome.desktop 0644 root root

# 8. Batas log (render template lampiran: journald + logrotate)
lampiran l2-log.sh --pasang

# 9. Service kesehatan (source: services/ dan configs/systemd/)
install_file "${REPO_ROOT}/services/nova-os-health.sh" /usr/local/bin/nova-os-health 0755 root root
install_file "${REPO_ROOT}/services/nova-os-feature-self-test.sh" /usr/local/bin/nova-os-feature-self-test 0755 root root
install_file "${REPO_ROOT}/configs/systemd/nova-os-health.service" /etc/systemd/system/nova-os-health.service 0644 root root

# 10. Aktivasi service dan firewall sesuai konteks (VM vs chroot Cubic)
if [[ "${MODE}" == "image" ]]; then
  run_cmd systemctl --root=/ enable nova-os-health.service
  run_cmd systemctl --root=/ enable ufw.service
  run_cmd systemctl --root=/ enable lightdm.service
  echo "[INFO] mode image: pengaturan UFW dan initramfs dibahas pada PA4"
else
  run_cmd systemctl daemon-reload
  run_cmd systemctl enable --now nova-os-health.service
  if command -v ufw >/dev/null 2>&1; then
    run_cmd ufw default deny incoming
    run_cmd ufw default allow outgoing
    run_cmd ufw --force enable
  else
    echo "[WARN] ufw tidak terpasang; firewall tidak dikonfigurasi"
  fi
fi

# 11. Tema Plymouth (hanya 10 berkas yang dipakai tema; splash.script tidak dipasang)
run_cmd install -d -m 0755 /usr/share/plymouth/themes/nova-os
for f in "${PLY_FILES[@]}"; do
  install_file "${PLY_SRC}/${f}" "/usr/share/plymouth/themes/nova-os/${f}" 0644 root root
done
NOVA_THEME=/usr/share/plymouth/themes/nova-os/nova-os.plymouth
CURRENT_THEME="$(update-alternatives --query default.plymouth 2>/dev/null | awk '/^Value:/{print $2}' || true)"
if [[ "${CURRENT_THEME}" != "${NOVA_THEME}" ]]; then
  echo "[INFO] tema Plymouth sebelumnya: ${CURRENT_THEME:-<tidak ada>} (catat untuk pemulihan)"
  run_cmd update-alternatives --install /usr/share/plymouth/themes/default.plymouth default.plymouth "${NOVA_THEME}" 200
  run_cmd update-alternatives --set default.plymouth "${NOVA_THEME}"
  if [[ "${MODE}" == "vm" ]]; then
    run_cmd update-initramfs -u
  fi
else
  echo "[SKIP] tema Plymouth nova-os sudah aktif"
fi

echo "=== Selesai ==="
