# Pulih

Aplikasi Android untuk pelaporan dan pemulihan lahan bekas tambang.
Spesifikasi produk: PRD Pulih INDONERIS 2026 (dokumen terpisah).

## Progres bertahap

| Tahap | Status |
|---|---|
| R1 — Laporan offline | Implementasi form, GPS, 1–3 foto, anonim, UUID, SQLite, daftar lokal |
| R2 — Sinkronisasi | API push/pull, antrean teks/foto, retry otomatis; uji Flutter–API lolos |
| R3 — Peta risiko | OpenStreetMap, pin risiko, detail foto, cache pin/foto; uji emulator lolos |
| R4 — Verifikasi admin | Login, token aman, akses server, keputusan offline + catatan, konflik; uji emulator berlangsung |
| R5 — Linimasa pemulihan | Aktivitas offline, foto sebelum/sesudah, urutan tanggal, penandaan dipulihkan; persistensi emulator lolos |
| R6 — Dasbor dampak | Hitung data sinkron, waktu pembaruan, offline; 8 tes Flutter lolos, uji emulator berlangsung |

R1 menyimpan foto ke direktori dokumen aplikasi sebelum transaksi SQLite.
Kegagalan penyimpanan tidak menutup form. Koordinat wajib tersedia;
koordinat lama/kurang akurat dapat dipakai setelah konfirmasi.
Server menyimpan pilihan anonim. Kontak opsional (hanya bila tidak anonim)
dikirim lewat API admin saja, tidak pernah lewat pull publik. Warga tidak perlu akun.
Draft yang belum disimpan belum tahan aplikasi ditutup paksa.

## Jalankan

```powershell
flutter pub get
flutter run -d emulator-5554
```

Target saat ini Android, bukan web/Windows/iOS.

## Data demo

Data contoh **tidak** dimuat otomatis. Build tanpa flag hanya berisi data nyata.
Untuk keperluan demo/juri, seed backend sekali lalu jalankan app dengan flag:

```powershell
cd backend
php artisan db:seed --class=DemoDataSeeder

cd ..
flutter run -d emulator-5554 --dart-define=DEMO_HISTORY=true
```

`php artisan migrate` tidak lagi ikut menyisipkan laporan demo. Jika perangkat
lama masih menyimpan data demo, bersihkan data aplikasi atau pasang ulang
sebelum dipakai untuk data nyata.

## Rilis Android

Application ID: `id.pulih.app`. Buat keystore sekali saja, lalu simpan file dan
kata sandinya di tempat aman:

```powershell
keytool -genkey -v -keystore android/app/pulih-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias pulih
```

Salin `android/key.properties.example` menjadi `android/key.properties` dan isi
nilainya. `storeFile` relatif terhadap folder `android/app/`.

```powershell
flutter build appbundle --release --dart-define=API_URL=https://api.domain-anda.id/api
```

Gunakan `flutter build apk --release` bila membutuhkan APK langsung. Build
release tanpa `android/key.properties` akan gagal dengan pesan yang jelas dan
tidak lagi memakai debug key. `key.properties`, `*.jks`, dan `*.keystore` sudah
diabaikan git.

## Uji

```powershell
flutter analyze
flutter test
flutter test integration_test/report_store_test.dart -d emulator-5554
```

## API R2

Backend berada di `backend/`. `.env.example` memakai SQLite, jadi bisa dicoba
tanpa MySQL. Lingkungan lokal tim memakai MySQL `pulih_api`; atur `DB_*` dalam
`backend/.env` sesuai server Anda; jangan gunakan akun root tanpa kata sandi
untuk produksi. Pengujian backend terisolasi memakai SQLite.

Pertama kali saja (folder `backend` belum punya `vendor` dan `.env`).
`--force` juga membuat file SQLite bila belum ada:

```powershell
cd backend
composer install
copy .env.example .env
php artisan key:generate
php artisan migrate --force
```

Menjalankan server:

```powershell
cd backend
php artisan migrate
php artisan serve --host=127.0.0.1 --port=8000
```

Dari root proyek, terminal lain:

```powershell
flutter run -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:8000/api
flutter test integration_test/report_store_test.dart -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:8000/api
```

HTTP hanya diizinkan untuk host lokal pada build debug. Produksi wajib HTTPS.
Sinkron berjalan saat aplikasi aktif, perubahan koneksi, dan retry tiap 30 detik.
Android juga menjadwalkan sinkron latar belakang tiap 15 menit saat ada jaringan
(WorkManager); jadwal dapat tertunda oleh penghemat baterai sistem.
Upload foto yang terputus diulang per file, bukan dilanjutkan per byte.
UUID foto/laporan mencegah duplikasi. File lokal tidak dihapus setelah upload.
Kunci rahasia per laporan disimpan lokal; server hanya menyimpan hash-nya.
Pull publik hanya memuat detail laporan terverifikasi; lainnya berupa tombstone.
Foto publik hanya dapat diunduh selama laporan terverifikasi dan tidak dihapus.
Foto hasil sinkron disimpan lokal untuk detail offline. Laporan menunggu hanya
ditambahkan ke peta dari daftar milik perangkat sendiri; laporan ditolak tidak tampil.
Tombstone menghilangkan pin, tetapi salinan laporan/foto sendiri tidak dihapus.
Konflik teks memakai waktu perubahan klien (jam HP yang maju dipotong ke jam
server); status selalu berasal dari server. Laporan yang ditolak server tetap di
antrean tanpa menghentikan laporan lain.

Uji backend:

