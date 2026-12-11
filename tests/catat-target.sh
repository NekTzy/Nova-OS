#!/usr/bin/env bash
# Mencatat keadaan target produk (ada/tidak, checksum, mode, pemilik, status service).
# Pakai:  bash tests/catat-target.sh > evidence/PA3-keadaan-SEBELUM.txt
#         (jalankan perintah yang diuji)
#         bash tests/catat-target.sh > evidence/PA3-keadaan-SESUDAH.txt
#         diff evidence/PA3-keadaan-SEBELUM.txt evidence/PA3-keadaan-SESUDAH.txt
set -u
TARGETS=(
  /etc/os-release /etc/trpl-custom-os-release /etc/nova-os/project.env
  /usr/share/nova-os/welcome.html /usr/share/nova-os/logo.svg
  /usr/share/backgrounds/nova-os-wallpaper.png /usr/share/pixmaps/nova-os-mark.svg
  /usr/share/glib-2.0/schemas/zzz_nova-os-wallpaper.gschema.override
  /usr/share/glib-2.0/schemas/zz_nova-os-dock.gschema.override
  /etc/xdg/mimeapps.list /etc/skel/.bashrc /etc/skel/.config/neofetch/config.conf
  /etc/lightdm/lightdm.conf.d/50-greeter.conf /etc/lightdm/lightdm.conf.d/50-nova-os-locale.conf
  /usr/local/lib/nova-os/nova-os-welcome /etc/xdg/autostart/nova-os-welcome.desktop
  /usr/share/applications/nova-os-welcome.desktop
  /etc/systemd/journald.conf.d/50-nova-os.conf /etc/logrotate.d/nova-os
  /usr/local/bin/nova-os-health /usr/local/bin/nova-os-feature-self-test
  /etc/systemd/system/nova-os-health.service
  /usr/share/plymouth/themes/nova-os/nova-os.plymouth /usr/share/plymouth/themes/nova-os/nova-os.script
)
for t in "${TARGETS[@]}"; do
  if [[ -e "${t}" || -L "${t}" ]]; then
    printf 'ADA    %s  %s  %s\n' "$(stat -c '%a %U:%G' "${t}")" "$( [[ -f "${t}" ]] && sha256sum "${t}" | cut -c1-16 || echo -)" "${t}"
  else
    printf 'BELUM  %s\n' "${t}"
  fi
done
printf 'service-enabled: %s\n' "$(systemctl is-enabled nova-os-health.service 2>&1)"
printf 'plymouth-aktif : %s\n' "$(update-alternatives --query default.plymouth 2>/dev/null | awk '/^Value:/{print $2}')"
printf 'akun-svc       : %s\n' "$(getent passwd nova-os-svc | cut -d: -f1,7)"
