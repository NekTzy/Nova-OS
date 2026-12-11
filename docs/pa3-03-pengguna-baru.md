# PA3-03 - Pengguna baru tanpa menimpa data lama

## Pemetaan "profil" modul ke Pantheon
Modul memakai profil XFCE (`configs/desktop/profile`, XML xfconf). Nova OS memakai Pantheon, sehingga
default desktop berada pada dua mekanisme berikut. Pemetaan ini sengaja dicatat agar penilai tidak
mencari folder yang memang tidak ada.

| Mekanisme | Source di repo | Target | Berlaku untuk |
|---|---|---|---|
| Template akun | `configs/skel/` | `/etc/skel/` | hanya akun yang dibuat sesudah penerapan |
| GSettings override | `configs/zz_nova-os-*.gschema.override` | `/usr/share/glib-2.0/schemas/` (+ `glib-compile-schemas`) | semua akun yang belum menetapkan nilainya sendiri |
| MIME default | `configs/mimeapps.list` | `/etc/xdg/mimeapps.list` | semua akun, kecuali yang punya berkas pribadi |
| Sambutan | `configs/bin`, `configs/xdg`, `configs/applications` | `/usr/local/lib/nova-os`, `/etc/xdg/autostart`, `/usr/share/applications` | semua akun (sekali per akun) |

## Kebijakan akun lama dan baru
- `/etc/skel` tidak mengubah akun yang sudah ada (perilaku bawaan useradd/adduser).
- Override GSettings hanya mengganti nilai **bawaan**. Nilai yang sudah dipilih pengguna (user dconf) tetap menang,
  jadi pilihan akun lama tidak ditimpa. Akun lama yang belum pernah mengubah wallpaper/dock akan ikut
  melihat default baru setelah schema dikompilasi dan login ulang. Ini disengaja dan dicatat di sini.
- Penerapan ulang tidak menimpa pilihan pengguna dan tidak menyalin apa pun dari home akun pembuat.
- Salinan `mimeapps.list` di skel dihapus: salinan itu membekukan asosiasi ke setiap home baru dan
  menutupi pembaruan `/etc/xdg/mimeapps.list` pada versi berikutnya.
- Migrasi pengaturan akun lama tidak dilakukan pada PA3. Bila nanti perlu, rancang versi profil dan uji di salinan VM.

## Tiga default produk dan tiga hal yang boleh diubah pengguna (USULAN, putuskan bersama kelompok)
Default produk: (1) identitas sistem (os-release, Plymouth, greeter, logo); (2) launcher dock aplikasi media
dan asosiasi MIME bawaan; (3) wallpaper bawaan dan banner terminal.
Boleh diubah pengguna: (1) wallpaper (override hanya nilai awal); (2) susunan dock (tambah/hapus launcher);
(3) asosiasi MIME pribadi, tema terang/gelap, dan pengaturan bahasa.
Identitas tim tetap terjaga karena identitas sistem berada di area root dan tidak berubah oleh pilihan pengguna.

## Halaman sambutan
Keputusan: tampil **sekali** pada login pertama (autostart, ditandai `~/.config/nova-os/welcome-shown`) dan
selalu tersedia di menu aplikasi ("Selamat Datang di Nova OS"). Skrip berjalan sebagai pengguna biasa, memeriksa
keadaan, dan tidak memerlukan sudo. Pengguna dapat menonaktifkannya lewat pengaturan startup.

## Bukti yang dikumpulkan (isi sesudah menjalankan di VM bersih)
- [ ] Hash sebelum penerapan: `sha256sum ~kelompok3/.bashrc` (akun lama) - dan sesudahnya, harus sama.
- [ ] `evidence/PA3-03-akun-baru.log` dari `sudo bash tests/pa3-03-akun-baru.sh | tee ...`
- [ ] Screenshot login akun baru: wallpaper, dock, halaman sambutan, banner terminal (BUKAN akun kelompok3).
- [ ] Hasil `gsettings get` dan `dconf dump /io/elementary/dock/` di sesi akun baru (cek tidak ada nilai pengguna yang tertulis sendiri).
