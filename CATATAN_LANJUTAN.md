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

## 28 Desember 2026: anti tembus dan sentuhan pas
- Ban hanya bergerak naik-turun (dulu tertinggal saat melaju dan menembus spatbor)
- Bodi terangkat otomatis supaya spatbor tidak masuk ban (maks 22 cm saat belok/rem keras); miring bodi dikurangi
- Bentuk tabrakan dipotong jadi beberapa bagian dan ikut miring; kerucut dan puing mengikuti bentuk aslinya
- Kamera tidak menembus tembok/benda diam
- Uji: uji/c.gd (tembus ban), uji/g.gd (jarak ke tembok: -0,3 sampai -1,2 cm). Jalankan dengan --fixed-fps 60
- Sisa: 6 titik masih menyentuh ban sesaat saat rem keras; pintu/kap terbuka dan bagian penyok vs interior belum diperiksa; belum diuji di HP

## 28 Desember 2026 (lanjutan)
- Suspensi: rest_length 0.19, stiffness 50, redaman 3.6/4.3 (mobil 4 cm lebih tinggi)
- uji/c.gd: 0 titik tembus di semua skenario; angkat bodi maks 15 cm (sesaat), diam 0 cm
- uji/h.gd: pintu/kap/bagasi terbuka tidak memotong bodi
- Penyok dilihat dari tangkapan layar: interior tidak terlihat menembus (bukan uji angka)
- Belum: uji di HP; asap terlihat seperti bola hitam di tangkapan layar komputer (cek di HP)

## 28 Desember 2026: tampilan (visual.gd, baru)
- Pantulan lingkungan (ReflectionProbe, direkam ulang tiap 6 m)
- Pernis cat: lapisan kedua (next_pass), karena clearcoat bawaan tidak tampak di Compatibility; renderer tidak diganti
- Peta normal dibalik kanal hijaunya saat dimuat
- Lampu depan (tombol lampu di menu / L), rem, mundur, belakang; bayangan lembut di kolong; asap lebih terang
- Sudah dilihat lewat tangkapan layar: pernis, lampu depan. Lampu mundur belum dicek mata. Belum diuji di HP (kecepatan!)
- Tekstur belum ada: dod_challengerhellcat_15_symbols_embossed_nrml, roughness_fine_cloudao_nrml, blank_normal,
  vehicle_generic_glasswindows2, vehicle_generic_smallspecmap, black, dinghyblack (kemungkinan ada di vehshare.ytd)

## 28 Desember 2026: fisika baru
- roda.gd (baru): suspensi raycast + ban slip gabungan; VehicleWheel3D tidak dipakai lagi
- Mesin torsi V8, 6 gigi otomatis, TCS/ABS berdasarkan slip, gardan selip terbatas, batang anti-guling, bobot 57% depan
- uji/p.gd: 0-100 6,2 dtk; 100-0 38 m; 186 km/j di ujung lintasan; belok 0,81 g
- Angka dorong/gigi lama di bagian atas catatan sudah tidak berlaku
- Kurang: guling bodi kecil (~1 derajat); uji/z.gd zona Tabrakan (gas penuh) mobil bisa terbalik; setelan belum dirasakan di HP

## 28 Desember 2026: kamera dan cahaya (tahap 1 dari 2)
- kamera.gd (baru): tertinggal saat gas/rem, FOV 55-72, mengintip ke tikungan, miring, getar saat ngebut/benturan
- sinema.gd (baru): vinyet. main.gd: AgX, glow, kontras, kabut tipis, matahari sore, bayangan 70 m, MSAA 2x
- Diuji: tangkapan layar Godot 4.8 (Compatibility, komputer), tanpa error. Kabut dikurangi sesudah foto (belum dilihat). Getar, miring, tikungan belum dicek mata. uji/ lain tidak dijalankan ulang
- Belum diuji di HP (cek FPS: MSAA, glow)
- Tahap 2 (tunggu persetujuan): cat metalik berflake, kaca, ban, velg

## 28 Desember 2026: mobil lebih nyata (tahap 2)
- bahan.gd (baru): serpihan cat metalik (triplanar), ban karet kusam, velg dan piringan rem logam. main.gd: kaca lebih tipis, cat Metalik 0.75/0.3
- Model asli tidak diubah. Diuji: foto Godot 4.8 di komputer, tanpa error. Warna velg disetel sekali lagi sesudah foto banding. Belum diuji di HP
- Belum: pelat nomor masih polos, tekstur vehshare belum ada, warna lain dan kerusakan belum dicek mata dengan bahan baru

## 28 Desember 2026: tahap 3
- Pelat "B 1970 UJI" (bahan.gd, ikut lepas bersama bagiannya), lampu depan menyala redup saat lampu mati, speedometer/layar menyala, cahaya kabin (kamera sopir)
- Bintik di kabin hilang: peta normal sekarang dibuatkan mipmap (visual.gd). Waktu muat bisa sedikit lebih lama
- Diuji: foto Godot 4.8 di komputer, tanpa error. Cahaya kabin disetel sesudah foto. Belum diuji di HP

## 28 Desember 2026: tahap 4 (pantulan)
- visual.gd: pernis juga di kaca dan lensa, pantulan sedikit lebih kuat, pernis tidak menerima bayangan (mencegah bercak)
- gaya.gd: langit diberi garis cakrawala terang dan matahari supaya terpantul di cat
- Diuji: foto Godot 4.8 di komputer, tanpa error. Peningkatan kecil. Belum diuji di HP (tahap 1-4)
- Pilihan berikutnya: tekstur dari vehshare.ytd (perlu dikirim), atau coba renderer Mobile (perlu persetujuan)

## 28 Desember 2026: tekstur vehshare (tahap 5)
- tekstur/ (baru): plate01, plate01_n, plate_font, plate_font_n, symbols_embossed_nrml, cloudao_nrml. peta/carbon_mesh_shader_spec.png (terpakai otomatis sebagai kekasaran; jika peta/ dibuat ulang, salin lagi)
- Pelat memakai latar dan huruf asli tekstur (ganti TULISAN di bahan.gd)
- Sengaja tidak dipakai: smallspecmap (rata, membuat kusam), glasswindows2 (sama dengan setelan sekarang), glassdirt, tyrewall_dirt, genericmud_car (hanya kotoran)
- Diuji: foto Godot 4.8 di komputer, tanpa error. Belum diuji di HP

## 28 Desember 2026: mobil kotor (tahap 6)
- Tombol "kotor" di menu (K): lumpur bodi bawah, debu ban dan kaca (bahan.gd, tekstur genericmud_car, tyrewall_dirt, glassdirt)
- Kaca memakai glasswindows2 (sedikit lebih gelap; main.gd)
- Diuji: Godot 4.8 di komputer (foto, ganti model/warna/ulang). Belum diuji di HP; cek FPS saat kotor
