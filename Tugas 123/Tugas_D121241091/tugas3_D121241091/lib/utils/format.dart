// Format tanggal & angka berbahasa Indonesia tanpa paket tambahan.

const List<String> _namaHari = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

const List<String> _namaBulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String _duaDigit(int angka) => angka.toString().padLeft(2, '0');

/// Contoh: "Rabu"
String namaHari(DateTime waktu) => _namaHari[waktu.weekday - 1];

/// Contoh: "Rabu, 9 Desember 2026"
String tanggalLengkap(DateTime waktu) =>
    '${namaHari(waktu)}, ${waktu.day} ${_namaBulan[waktu.month - 1]} ${waktu.year}';

/// Contoh: "14.00" (format jam Indonesia memakai titik)
String jamMenit(DateTime waktu) =>
    '${_duaDigit(waktu.hour)}.${_duaDigit(waktu.minute)}';

/// "Hari ini", "Besok", atau nama hari, relatif terhadap [acuan].
String labelHari(DateTime tanggal, DateTime acuan) {
  // Pakai UTC agar selisih hari tidak meleset di zona waktu yang memakai DST
  final a = DateTime.utc(acuan.year, acuan.month, acuan.day);
  final t = DateTime.utc(tanggal.year, tanggal.month, tanggal.day);
  final selisih = t.difference(a).inDays;
  if (selisih == 0) return 'Hari ini';
  if (selisih == 1) return 'Besok';
  return namaHari(tanggal);
}

/// Contoh: 29.4 -> "29°"
String suhu(double nilai) => '${nilai.round()}°';

/// Contoh: 12.34 -> "12,3" (koma desimal Indonesia)
String desimal(double nilai, {int digit = 1}) =>
    nilai.toStringAsFixed(digit).replaceAll('.', ',');
