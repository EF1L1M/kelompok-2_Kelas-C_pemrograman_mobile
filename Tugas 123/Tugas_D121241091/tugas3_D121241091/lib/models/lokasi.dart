/// Lokasi (kota) yang cuacanya ditampilkan.
class Lokasi {
  const Lokasi({
    required this.nama,
    required this.latitude,
    required this.longitude,
    this.wilayah = '',
    this.negara = '',
  });

  final String nama;
  final String wilayah; // provinsi / negara bagian
  final String negara;
  final double latitude;
  final double longitude;

  /// Membuat Lokasi dari satu hasil Open-Meteo Geocoding API.
  factory Lokasi.fromGeocodingJson(Map<String, dynamic> json) {
    return Lokasi(
      nama: (json['name'] as String?) ?? 'Tanpa nama',
      wilayah: (json['admin1'] as String?) ?? '',
      negara: (json['country'] as String?) ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
    );
  }

  /// Contoh: "Sulawesi Selatan, Indonesia"
  String get keterangan =>
      [wilayah, negara].where((teks) => teks.isNotEmpty).join(', ');
}

/// Kota yang langsung tersedia tanpa perlu mencari (Makassar sebagai default).
const List<Lokasi> kotaPopuler = [
  Lokasi(
    nama: 'Makassar',
    wilayah: 'Sulawesi Selatan',
    negara: 'Indonesia',
    latitude: -5.1477,
    longitude: 119.4327,
  ),
  Lokasi(
    nama: 'Jakarta',
    wilayah: 'DKI Jakarta',
    negara: 'Indonesia',
    latitude: -6.2088,
    longitude: 106.8456,
  ),
  Lokasi(
    nama: 'Bandung',
    wilayah: 'Jawa Barat',
    negara: 'Indonesia',
    latitude: -6.9175,
    longitude: 107.6191,
  ),
  Lokasi(
    nama: 'Yogyakarta',
    wilayah: 'DI Yogyakarta',
    negara: 'Indonesia',
    latitude: -7.7956,
    longitude: 110.3695,
  ),
  Lokasi(
    nama: 'Surabaya',
    wilayah: 'Jawa Timur',
    negara: 'Indonesia',
    latitude: -7.2575,
    longitude: 112.7521,
  ),
  Lokasi(
    nama: 'Denpasar',
    wilayah: 'Bali',
    negara: 'Indonesia',
    latitude: -8.6705,
    longitude: 115.2126,
  ),
  Lokasi(
    nama: 'Manado',
    wilayah: 'Sulawesi Utara',
    negara: 'Indonesia',
    latitude: 1.4748,
    longitude: 124.8421,
  ),
  Lokasi(
    nama: 'Medan',
    wilayah: 'Sumatera Utara',
    negara: 'Indonesia',
    latitude: 3.5952,
    longitude: 98.6722,
  ),
];
