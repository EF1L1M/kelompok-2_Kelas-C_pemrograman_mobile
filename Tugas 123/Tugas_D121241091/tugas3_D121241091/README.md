# Cuaca Kita: Aplikasi Cuaca Flutter (Tugas 3)

**Nama:** Andika Fauzan Sunarko · **NIM:** D121241091 · Kelompok 2 Kelas C

**Cuaca Kita** adalah aplikasi mobile Flutter yang menampilkan cuaca terkini, prakiraan 24 jam, dan prakiraan 7 hari untuk kota mana pun di dunia. Datanya diambil secara *real-time* dari **Open-Meteo REST API**, yang gratis dan tidak membutuhkan API key.

## Fitur

- **Cuaca terkini:** suhu, kondisi cuaca (bahasa Indonesia), suhu maks/min hari ini, dan waktu setempat kota tersebut.
- **Latar dinamis:** warna gradien berubah mengikuti cuaca (cerah, berawan, hujan, badai) dan siang/malam, dengan animasi transisi.
- **Prakiraan 24 jam:** daftar geser horizontal berisi jam, ikon cuaca, peluang hujan, dan suhu.
- **Prakiraan 7 hari:** label Hari ini/Besok/nama hari, peluang hujan, dan **bar rentang suhu** min-maks dibanding rentang seminggu.
- **Detail cuaca:** terasa seperti, kelembapan, angin, indeks UV (kategori WHO), curah hujan, matahari terbit dan terbenam.
- **Cari kota:** pencarian lewat Geocoding API dengan *debounce* 500 ms, ditambah 8 kota populer Indonesia (default: Makassar).
- **Penanganan status:** tampilan memuat, *pull-to-refresh*, tombol muat ulang, serta pesan error yang jelas (tanpa internet, *timeout*, server bermasalah) dengan tombol *Coba lagi*.
- **Responsif:** lebar konten dibatasi 560 px supaya tetap rapi di browser dan tablet.

## API yang Digunakan

| API | Endpoint | Data yang diambil |
| --- | --- | --- |
| Open-Meteo Forecast | `https://api.open-meteo.com/v1/forecast` | `current` (suhu, terasa seperti, kelembapan, angin, curah hujan, kode cuaca, siang/malam), `hourly` (suhu, kode cuaca, peluang hujan), `daily` (suhu maks/min, peluang hujan, matahari terbit/terbenam, indeks UV). Parameter `timezone=auto` membuat jam mengikuti zona waktu kota. |
| Open-Meteo Geocoding | `https://geocoding-api.open-meteo.com/v1/search` | Nama kota, provinsi (`admin1`), negara, latitude, dan longitude untuk fitur pencarian kota. |

Kode cuaca dari API berupa angka standar **WMO** (mis. `0` = cerah, `63` = hujan sedang, `95` = badai petir), lalu diterjemahkan ke bahasa Indonesia beserta ikonnya di `lib/utils/kondisi_cuaca.dart`.

Data cuaca disediakan oleh [Open-Meteo.com](https://open-meteo.com/) di bawah lisensi CC BY 4.0.

## Struktur Folder

```text
lib/
├── main.dart                        # Titik masuk aplikasi & tema
├── models/
│   ├── cuaca.dart                   # CuacaSaatIni, PrakiraanJam, PrakiraanHarian, DataCuaca (parsing JSON)
│   └── lokasi.dart                  # Lokasi + daftar kota populer
├── services/
│   └── cuaca_service.dart           # Satu-satunya kelas yang memanggil API (http)
├── utils/
│   ├── format.dart                  # Format tanggal, jam & angka Indonesia
│   └── kondisi_cuaca.dart           # Kode WMO -> label, ikon, warna latar
└── ui/
    ├── screens/
    │   ├── beranda_screen.dart      # Halaman utama cuaca
    │   └── cari_kota_screen.dart    # Halaman pencarian kota
    └── widgets/
        ├── kartu_kaca.dart          # Kartu efek kaca & kartu info
        ├── prakiraan_per_jam.dart   # Prakiraan 24 jam
        ├── prakiraan_harian.dart    # Prakiraan 7 hari + bar suhu
        └── tampilan_status.dart     # Tampilan memuat & error
test/
└── widget_test.dart                 # Unit test model, format, kode cuaca & widget error
```

## Cara Menjalankan

1. Masuk ke folder proyek ini, lalu buat file platform (android, web, dll.) **sekali saja**:
   ```bash
   flutter create --org com.andika --project-name cuaca_app .
   ```
   Perintah ini hanya menambahkan file yang belum ada. Folder `lib/`, `test/`, dan `AndroidManifest.xml` (yang sudah berisi izin internet) tidak akan ditimpa.
2. Unduh dependency:
   ```bash
   flutter pub get
   ```
3. Jalankan di HP Android atau Chrome:
   ```bash
   flutter run            # HP/emulator Android
   flutter run -d chrome  # browser
   ```
4. (Opsional) Jalankan unit test:
   ```bash
   flutter test
   ```

## Konsep yang Diterapkan

- **Asynchronous programming:** `Future`, `async`/`await`, `FutureBuilder`, `Timer` (debounce).
- **REST API & JSON:** `http.get`, `Uri.https` dengan query parameter, `jsonDecode`, konversi JSON ke objek Dart (factory constructor).
- **Error handling:** custom exception `CuacaException`, `TimeoutException`, `ClientException`, cek status code.
- **Pemisahan tanggung jawab:** model, service, utils, dan UI dipisah per folder.
- **Navigasi antar halaman:** `Navigator.push` yang mengembalikan nilai (kota yang dipilih).
