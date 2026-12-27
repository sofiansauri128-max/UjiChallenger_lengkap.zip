# UjiChallenger - catatan lanjutan (27 Desember 2026)

## Isi paket
- asli/  : file kiriman pengguna (ZIP .yft/.ytd dan .meta). Jangan diubah.
- Folder utama UjiChallenger/: proyek Godot 4.8 (main.gd, efek.gd, rusak.gd, rintangan.gd, main.tscn, project.godot). Tidak ada lagi folder proyek/.
- alat/  : buat_model.sh membuat ulang model/*.glb dan peta/
- uji/   : t.gd (kendali), z.gd (rintangan), d.gd (animasi); salin ke folder utama lalu jalankan

## Menyiapkan
    sh alat/buat_model.sh
    godot --headless --path . --import
Godot: github.com/godotengine/godot-builds, rilis 4.8-stable (linux.x86_64).

## Sudah selesai
- Konversi ke GLB (biasa dan hi), tanpa penyederhanaan mesh; tekstur jadi PNG, tanpa mipmap
- Kendali sentuh dan keyboard, fisika dari handling.meta, kamera luar dan sopir
- 7 warna dari carvariations.meta (RGB perkiraan) x 3 kilap = 21 variasi
- Peta specular jadi kekasaran; bahan pengganti untuk hitam dan kaca
- Animasi pintu kiri/kanan, kap, bagasi; setir ikut berputar
- Zona: polisi tidur, lompatan, jalan rusak, slalom, tabrakan, jembatan
- Hambatan udara, dorongan per gigi, kolong tabrakan serong
- (baru) Gigi otomatis 5 tingkat, jeda 0,3 dtk, RPM 800-6500
- (baru) ABS (tombol ABS / B) dan TCS (tombol TCS / T)
- (baru) Bodi miring dan menunduk (hanya tampilan), penahan guling
- (baru) Suara mesin buatan dan jejak ban (efek.gd)
- (perbaikan) redaman bawaan Godot dimatikan; maksimum naik dari 90 ke 133 km/jam
- uji/f.gd menguji fitur baru
- Geser layar memutar kamera (luar dan sopir)
- Bantuan lepas saat nyangkut ringan (maks 4 loncatan kecil); uji/k.gd
- Kamera 20% lebih dekat (5,36 m) dan tidak tertinggal saat ngebut
- Kerusakan bodi (rusak.gd): penyok, lipatan, gores, kaca retak, asap, bunyi; ULANG memperbaiki; uji/n.gd

## Belum selesai
- Ekor mobil hanya sedikit mengayun saat TCS mati
- Belum ada suara decit ban dan tombol bisu
Lainnya:
- Kerusakan belum mengubah tenaga/kemudi, bentuk tabrakan, dan roda; bagian tidak copot
- Modifikasi carcols.meta: perlu file part shaker_*.yft (belum dikirim)
- 9 tekstur bawaan game tidak ada (misalnya dari vehshare)
- Normal map masih format DirectX (kanal hijau belum dibalik untuk Godot)
- Kilap belum sama dengan shader GTA

## Belum diuji
Versi ini di HP pengguna (tangkapan layar terakhir masih versi lama),
Suara didengar telinga, kecepatan jalan di HP,
Sentuhan di HP, menutup pintu/kap/bagasi, slalom dengan belok,
keseimbangan saat ngebut, rasa berkendara oleh pengguna.

## Perbaikan terbaru
- Ban digambar menempel di lantai (dulu tenggelam 4 cm)
- Bentuk tabrakan dibuat dari bodi; penyok di titik benturan terkuat
- Asap dan tenaga turun hanya jika bagian depan terbentur; setir bisa menarik
- Penggerak roda belakang: ban belakang terlihat berputar saat selip (TCS mati) atau gas + rem tangan
- Belum diuji di HP
- copot.gd: kap/pintu/bagasi/bumper longgar lalu lepas (berfisika), lampu lepas, kaca pecah dan serpihan; ULANG memulihkan
- Penyok bervariasi tiap benturan. Roda belum bisa lepas
- Tingkat kerusakan mengikuti kecepatan (8-100 km/jam = 0-100%); menyerempet hanya gores (gores.gd)
- Perbaikan: roda tidak lagi bergeser saat menempel tembok
