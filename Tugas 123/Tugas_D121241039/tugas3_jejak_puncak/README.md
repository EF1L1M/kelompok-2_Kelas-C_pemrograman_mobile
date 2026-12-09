# Jejak Puncak — Info & Cuaca Puncak Gunung

Aplikasi mobile berbasis **Flutter** yang menyajikan profil gunung-gunung terkenal di seluruh provinsi di Indonesia sekaligus memantau kondisi cuaca terkini dan elevasi puncaknya secara *real-time*.

Aplikasi ini mengintegrasikan beberapa sumber **Public REST API** secara paralel untuk menggabungkan data ensiklopedia, fotografi alam, serta meteorologi pegunungan.

---

## Fitur Utama

* **Integrasi Multi-API Secara Paralel:** Mengambil foto dan deskripsi dari Wikipedia REST API sekaligus data ketinggian (`mdpl`), suhu puncak (`°C`), dan kecepatan angin (`km/jam`) dari Open-Meteo API dalam satu waktu menggunakan `Future.wait`.
* **Fallback Gambar Otomatis (Wikipedia EN & Wikimedia Commons):** Jika artikel Wikipedia Bahasa Indonesia tidak menyediakan foto sampul, sistem otomatis mencari gambar alternatif ke Wikipedia Bahasa Inggris dan **Wikimedia Commons API** (mendukung CORS untuk Flutter Web maupun Mobile).
* **Pencarian Dinamis 40+ Gunung Se-Indonesia:** Halaman utama menampilkan 6 gunung unggulan agar pemuatan awal tetap ringan, sementara lebih dari 40 gunung representatif dari seluruh provinsi di Indonesia (Aceh hingga Papua) dapat dicari secara dinamis berdasarkan nama gunung maupun provinsinya dengan mekanisme *debounce* dan *in-memory caching*.
* **Halaman Detail Gunung:** Setiap kartu gunung dapat diklik untuk membuka halaman detail penuh dengan animasi transisi *Hero*, statistik cuaca puncak, dan deskripsi lengkap tanpa terpotong.
* **Manajemen State Asinkron:** Dilengkapi indikator pemuatan (*loading*), penanganan kesalahan jaringan/*timeout*, serta fitur muat ulang (*refresh* & *pull-to-refresh*).
* **Antarmuka Material 3:** Menggunakan desain kartu berdimensi dengan tema gelap bernuansa alam (*dark green outdoor theme*).

---

## API yang Digunakan

1. **Wikipedia REST API (Bahasa Indonesia & Inggris)**
   * **Endpoint:** `https://id.wikipedia.org/api/rest_v1/page/summary/{judul_artikel}`
   * **Data yang diambil:** Judul artikel (`title`), ringkasan deskripsi gunung (`extract`), dan URL foto sampul (`thumbnail.source`).
2. **Wikimedia Commons API (Fallback Gambar)**
   * **Endpoint:** `https://commons.wikimedia.org/w/api.php?action=query&generator=search...`
   * **Data yang diambil:** URL foto bitmap (`thumburl` / `url`) sebagai cadangan otomatis ketika infobox Wikipedia tidak memiliki foto.
3. **Open-Meteo Weather & Elevation API**
   * **Endpoint:** `https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current_weather=true`
   * **Data yang diambil:** Ketinggian elevasi koordinat dalam meter di atas permukaan laut (`elevation`), suhu puncak terkini (`current_weather.temperature`), dan kecepatan angin (`current_weather.windspeed`).

*(Seluruh API bersifat publik, gratis, dan tidak memerlukan API Key).*

---

## Arsitektur & Struktur Folder

Proyek ini menerapkan pemisahan tanggung jawab (*Separation of Concerns*) antara model data, layanan jaringan, dan antarmuka pengguna:

```text
lib/
├── models/
│   └── gunung.dart                  # Model data Gunung & factory constructor penggabung JSON
├── services/
│   └── gunung_service.dart          # Layanan HTTP paralel, batching, caching, & fallback API
├── ui/
│   └── screens/
│       ├── gunung_screen.dart         # Halaman utama (pencarian dinamis, daftar unggulan, kartu gunung)
│       └── gunung_detail_screen.dart  # Halaman detail penuh gunung & statistik cuaca puncak
└── main.dart                        # Entry point aplikasi & konfigurasi tema Material 3