```powershell
cd backend
php artisan test --compact --filter=SyncTest
```

## Deploy backend

Salin `backend/.env.production.example` menjadi `backend/.env`, isi kredensial,
lalu:

```powershell
cd backend
php artisan key:generate
php artisan migrate --force
php artisan optimize
```

Wajib untuk produksi:

- `APP_ENV=production`, `APP_DEBUG=false`, `APP_URL=https://...`
- `DB_USERNAME`/`DB_PASSWORD` khusus aplikasi, bukan root
- HTTPS diakhiri reverse proxy dan port 80 dialihkan ke 443
- `TRUSTED_PROXIES` diisi IP reverse proxy (default `127.0.0.1,::1`)
- cadangkan database dan `storage/app/private` (foto laporan)

Dengan `APP_ENV=production`, request HTTP biasa ke API ditolak `400` kecuali
`/up`. Reverse proxy harus meneruskan `X-Forwarded-Proto`. Setelah mengubah
`.env`, jalankan `php artisan optimize:clear` lalu `php artisan optimize`.

## Admin R4

Buat akun dari terminal backend (kata sandi diminta tersembunyi, minimal 12 karakter):

```powershell
cd backend
php artisan migrate
php artisan pulih:create-admin admin@desa.id
php artisan test --compact --filter=AdminTest
```

Tidak ada akun/kata sandi bawaan. Pada aplikasi, ketuk ikon admin di kanan atas.
Login pertama harus online. Sesi disimpan melalui `flutter_secure_storage`;
server menyimpan hash token, memeriksa peran setiap permintaan, kedaluwarsa 7 hari.
Daftar dan foto yang sudah diambil dapat ditinjau offline dari sesi tersimpan.
Keputusan offline disimpan ke SQLite tanpa mengubah status publik.
Buka layar admin saat koneksi tersedia untuk sinkron; retry setiap 30 detik.
Keputusan memakai UUID supaya retry tidak menggandakan tindakan.
Jika admin lain sudah memutuskan, antrean diberi pesan konflik, bukan menimpa.
Keluar mencabut token server dan membersihkan cache admin; perlu online,
antrean harus diselesaikan/dibatalkan dahulu. Backup Android dinonaktifkan.

Uji manual R4: masuk, baca foto, putuskan offline, buka ulang, sambungkan,
pastikan status/catatan terlihat pada detail laporan pelapor setelah sinkron.

## Pemulihan R5

Pada laporan terverifikasi di layar admin, pilih **Tambah pemulihan**.
Isi jenis, jumlah, tanggal, catatan, foto sebelum dan sesudah (kamera/galeri).
Aktivitas dan salinan foto disimpan lokal sebelum dikirim; UUID mencegah
duplikasi saat retry. Aktivitas gagal validasi ditandai pada antrean.
Admin dapat memilih **Tandai dipulihkan** setelah memeriksa kondisi lokasi.
Status pemulihan terpisah dari status verifikasi.

Detail laporan/pin menampilkan linimasa menurut tanggal dan dua foto berdampingan.
Data/foto hasil sinkron tersedia offline. Keluar admin diblokir selama antrean
pemulihan belum diselesaikan/dibatalkan; foto unggahan lokal tidak dihapus otomatis.
Draft aktivitas yang belum disimpan belum tahan proses Android dimatikan saat kamera.

Uji manual R5: catat penanaman 200 bibit offline, buka ulang aplikasi,
sinkron di layar admin, periksa linimasa dari peta, matikan internet dan bandingkan foto.

Uji integrasi memakai database sementara: persistensi setelah koneksi dibuka
ulang, UUID, status pending, foto permanen, rollback saat foto gagal dibaca.

Uji perangkat yang masih wajib:
1. Aktifkan mode pesawat; biarkan GPS aktif. Buat laporan dengan foto.
2. Pastikan laporan tampil pending. Paksa tutup, buka ulang; laporan tetap ada.
3. Uji izin lokasi ditolak, GPS lambat, koordinat lama, kamera/galeri gagal.
4. Ukur waktu pelaporan kurang dari dua menit pada perangkat nyata.
5. Buka Peta risiko, ketuk pin; cocokkan foto, kategori, tingkat bahaya.
6. Matikan internet, buka ulang peta; pin/detail tersimpan tetap ada walau ubin kosong.

## Dampak R6

Menu **Dampak** menghitung laporan terverifikasi, lokasi dipulihkan, dan jumlah
bibit dari aktivitas penanaman pada data publik SQLite hasil sinkron.
Laporan menunggu/ditolak/terhapus dan aktivitas dalam antrean belum dihitung.
UUID laporan/aktivitas mencegah penghitungan ganda. Tidak memerlukan endpoint baru.
Waktu pembaruan mengikuti `last_pull_at`; tanpa koneksi angka tetap memakai data
terakhir, bukan klaim data langsung server. Tarik layar atau ketuk **Perbarui data**.

Uji manual: verifikasi laporan, tambah penanaman 200 bibit, tandai dipulihkan,
sinkron, buka Dampak. Cocokkan angka dengan daftar laporan dan linimasa.
Ulang offline dan setelah laporan dihapus server; hasil harus mengikuti sinkron terakhir.

## Lisensi

Ikon: Material Icons (Apache 2.0), melalui Flutter.
Peta: © OpenStreetMap contributors, https://www.openstreetmap.org/copyright (ODbL).
Dependensi: lihat `pubspec.yaml`, lisensi tersedia pada masing-masing paket
dan halaman lisensi bawaan Flutter. Foto berasal dari pengguna, bukan aset demo.
