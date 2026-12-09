// =============================================================================
// Tugas 2 - Studi Kasus 1: Student Grade Tracker
// Nama : Andika Fauzan Sunarko
// NIM  : D121241091
//
// Program menghitung grade dan status kelulusan setiap mahasiswa, lalu
// menampilkan ringkasan kelas (jumlah lulus, rata-rata, nilai tertinggi &
// terendah, serta sebaran grade).
//
// Jalankan: dart run tugas2_student_grade_tracker.dart
// =============================================================================

// Syarat kelulusan
const double batasNilaiLulus = 60;
const int batasKehadiran = 75; // dalam persen

// Enum grade beserta rentang nilainya
enum Grade {
  a('A', 85),
  b('B', 75),
  c('C', 65),
  d('D', 50),
  e('E', 0);

  const Grade(this.huruf, this.nilaiMinimal);

  final String huruf;
  final double nilaiMinimal;

  // Mencari grade pertama yang nilai minimalnya terpenuhi
  static Grade dariNilai(double nilai) {
    for (final grade in Grade.values) {
      if (nilai >= grade.nilaiMinimal) return grade;
    }
    return Grade.e;
  }
}

class Mahasiswa {
  final String nama;
  final double nilai;
  final int kehadiran;

  const Mahasiswa(this.nama, this.nilai, this.kehadiran);

  Grade get grade => Grade.dariNilai(nilai);

  bool get nilaiCukup => nilai >= batasNilaiLulus;
  bool get hadirCukup => kehadiran >= batasKehadiran;
  bool get lulus => nilaiCukup && hadirCukup;

  // Alasan tidak lulus (kosong bila lulus)
  String get alasan {
    if (lulus) return '';
    if (!nilaiCukup && !hadirCukup) return 'nilai & kehadiran kurang';
    if (!nilaiCukup) {
      return 'nilai di bawah ${batasNilaiLulus.toStringAsFixed(0)}';
    }
    return 'kehadiran di bawah $batasKehadiran%';
  }

  String get status => lulus ? 'LULUS' : 'TIDAK LULUS ($alasan)';
}

void cetakGaris([String karakter = '-']) => print(karakter * 64);

void main() {
  const kelas = <Mahasiswa>[
    Mahasiswa('Ahmad Fauzi', 92.5, 96),
    Mahasiswa('Putri Lestari', 78.0, 88),
    Mahasiswa('Dimas Saputra', 66.5, 70),
    Mahasiswa('Intan Permata', 59.0, 90),
    Mahasiswa('Yusuf Hidayat', 81.0, 100),
    Mahasiswa('Rahma Aulia', 42.0, 60),
  ];

  cetakGaris('=');
  print('            STUDENT GRADE TRACKER - KELAS PEMROGRAMAN MOBILE');
  cetakGaris('=');
  print('${'No'.padRight(4)}${'Nama'.padRight(16)}${'Nilai'.padLeft(6)}'
      '${'Hadir'.padLeft(7)}  Grade  Status');
  cetakGaris();

  for (var i = 0; i < kelas.length; i++) {
    final m = kelas[i];
    print('${'${i + 1}.'.padRight(4)}${m.nama.padRight(16)}'
        '${m.nilai.toStringAsFixed(1).padLeft(6)}'
        '${'${m.kehadiran}%'.padLeft(7)}  '
        '${m.grade.huruf.padRight(7)}${m.status}');
  }

  // ---------------- Ringkasan kelas ----------------
  final jumlahLulus = kelas.where((m) => m.lulus).length;
  final totalNilai = kelas.fold<double>(0, (total, m) => total + m.nilai);
  final rataRata = totalNilai / kelas.length;

  var tertinggi = kelas.first;
  var terendah = kelas.first;
  for (final m in kelas) {
    if (m.nilai > tertinggi.nilai) tertinggi = m;
    if (m.nilai < terendah.nilai) terendah = m;
  }

  cetakGaris();
  print('RINGKASAN KELAS');
  print('Jumlah mahasiswa : ${kelas.length}');
  print('Lulus            : $jumlahLulus');
  print('Tidak lulus      : ${kelas.length - jumlahLulus}');
  print('Rata-rata nilai  : ${rataRata.toStringAsFixed(2)}');
  print('Nilai tertinggi  : ${tertinggi.nilai.toStringAsFixed(1)} '
      '(${tertinggi.nama})');
  print('Nilai terendah   : ${terendah.nilai.toStringAsFixed(1)} '
      '(${terendah.nama})');

  print('Sebaran grade    :');
  for (final grade in Grade.values) {
    final jumlah = kelas.where((m) => m.grade == grade).length;
    print('  ${grade.huruf} : ${'#' * jumlah} ($jumlah)');
  }
  cetakGaris('=');
}
