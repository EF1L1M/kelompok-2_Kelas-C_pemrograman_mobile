import 'package:flutter/material.dart';

/// Terjemahan kode cuaca WMO (dipakai Open-Meteo) menjadi label bahasa
/// Indonesia, ikon, dan warna latar.
class KondisiCuaca {
  const KondisiCuaca(this.label, this.ikon, this.gradien);

  final String label;
  final IconData ikon;
  final List<Color> gradien;

  // Warna latar per kelompok cuaca (atas -> bawah)
  static const _cerahSiang = [Color(0xFF1E7FD8), Color(0xFF5BB8F5)];
  static const _malam = [Color(0xFF0F1B33), Color(0xFF283E66)];
  static const _berawan = [Color(0xFF4F6378), Color(0xFF8297AD)];
  static const _kabut = [Color(0xFF5A6577), Color(0xFF8C96A6)];
  static const _hujan = [Color(0xFF233A4D), Color(0xFF4A6A82)];
  static const _badai = [Color(0xFF1C1F2B), Color(0xFF3B3F58)];
  static const _salju = [Color(0xFF5C7A99), Color(0xFFA9C2D9)];

  static KondisiCuaca dariKode(int kode, {bool siang = true}) {
    final latarCerah = siang ? _cerahSiang : _malam;
    switch (kode) {
      case 0:
        return KondisiCuaca(
          'Cerah',
          siang ? Icons.wb_sunny_rounded : Icons.nightlight_round,
          latarCerah,
        );
      case 1:
        return KondisiCuaca(
          'Cerah berawan',
          siang ? Icons.wb_sunny_rounded : Icons.nightlight_round,
          latarCerah,
        );
      case 2:
        return KondisiCuaca(
          'Berawan sebagian',
          siang ? Icons.wb_cloudy_rounded : Icons.nights_stay_rounded,
          siang ? _berawan : _malam,
        );
      case 3:
        return const KondisiCuaca('Mendung', Icons.cloud_rounded, _berawan);
      case 45:
      case 48:
        return const KondisiCuaca('Berkabut', Icons.blur_on_rounded, _kabut);
      case 51:
        return const KondisiCuaca('Gerimis ringan', Icons.grain_rounded, _hujan);
      case 53:
        return const KondisiCuaca('Gerimis', Icons.grain_rounded, _hujan);
      case 55:
        return const KondisiCuaca('Gerimis lebat', Icons.grain_rounded, _hujan);
      case 56:
      case 57:
        return const KondisiCuaca('Gerimis beku', Icons.grain_rounded, _salju);
      case 61:
        return const KondisiCuaca('Hujan ringan', Icons.umbrella_rounded, _hujan);
      case 63:
        return const KondisiCuaca('Hujan sedang', Icons.umbrella_rounded, _hujan);
      case 65:
        return const KondisiCuaca('Hujan lebat', Icons.umbrella_rounded, _hujan);
      case 66:
      case 67:
        return const KondisiCuaca('Hujan beku', Icons.umbrella_rounded, _salju);
      case 71:
      case 73:
      case 75:
      case 77:
        return const KondisiCuaca('Salju', Icons.ac_unit_rounded, _salju);
      case 80:
        return const KondisiCuaca(
            'Hujan lokal ringan', Icons.umbrella_rounded, _hujan);
      case 81:
        return const KondisiCuaca(
            'Hujan lokal sedang', Icons.umbrella_rounded, _hujan);
      case 82:
        return const KondisiCuaca(
            'Hujan lokal sangat lebat', Icons.umbrella_rounded, _badai);
      case 85:
      case 86:
        return const KondisiCuaca('Hujan salju', Icons.ac_unit_rounded, _salju);
      case 95:
        return const KondisiCuaca(
            'Badai petir', Icons.thunderstorm_rounded, _badai);
      case 96:
      case 99:
        return const KondisiCuaca(
            'Badai petir & hujan es', Icons.thunderstorm_rounded, _badai);
      default:
        return const KondisiCuaca(
            'Tidak diketahui', Icons.help_outline_rounded, _berawan);
    }
  }
}

/// Kategori indeks UV (standar WHO).
String kategoriUv(double uv) {
  if (uv < 3) return 'Rendah';
  if (uv < 6) return 'Sedang';
  if (uv < 8) return 'Tinggi';
  if (uv < 11) return 'Sangat tinggi';
  return 'Ekstrem';
}
