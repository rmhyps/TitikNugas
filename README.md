# Titik Nugas

Titik Nugas adalah aplikasi Flutter direktori tempat nugas dan kafe ramah kampus yang dikurasi langsung oleh mahasiswa. Fokusnya sederhana: bantu cari tempat belajar atau kerja dengan info yang benar-benar relevan buat nugas, mulai dari ketersediaan colokan, Wi-Fi, rentang harga, jam buka, sampai jarak dari lokasi kamu sekarang.

Pengguna masuk atau mendaftar akun memakai username dan password (autentikasi JWT Bearer ke backend FastAPI + MySQL), sehingga rekomendasi spot, rating 4 aspek, dan riwayat kunjungan tersimpan permanen dan sinkron per akun.

## Fitur Utama

- **Login, Register & Manajemen Sesi**
  Daftar akun baru (nama lengkap, program studi, username, password) atau masuk dengan akun yang sudah ada. Sesi otomatis terjaga lewat JWT token tersimpan, lengkap dengan edit profil dan tombol keluar di tab Profil.
- **History Kunjungan (Sudah / Belum Dikunjungi)**
  Tombol toggle simpel **Sudah / Belum** langsung di setiap kartu Direktori dan halaman Detail Spot untuk menandai tempat yang sudah pernah didatangi, lengkap dengan filter status kunjungan dan daftar **Riwayat kunjungan** di tab Profil.
- **Direktori & Pencarian**
  Cari tempat berdasarkan nama atau alamat, lengkap dengan *pull-to-refresh* langsung dari server.
- **3 Kategori Tipe Tempat**
  Filter cepat langsung dari baris atas: **Kafe WFC**, **Khusus WFA**, dan **Perpustakaan**, ditambah filter **Buka sekarang** dan **Favorit**.
- **Filter & Pengurutan (Bottom Sheet)**
  Atur urutan berdasarkan **Terdekat (GPS)** atau **Rating tertinggi**, saring berdasarkan rentang harga (**Murah < Rp20 rb**, **Sedang Rp20-40 rb**), radius jarak (**1 km**, **3 km**, **5 km**), serta fasilitas (**Wi-Fi**, **Colokan**, **Ber-AC**, **Bebas rokok**, **Area tenang**, **Outdoor**).
- **Status Operasional Otomatis**
  Jam buka yang diisi kontributor otomatis dibaca untuk menampilkan status **Buka s.d ...**, **Buka 24 jam**, atau **Tutup**.
- **Peta Lokasi & Navigasi Google Maps**
  Saat menambah spot, kamu bisa mengarahkan pin langsung di peta OpenStreetMap (`flutter_map`). Di halaman detail tersedia pratinjau peta kecil dan tombol **Buka di Google Maps**.
- **Tambah Rekomendasi & Foto Sampul**
  Unggah foto JPG atau PNG hingga 5 MB dari **Galeri** maupun **Kamera**, lengkap dengan opsi **Kirim sebagai Anonim**.
- **Rating 4 Aspek Nugas**
  Beri nilai 1-5 bintang khusus untuk **Wi-Fi**, **Colokan**, **Kenyamanan**, dan **Harga** (1 perangkat = 1 rating per spot, bisa diperbarui kapan saja).
- **Favorit, Profil Lokal & Pelaporan Spot**
  Daftar favorit dan profil kontributor (nama & program studi) disimpan di perangkat lewat `SharedPreferences`. Tersedia juga tombol **Laporkan spot** untuk melaporkan tempat yang tutup atau datanya tidak sesuai.

## Arsitektur Singkat

Aplikasi Flutter terhubung ke backend REST API **FastAPI + MySQL 8.0** yang berjalan di Docker (di balik OpenResty & Cloudflare Tunnel):

- Default endpoint API: `https://apitn.qrisync.net`
- Endpoint utama:
  - `POST /api/v1/auth/register` & `POST /api/v1/auth/login` — pendaftaran dan login akun (JWT Bearer)
  - `GET /api/v1/auth/me` & `PATCH /api/v1/auth/profile` — cek sesi aktif dan perbarui profil akun
  - `GET /api/v1/spots` — daftar spot beserta ringkasan rating, `my_rating`, dan status kunjungan (`is_visited`, `visited_at`)
  - `POST /api/v1/spots` — tambah spot baru (`multipart/form-data`, termasuk foto sampul dan `spot_type`)
  - `DELETE /api/v1/spots/{id}` — hapus spot milik akun sendiri
  - `POST /api/v1/spots/{id}/ratings` — simpan atau perbarui rating 4 aspek
  - `POST /api/v1/spots/{id}/visit` & `DELETE /api/v1/spots/{id}/visit` — tandai atau batalkan status sudah dikunjungi
  - `GET /api/v1/history` — daftar riwayat kunjungan akun
  - `POST /api/v1/spots/{id}/reports` — kirim laporan spot

## Struktur Folder `lib/`

```text
lib/
├── main.dart                     # Entrypoint aplikasi
├── app.dart                      # Tema, navigasi floating bar, dan state utama
├── spot.dart                     # Model Spot, Price, SpotType, RatingSummary, AspectRating
├── screens/
│   ├── auth_screen.dart          # Layar masuk dan daftar akun
│   ├── directory_screen.dart     # Daftar spot, chip kategori, toggle kunjungan, dan Bottom Sheet filter
│   ├── spot_detail_screen.dart   # Detail spot, mini-map, Google Maps, rating 4 aspek, kunjungan, laporan
│   ├── add_spot_screen.dart      # Form tambah spot, kamera/galeri, sakelar anonim
│   ├── pick_location_screen.dart # Pemilih titik koordinat pada peta OpenStreetMap
│   └── profile_screen.dart       # Profil akun, riwayat kunjungan, dan logout
├── services/
│   ├── api_service.dart          # Klien HTTP REST API ke backend
│   ├── local_prefs_service.dart  # Penyimpanan lokal device_id, profil, dan favorit
│   ├── location_service.dart     # Izin GPS, koordinat perangkat, dan hitung jarak
│   └── hours_parser.dart         # Parser otomatis status buka/tutup dari jam operasional
└── widgets/
    └── ui.dart                   # Warna, SpotCover, SpotTypeBadge, FacilityTags, InfoNote
```

## Menjalankan Proyek

Pastikan Flutter dan Dart SDK (`^3.12.0`) sudah terpasang.

```bash
flutter pub get
flutter run
```

Jika ingin mengarahkan aplikasi ke URL backend lain saat development atau build, gunakan `--dart-define`:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8082
```

### Pengujian & Build APK

```bash
flutter analyze
flutter test
flutter build apk --release
```

Hasil build APK akan berada di `build/app/outputs/flutter-apk/app-release.apk`. Untuk mencoba langsung tanpa build ulang, kamu juga bisa mengunduh rilis APK terbaru di tab **Releases** repositori ini.

## Lisensi Font

Font lokal **Inter** di `assets/fonts/` digunakan sesuai lisensi SIL Open Font License ([Inter-OFL.txt](assets/fonts/Inter-OFL.txt)).
