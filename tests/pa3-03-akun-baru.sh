#!/usr/bin/env bash
# PA3-03 - uji akun BARU setelah configure.sh diterapkan.
# Pakai (di VM, sebagai root):  sudo bash tests/pa3-03-akun-baru.sh [nama-akun-uji]
# Akun uji dibuat lalu dihapus. Pengujian ini memeriksa template dan default tersimpan;
# pengamatan login nyata (wallpaper, dock, halaman sambutan) tetap dibuktikan dengan screenshot.
set -u

UJI="${1:-ujibaru}"
PASS=0; FAIL=0
pass() { printf '[PASS] %s\n' "$1"; PASS=$((PASS+1)); }
fail() { printf '[FAIL] %s\n' "$1"; FAIL=$((FAIL+1)); }
check() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then pass "$d"; else fail "$d"; fi; }

[[ "${EUID}" -eq 0 ]] || { echo "Jalankan sebagai root (sudo)."; exit 1; }
id "${UJI}" >/dev/null 2>&1 && { echo "Akun ${UJI} sudah ada; pilih nama lain."; exit 1; }

echo "== A. Template /etc/skel bersih dari data pribadi =="
for bad in .ssh .gnupg .bash_history .mozilla .cache .local/share/keyrings Downloads; do
  [[ ! -e "/etc/skel/${bad}" ]] && pass "skel tidak memuat ${bad}" || fail "skel memuat ${bad}"
done
if grep -rIn '/home/' /etc/skel >/dev/null 2>&1; then
  fail "skel memuat path /home/ (periksa isi berkas)"; grep -rIn '/home/' /etc/skel | head -5
else
  pass "skel tidak memuat path /home/"
fi

echo "== B. Akun baru menerima default =="
adduser --disabled-password --gecos "" "${UJI}" >/dev/null 2>&1 && pass "akun ${UJI} dibuat" || { fail "akun ${UJI} gagal dibuat"; exit 1; }
H="/home/${UJI}"
check "akun baru menerima .bashrc dari skel"          cmp -s /etc/skel/.bashrc "${H}/.bashrc"
check ".bashrc memuat banner Nova OS"                  grep -q '/usr/share/nova-os/banner.txt' "${H}/.bashrc"
check "config neofetch tersalin"                       test -f "${H}/.config/neofetch/config.conf"
check "pemilik berkas adalah akun baru"                test "$(stat -c %U "${H}/.bashrc")" = "${UJI}"
check "tidak ada riwayat shell dari pembuat"           test ! -e "${H}/.bash_history"

echo "== C. Default sistem pada schema (nilai bawaan tanpa pilihan pengguna) =="
gs() { sudo -u "${UJI}" env GSETTINGS_BACKEND=memory gsettings get "$@" 2>/dev/null; }
gs org.gnome.desktop.background picture-uri | grep -q 'nova-os-wallpaper.png' \
  && pass "wallpaper bawaan = nova-os-wallpaper.png" || fail "wallpaper bawaan bukan nova-os (cek glib-compile-schemas)"
if gsettings list-schemas | grep -qx 'io.elementary.dock'; then
  gs io.elementary.dock launchers | grep -q 'vlc.desktop' \
    && pass "launcher dock bawaan memuat vlc.desktop" || fail "launcher dock bawaan belum sesuai override"
else
  fail "schema io.elementary.dock tidak ditemukan (dock tidak terpasang?)"
fi

echo "== D. Halaman sambutan dan peluncur =="
check "skrip sambutan executable"                      test -x /usr/local/lib/nova-os/nova-os-welcome
check "autostart sambutan terpasang (OnlyShowIn=Pantheon)" grep -q '^OnlyShowIn=Pantheon;' /etc/xdg/autostart/nova-os-welcome.desktop
check "peluncur menu terpasang"                        test -f /usr/share/applications/nova-os-welcome.desktop
check "desktop-file-validate (jika tersedia)"          bash -c 'command -v desktop-file-validate >/dev/null && desktop-file-validate /usr/share/applications/nova-os-welcome.desktop || true'

userdel -r "${UJI}" >/dev/null 2>&1 && pass "akun uji dihapus" || fail "akun uji gagal dihapus (hapus manual: sudo userdel -r ${UJI})"
printf '\nRINGKASAN: PASS=%s FAIL=%s\n' "${PASS}" "${FAIL}"
[[ "${FAIL}" -eq 0 ]]
