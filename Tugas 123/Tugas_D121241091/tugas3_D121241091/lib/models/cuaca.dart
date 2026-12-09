import 'lokasi.dart';

// Helper aman untuk membaca angka dari JSON (nilai bisa null di Open-Meteo).
double _keDouble(dynamic nilai) => nilai is num ? nilai.toDouble() : 0;
int _keInt(dynamic nilai) => nilai is num ? nilai.round() : 0;
List<dynamic> _daftar(Map<String, dynamic> data, String kunci) =>
    (data[kunci] as List<dynamic>?) ?? const [];
dynamic _ambil(List<dynamic> daftar, int index) =>
    index < daftar.length ? daftar[index] : null;
DateTime? _keWaktu(dynamic nilai) =>
    nilai is String ? DateTime.tryParse(nilai) : null;

/// Kondisi cuaca saat ini.
class CuacaSaatIni {
  const CuacaSaatIni({
    required this.waktu,
    required this.suhu,
    required this.terasaSeperti,
    required this.kelembapan,
    required this.kecepatanAngin,
    required this.curahHujan,
    required this.kodeCuaca,
    required this.siang,
  });

  final DateTime waktu;
  final double suhu; // °C
  final double terasaSeperti; // °C
  final int kelembapan; // %
  final double kecepatanAngin; // km/jam
  final double curahHujan; // mm
  final int kodeCuaca; // kode WMO
  final bool siang;

  factory CuacaSaatIni.fromJson(Map<String, dynamic> json) {
    return CuacaSaatIni(
      waktu: _keWaktu(json['time']) ?? DateTime.now(),
      suhu: _keDouble(json['temperature_2m']),
      terasaSeperti: _keDouble(json['apparent_temperature']),
      kelembapan: _keInt(json['relative_humidity_2m']),
      kecepatanAngin: _keDouble(json['wind_speed_10m']),
      curahHujan: _keDouble(json['precipitation']),
      kodeCuaca: _keInt(json['weather_code']),
      siang: _keInt(json['is_day']) == 1,
    );
  }
}

/// Prakiraan untuk satu jam.
class PrakiraanJam {
  const PrakiraanJam({
    required this.waktu,
    required this.suhu,
    required this.kodeCuaca,
    required this.peluangHujan,
    required this.siang,
  });

  final DateTime waktu;
  final double suhu;
  final int kodeCuaca;
  final int peluangHujan; // %
  final bool siang;
}

/// Prakiraan untuk satu hari.
class PrakiraanHarian {
  const PrakiraanHarian({
    required this.tanggal,
    required this.kodeCuaca,
    required this.suhuMaks,
    required this.suhuMin,
    required this.peluangHujan,
    required this.indeksUv,
    this.matahariTerbit,
    this.matahariTerbenam,
  });

  final DateTime tanggal;
  final int kodeCuaca;
  final double suhuMaks;
  final double suhuMin;
  final int peluangHujan; // %
  final double indeksUv;
  final DateTime? matahariTerbit;
  final DateTime? matahariTerbenam;
}

/// Seluruh data cuaca untuk satu lokasi (hasil satu panggilan API).
class DataCuaca {
  const DataCuaca({
    required this.lokasi,
    required this.zonaWaktu,
    required this.saatIni,
    required this.perJam,
    required this.harian,
  });

  final Lokasi lokasi;
  final String zonaWaktu;
  final CuacaSaatIni saatIni;
  final List<PrakiraanJam> perJam;
  final List<PrakiraanHarian> harian;

  /// Mengubah respons JSON Open-Meteo Forecast API menjadi objek Dart.
  factory DataCuaca.fromJson(Map<String, dynamic> json, Lokasi lokasi) {
    final current = (json['current'] as Map<String, dynamic>?) ?? const {};
    final hourly = (json['hourly'] as Map<String, dynamic>?) ?? const {};
    final daily = (json['daily'] as Map<String, dynamic>?) ?? const {};

    final jamWaktu = _daftar(hourly, 'time');
    final jamSuhu = _daftar(hourly, 'temperature_2m');
    final jamKode = _daftar(hourly, 'weather_code');
    final jamHujan = _daftar(hourly, 'precipitation_probability');
    final jamSiang = _daftar(hourly, 'is_day');

    final perJam = <PrakiraanJam>[];
    for (var i = 0; i < jamWaktu.length; i++) {
      final waktu = _keWaktu(jamWaktu[i]);
      if (waktu == null) continue;
      perJam.add(
        PrakiraanJam(
          waktu: waktu,
          suhu: _keDouble(_ambil(jamSuhu, i)),
          kodeCuaca: _keInt(_ambil(jamKode, i)),
          peluangHujan: _keInt(_ambil(jamHujan, i)),
          siang: _keInt(_ambil(jamSiang, i)) == 1,
        ),
      );
    }

    final hariTanggal = _daftar(daily, 'time');
    final hariKode = _daftar(daily, 'weather_code');
    final hariMaks = _daftar(daily, 'temperature_2m_max');
    final hariMin = _daftar(daily, 'temperature_2m_min');
    final hariHujan = _daftar(daily, 'precipitation_probability_max');
    final hariUv = _daftar(daily, 'uv_index_max');
    final hariTerbit = _daftar(daily, 'sunrise');
    final hariTerbenam = _daftar(daily, 'sunset');

    final harian = <PrakiraanHarian>[];
    for (var i = 0; i < hariTanggal.length; i++) {
      final tanggal = _keWaktu(hariTanggal[i]);
      if (tanggal == null) continue;
      harian.add(
        PrakiraanHarian(
          tanggal: tanggal,
          kodeCuaca: _keInt(_ambil(hariKode, i)),
          suhuMaks: _keDouble(_ambil(hariMaks, i)),
          suhuMin: _keDouble(_ambil(hariMin, i)),
          peluangHujan: _keInt(_ambil(hariHujan, i)),
          indeksUv: _keDouble(_ambil(hariUv, i)),
          matahariTerbit: _keWaktu(_ambil(hariTerbit, i)),
          matahariTerbenam: _keWaktu(_ambil(hariTerbenam, i)),
        ),
      );
    }

    return DataCuaca(
      lokasi: lokasi,
      zonaWaktu: (json['timezone'] as String?) ?? '',
      saatIni: CuacaSaatIni.fromJson(current),
      perJam: perJam,
      harian: harian,
    );
  }

  /// Prakiraan 24 jam ke depan, mulai dari jam saat ini di lokasi tersebut.
  List<PrakiraanJam> get duaPuluhEmpatJam {
    final sekarang = saatIni.waktu;
    final awalJam =
        DateTime(sekarang.year, sekarang.month, sekarang.day, sekarang.hour);
    return perJam.where((j) => !j.waktu.isBefore(awalJam)).take(24).toList();
  }

  /// Prakiraan hari ini (null bila data harian kosong).
  PrakiraanHarian? get hariIni => harian.isEmpty ? null : harian.first;
}
