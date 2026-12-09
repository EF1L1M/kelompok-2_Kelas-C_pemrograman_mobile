class Gunung {
  final String nama;
  final String provinsi;
  final String deskripsi;
  final String? fotoUrl;
  final double ketinggianMdpl;
  final double suhuPuncak;
  final double kecepatanAngin;

  const Gunung({
    required this.nama,
    required this.provinsi,
    required this.deskripsi,
    this.fotoUrl,
    required this.ketinggianMdpl,
    required this.suhuPuncak,
    required this.kecepatanAngin,
  });

  factory Gunung.fromCombinedJson({
    required String namaDefault,
    required String provinsi,
    required Map<String, dynamic> wikiJson,
    required Map<String, dynamic> meteoJson,
  }) {
    final thumbnail = wikiJson['thumbnail'] as Map<String, dynamic>?;
    final currentWeather = meteoJson['current_weather'] as Map<String, dynamic>?;

    return Gunung(
      nama: (wikiJson['title'] as String?) ?? namaDefault,
      provinsi: provinsi,
      deskripsi: (wikiJson['extract'] as String?) ?? 'Deskripsi tidak tersedia.',
      fotoUrl: thumbnail?['source'] as String?,
      ketinggianMdpl: (meteoJson['elevation'] as num?)?.toDouble() ?? 0.0,
      suhuPuncak: (currentWeather?['temperature'] as num?)?.toDouble() ?? 0.0,
      kecepatanAngin: (currentWeather?['windspeed'] as num?)?.toDouble() ?? 0.0,
    );
  }
}