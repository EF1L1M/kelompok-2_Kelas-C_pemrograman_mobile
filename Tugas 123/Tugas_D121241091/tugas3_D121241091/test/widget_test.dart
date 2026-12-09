import 'package:cuaca_app/models/cuaca.dart';
import 'package:cuaca_app/models/lokasi.dart';
import 'package:cuaca_app/ui/widgets/tampilan_status.dart';
import 'package:cuaca_app/utils/format.dart';
import 'package:cuaca_app/utils/kondisi_cuaca.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Jalankan: flutter test
// Tes tidak memanggil internet; memakai contoh JSON berformat Open-Meteo.

const _lokasiUji = Lokasi(
  nama: 'Makassar',
  wilayah: 'Sulawesi Selatan',
  negara: 'Indonesia',
  latitude: -5.1477,
  longitude: 119.4327,
);

final Map<String, dynamic> _contohRespons = {
  'timezone': 'Asia/Makassar',
  'current': {
    'time': '2026-12-09T14:15',
    'temperature_2m': 31.4,
    'relative_humidity_2m': 66,
    'apparent_temperature': 35.2,
    'is_day': 1,
    'precipitation': 0.0,
    'weather_code': 2,
    'wind_speed_10m': 11.3,
  },
  'hourly': {
    'time': [
      '2026-12-09T13:00',
      '2026-12-09T14:00',
      '2026-12-09T15:00',
      '2026-12-09T16:00',
    ],
    'temperature_2m': [31.0, 31.4, 30.8, 29.9],
    'weather_code': [1, 2, 61, 63],
    'precipitation_probability': [5, 10, null, 70],
    'is_day': [1, 1, 1, 1],
  },
  'daily': {
    'time': ['2026-12-09', '2026-12-10'],
    'weather_code': [61, 3],
    'temperature_2m_max': [32.1, 31.0],
    'temperature_2m_min': [24.6, 24.9],
    'precipitation_probability_max': [80, 35],
    'sunrise': ['2026-12-09T05:41', '2026-12-10T05:41'],
    'sunset': ['2026-12-09T18:12', '2026-12-10T18:13'],
    'uv_index_max': [9.4, 7.8],
  },
};

void main() {
  group('Model DataCuaca', () {
    test('membaca cuaca saat ini dari JSON Open-Meteo', () {
      final data = DataCuaca.fromJson(_contohRespons, _lokasiUji);

      expect(data.zonaWaktu, 'Asia/Makassar');
      expect(data.saatIni.suhu, 31.4);
      expect(data.saatIni.terasaSeperti, 35.2);
      expect(data.saatIni.kelembapan, 66);
      expect(data.saatIni.kodeCuaca, 2);
      expect(data.saatIni.siang, isTrue);
    });

    test('prakiraan 24 jam dimulai dari jam sekarang & null jadi 0', () {
      final data = DataCuaca.fromJson(_contohRespons, _lokasiUji);
      final jam = data.duaPuluhEmpatJam;

      expect(jam.length, 3); // jam 13.00 dilewati karena sudah lewat
      expect(jam.first.waktu, DateTime(2026, 12, 9, 14));
      expect(jam[1].peluangHujan, 0); // nilai null di JSON
      expect(jam[2].peluangHujan, 70);
    });

    test('membaca prakiraan harian, matahari terbit & UV', () {
      final data = DataCuaca.fromJson(_contohRespons, _lokasiUji);

      expect(data.harian.length, 2);
      expect(data.hariIni!.suhuMaks, 32.1);
      expect(data.hariIni!.peluangHujan, 80);
      expect(data.hariIni!.matahariTerbit, DateTime(2026, 12, 9, 5, 41));
      expect(data.hariIni!.indeksUv, 9.4);
    });

    test('JSON kosong tidak membuat aplikasi crash', () {
      final data = DataCuaca.fromJson(const {}, _lokasiUji);
      expect(data.perJam, isEmpty);
      expect(data.harian, isEmpty);
      expect(data.hariIni, isNull);
    });
  });

  test('Lokasi dibaca dari hasil Geocoding API', () {
    final lokasi = Lokasi.fromGeocodingJson({
      'name': 'Kota Makassar',
      'latitude': -5.14861,
      'longitude': 119.43194,
      'country': 'Indonesia',
      'admin1': 'Sulawesi Selatan',
    });
    expect(lokasi.nama, 'Kota Makassar');
    expect(lokasi.keterangan, 'Sulawesi Selatan, Indonesia');
    expect(lokasi.latitude, closeTo(-5.14861, 0.00001));
  });

  test('Kode cuaca WMO diterjemahkan ke bahasa Indonesia', () {
    expect(KondisiCuaca.dariKode(0).label, 'Cerah');
    expect(KondisiCuaca.dariKode(0, siang: false).ikon, Icons.nightlight_round);
    expect(KondisiCuaca.dariKode(3).label, 'Mendung');
    expect(KondisiCuaca.dariKode(63).label, 'Hujan sedang');
    expect(KondisiCuaca.dariKode(95).label, 'Badai petir');
    expect(KondisiCuaca.dariKode(1234).label, 'Tidak diketahui');
    expect(kategoriUv(9.4), 'Sangat tinggi');
  });

  test('Format tanggal & angka Indonesia', () {
    final rabu = DateTime(2026, 12, 9, 14, 5);
    expect(namaHari(rabu), 'Rabu');
    expect(tanggalLengkap(rabu), 'Rabu, 9 Desember 2026');
    expect(jamMenit(rabu), '14.05');
    expect(labelHari(DateTime(2026, 12, 10), rabu), 'Besok');
    expect(labelHari(DateTime(2026, 12, 11), rabu), 'Jumat');
    expect(suhu(29.6), '30°');
    expect(desimal(2.36), '2,4');
  });

  testWidgets('Tampilan error menampilkan pesan & tombol coba lagi',
      (tester) async {
    var cobaLagiDitekan = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TampilanError(
            pesan: 'Tidak ada koneksi internet',
            onCobaLagi: () => cobaLagiDitekan = true,
            onGantiKota: () {},
          ),
        ),
      ),
    );

    expect(find.text('Tidak ada koneksi internet'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    expect(cobaLagiDitekan, isTrue);
  });
}
