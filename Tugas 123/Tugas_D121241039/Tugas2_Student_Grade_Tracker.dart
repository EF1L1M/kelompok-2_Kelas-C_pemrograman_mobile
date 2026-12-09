// Studi Kasus 1 - Student Grade Tracker

// Batas standar kelulusan
const double kMinNilaiLulus = 60.0;
const int kMinKehadiran = 75;

// Model data mahasiswa agar lebih terstruktur
class Mahasiswa {
  final String nama;
  final double nilai;
  final int kehadiran;

  Mahasiswa({
    required this.nama,
    required this.nilai,
    required this.kehadiran,
  });

  // Mengonversi nilai angka ke huruf
  String get grade {
    if (nilai >= 85) return 'A';
    if (nilai >= 75) return 'B';
    if (nilai >= 65) return 'C';
    if (nilai >= 50) return 'D';
    return 'E';
  }

  // Mengecek status kelulusan beserta alasannya
  String get statusKelulusan {
    final bool nilaiCukup = nilai >= kMinNilaiLulus;
    final bool hadirCukup = kehadiran >= kMinKehadiran;

    if (nilaiCukup && hadirCukup) {
      return 'LULUS';
    } else if (!nilaiCukup && !hadirCukup) {
      return 'TIDAK LULUS (Nilai & kehadiran tidak memenuhi syarat)';
    } else if (!nilaiCukup) {
      return 'TIDAK LULUS (Nilai di bawah batas minimal)';
    } else {
      return 'TIDAK LULUS (Kehadiran di bawah batas minimal)';
    }
  }
}

void main() {
  // Daftar data mahasiswa (nama dan angka dibuat berbeda sebagai sampel)
  final List<Mahasiswa> dataKelas = [
    Mahasiswa(nama: 'Fajar Pratama', nilai: 89.0, kehadiran: 92),
    Mahasiswa(nama: 'Nadia Putri', nilai: 76.5, kehadiran: 85),
    Mahasiswa(nama: 'Rizky Ramadhan', nilai: 58.0, kehadiran: 88),
    Mahasiswa(nama: 'Siti Aisyah', nilai: 84.0, kehadiran: 65),
    Mahasiswa(nama: 'Bagas Saputra', nilai: 48.5, kehadiran: 55),
  ];

  int totalLulus = 0;
  int totalTidakLulus = 0;
  double akumulasiNilai = 0.0;

  print('===============================================');
  print('          LAPORAN STUDENT GRADE TRACKER        ');
  print('===============================================');

  for (int i = 0; i < dataKelas.length; i++) {
    final mhs = dataKelas[i];
    final status = mhs.statusKelulusan;

    akumulasiNilai += mhs.nilai;
    if (status == 'LULUS') {
      totalLulus++;
    } else {
      totalTidakLulus++;
    }

    print('${i + 1}. Nama      : ${mhs.nama}');
    print('   Nilai     : ${mhs.nilai.toStringAsFixed(1)} (Grade: ${mhs.grade})');
    print('   Kehadiran : ${mhs.kehadiran}%');
    print('   Status    : $status');
    print('-----------------------------------------------');
  }

  final double rataRataKelas = akumulasiNilai / dataKelas.length;

  print('RINGKASAN EVALUASI:');
  print('- Total Mahasiswa : ${dataKelas.length}');
  print('- Lulus           : $totalLulus');
  print('- Tidak Lulus     : $totalTidakLulus');
  print('- Rata-rata Nilai : ${rataRataKelas.toStringAsFixed(2)}');
  print('===============================================');
}