import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/cuaca.dart';
import '../models/lokasi.dart';

/// Error dengan pesan yang siap ditampilkan ke pengguna.
class CuacaException implements Exception {
  const CuacaException(this.pesan);

  final String pesan;

  @override
  String toString() => pesan;
}

/// Satu-satunya kelas yang memanggil API. Memakai dua endpoint Open-Meteo
/// (gratis, tanpa API key):
/// 1. Forecast API  : https://api.open-meteo.com/v1/forecast
/// 2. Geocoding API : https://geocoding-api.open-meteo.com/v1/search
class CuacaService {
  CuacaService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration _batasWaktu = Duration(seconds: 15);

  /// Cuaca saat ini + prakiraan per jam + prakiraan 7 hari.
  Future<DataCuaca> ambilCuaca(Lokasi lokasi) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': lokasi.latitude.toString(),
      'longitude': lokasi.longitude.toString(),
      'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,'
          'is_day,precipitation,weather_code,wind_speed_10m',
      'hourly': 'temperature_2m,weather_code,precipitation_probability,is_day',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,'
          'precipitation_probability_max,sunrise,sunset,uv_index_max',
      'timezone': 'auto', // waktu mengikuti zona waktu kota tersebut
      'forecast_days': '7',
    });

    final json = await _ambilJson(uri);
    if (json['current'] == null) {
      throw const CuacaException('Data cuaca untuk lokasi ini tidak tersedia.');
    }
    return DataCuaca.fromJson(json, lokasi);
  }

  /// Mencari kota berdasarkan nama (minimal 2 huruf).
  Future<List<Lokasi>> cariLokasi(String kataKunci) async {
    final kata = kataKunci.trim();
    if (kata.length < 2) return const [];

    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': kata,
      'count': '10',
      'language': 'id',
      'format': 'json',
    });

    final json = await _ambilJson(uri);
    final hasil = json['results'];
    // Bila tidak ada kota yang cocok, API tidak mengirim key "results".
    if (hasil is! List) return const [];
    return hasil
        .whereType<Map<String, dynamic>>()
        .map(Lokasi.fromGeocodingJson)
        .toList();
  }

  Future<Map<String, dynamic>> _ambilJson(Uri uri) async {
    final http.Response respons;
    try {
      respons = await _client.get(uri).timeout(_batasWaktu);
    } on TimeoutException {
      throw const CuacaException(
        'Koneksi terlalu lama. Periksa internet lalu coba lagi.',
      );
    } on http.ClientException {
      throw const CuacaException(
        'Tidak bisa terhubung ke server cuaca. Periksa koneksi internet.',
      );
    }

    if (respons.statusCode != 200) {
      throw CuacaException(
        'Server cuaca sedang bermasalah (kode ${respons.statusCode}). '
        'Coba lagi beberapa saat.',
      );
    }

    try {
      final data = jsonDecode(respons.body);
      if (data is Map<String, dynamic>) return data;
    } on FormatException {
      // ditangani di bawah
    }
    throw const CuacaException('Format data dari server tidak dikenali.');
  }
}
