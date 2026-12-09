import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/gunung.dart';

class GunungException implements Exception {
  final String message;
  const GunungException(this.message);

  @override
  String toString() => message;
}

class _TargetGunung {
  final String nama;
  final String slugWikiId;
  final String slugWikiEn;
  final String kataKunciCommons;
  final String provinsi;
  final double lat;
  final double lon;
  final bool unggulan;
  final String deskripsiCadangan;

  const _TargetGunung({
    required this.nama,
    required this.slugWikiId,
    required this.slugWikiEn,
    required this.kataKunciCommons,
    required this.provinsi,
    required this.lat,
    required this.lon,
    this.unggulan = false,
    required this.deskripsiCadangan,
  });
}

class GunungService {
  static const Duration _timeout = Duration(seconds: 20);
  final Map<String, Gunung> _cacheGunung = {};

  static const List<_TargetGunung> _katalogGunung = [
    // =========================================================================
    // 1. GUNUNG UNGGULAN (Tampil Langsung di Beranda Awal)
    // =========================================================================
    _TargetGunung(
      nama: 'Gunung Latimojong',
      slugWikiId: 'Gunung_Latimojong',
      slugWikiEn: 'Mount_Latimojong',
      kataKunciCommons: 'Latimojong',
      provinsi: 'Sulawesi Selatan',
      lat: -3.3850,
      lon: 120.0250,
      unggulan: true,
      deskripsiCadangan:
          'Gunung Latimojong merupakan gunung tertinggi di Pulau Sulawesi dengan puncak tertingginya bernama Bulu Rante Mario (3.478 mdpl) di Kabupaten Enrekang, Sulawesi Selatan.',
    ),
    _TargetGunung(
      nama: 'Gunung Bawakaraeng',
      slugWikiId: 'Gunung_Bawakaraeng',
      slugWikiEn: 'Mount_Bawakaraeng',
      kataKunciCommons: 'Bawakaraeng',
      provinsi: 'Sulawesi Selatan',
      lat: -5.3167,
      lon: 119.9333,
      unggulan: true,
      deskripsiCadangan:
          'Gunung Bawakaraeng terletak di Kabupaten Gowa, Sulawesi Selatan. Gunung ini sangat populer di kalangan pendaki dengan jalur Lembah Ramma dan puncak setinggi 2.830 mdpl.',
    ),
    _TargetGunung(
      nama: 'Gunung Rinjani',
      slugWikiId: 'Gunung_Rinjani',
      slugWikiEn: 'Mount_Rinjani',
      kataKunciCommons: 'Mount Rinjani',
      provinsi: 'Nusa Tenggara Barat',
      lat: -8.4113,
      lon: 116.4573,
      unggulan: true,
      deskripsiCadangan:
          'Gunung Rinjani adalah gunung berapi kedua tertinggi di Indonesia yang terletak di Pulau Lombok, Nusa Tenggara Barat, dengan kaldera Danau Segara Anak yang ikonik.',
    ),
    _TargetGunung(
      nama: 'Gunung Semeru',
      slugWikiId: 'Gunung_Semeru',
      slugWikiEn: 'Semeru',
      kataKunciCommons: 'Mount Semeru',
      provinsi: 'Jawa Timur',
      lat: -8.1077,
      lon: 112.9224,
      unggulan: true,
      deskripsiCadangan:
          'Gunung Semeru dengan puncak Mahameru (3.676 mdpl) merupakan gunung berapi tertinggi di Pulau Jawa yang berada di kawasan Taman Nasional Bromo Tengger Semeru.',
    ),
    _TargetGunung(
      nama: 'Gunung Kerinci',
      slugWikiId: 'Gunung_Kerinci',
      slugWikiEn: 'Mount_Kerinci',
      kataKunciCommons: 'Mount Kerinci',
      provinsi: 'Jambi & Sumatera Barat',
      lat: -1.6972,
      lon: 101.2644,
      unggulan: true,
      deskripsiCadangan:
          'Gunung Kerinci adalah gunung berapi tertinggi di Indonesia sekaligus puncak tertinggi di Pulau Sumatera dengan ketinggian 3.805 mdpl.',
    ),
    _TargetGunung(
      nama: 'Gunung Merbabu',
      slugWikiId: 'Gunung_Merbabu',
      slugWikiEn: 'Mount_Merbabu',
      kataKunciCommons: 'Mount Merbabu',
      provinsi: 'Jawa Tengah',
      lat: -7.4550,
      lon: 110.4400,
      unggulan: true,
      deskripsiCadangan:
          'Gunung Merbabu adalah gunung api bertipe strato di Jawa Tengah, terkenal dengan hamparan sabana luas dan pemandangan Gunung Merapi di selatannya.',
    ),

    // =========================================================================
    // 2. PULAU SUMATERA (Aceh hingga Lampung & Kep. Bangka Belitung)
    // =========================================================================
    _TargetGunung(
      nama: 'Gunung Leuser',
      slugWikiId: 'Gunung_Leuser',
      slugWikiEn: 'Mount_Leuser',
      kataKunciCommons: 'Mount Leuser',
      provinsi: 'Aceh',
      lat: 3.7417,
      lon: 97.1544,
      deskripsiCadangan:
          'Gunung Leuser merupakan puncak tertinggi di Provinsi Aceh dengan jalur pendakian panjang melintasi hutan hujan tropis Taman Nasional Gunung Leuser.',
    ),
    _TargetGunung(
      nama: 'Gunung Burni Telong',
      slugWikiId: 'Gunung_Burni_Telong',
      slugWikiEn: 'Burni_Telong',
      kataKunciCommons: 'Burni Telong',
      provinsi: 'Aceh',
      lat: 4.7689,
      lon: 96.8211,
      deskripsiCadangan:
          'Gunung Burni Telong adalah gunung berapi stratovolcano di Kabupaten Bener Meriah, Aceh, yang terkenal dengan bunga edelweis dan pemandangan Danau Laut Tawar.',
    ),
    _TargetGunung(
      nama: 'Gunung Sibayak',
      slugWikiId: 'Gunung_Sibayak',
      slugWikiEn: 'Mount_Sibayak',
      kataKunciCommons: 'Mount Sibayak',
      provinsi: 'Sumatera Utara',
      lat: 3.2392,
      lon: 98.5047,
      deskripsiCadangan:
          'Gunung Sibayak terletak di Kabupaten Karo dekat Berastagi, Sumatera Utara, terkenal dengan kawah belerang aktif dan jalur pendakian ramah pemula.',
    ),
    _TargetGunung(
      nama: 'Gunung Sinabung',
      slugWikiId: 'Gunung_Sinabung',
      slugWikiEn: 'Mount_Sinabung',
      kataKunciCommons: 'Mount Sinabung',
      provinsi: 'Sumatera Utara',
      lat: 3.1700,
      lon: 98.3920,
      deskripsiCadangan:
          'Gunung Sinabung adalah gunung berapi stratovolcano di Dataran Tinggi Karo, Sumatera Utara, dengan ketinggian sekitar 2.460 mdpl.',
    ),
    _TargetGunung(
      nama: 'Gunung Marapi',
      slugWikiId: 'Gunung_Marapi',
      slugWikiEn: 'Mount_Marapi',
      kataKunciCommons: 'Mount Marapi',
      provinsi: 'Sumatera Barat',
      lat: -0.3806,
      lon: 100.4744,
      deskripsiCadangan:
          'Gunung Marapi adalah gunung berapi paling aktif di Pulau Sumatera yang terletak di Kabupaten Agam dan Tanah Datar, Sumatera Barat.',
    ),
    _TargetGunung(
      nama: 'Gunung Singgalang',
      slugWikiId: 'Gunung_Singgalang',
      slugWikiEn: 'Mount_Singgalang',
      kataKunciCommons: 'Mount Singgalang',
      provinsi: 'Sumatera Barat',
      lat: -0.3900,
      lon: 100.3308,
      deskripsiCadangan:
          'Gunung Singgalang berada di Sumatera Barat dan dikenal dengan Telaga Dewi, sebuah danau kawah eksotis di dekat puncaknya.',
    ),
    _TargetGunung(
      nama: 'Gunung Talang',
      slugWikiId: 'Gunung_Talang',
      slugWikiEn: 'Mount_Talang',
      kataKunciCommons: 'Mount Talang',
      provinsi: 'Sumatera Barat',
      lat: -0.9783,
      lon: 100.6794,
      deskripsiCadangan:
          'Gunung Talang merupakan gunung berapi aktif di Kabupaten Solok, Sumatera Barat, dengan panorama Danau Talang dan Danau Kembar dari puncaknya.',
    ),
    _TargetGunung(
      nama: 'Gunung Mandiangin',
      slugWikiId: 'Bukit_Suligi',
      slugWikiEn: 'Riau',
      kataKunciCommons: 'Riau mountain',
      provinsi: 'Riau',
      lat: 0.4500,
      lon: 100.6833,
      deskripsiCadangan:
          'Kawasan perbukitan dan puncak tinggi di perbatasan Kampar dan Rokan Hulu, Riau, yang menjadi destinasi pendakian lautan awan favorit di Provinsi Riau.',
    ),
    _TargetGunung(
      nama: 'Gunung Daik',
      slugWikiId: 'Gunung_Daik',
      slugWikiEn: 'Mount_Daik',
      kataKunciCommons: 'Mount Daik',
      provinsi: 'Kepulauan Riau',
      lat: -0.2000,
      lon: 104.5500,
      deskripsiCadangan:
          'Gunung Daik adalah puncak tertinggi di Pulau Lingga sekaligus titik tertinggi di Provinsi Kepulauan Riau dengan puncak bercabang tiga yang khas.',
    ),
    _TargetGunung(
      nama: 'Gunung Dempo',
      slugWikiId: 'Gunung_Dempo',
      slugWikiEn: 'Mount_Dempo',
      kataKunciCommons: 'Mount Dempo',
      provinsi: 'Sumatera Selatan',
      lat: -4.0158,
      lon: 103.1283,
      deskripsiCadangan:
          'Gunung Dempo adalah gunung berapi tertinggi di Provinsi Sumatera Selatan yang terletak di Kota Pagar Alam dan dikelilingi hamparan kebun teh.',
    ),
    _TargetGunung(
      nama: 'Gunung Patah',
      slugWikiId: 'Gunung_Patah',
      slugWikiEn: 'Mount_Patah',
      kataKunciCommons: 'Mount Patah',
      provinsi: 'Bengkulu & Sumatera Selatan',
      lat: -4.2583,
      lon: 103.3083,
      deskripsiCadangan:
          'Gunung Patah terletak di jajaran Bukit Barisan di perbatasan Provinsi Bengkulu dan Sumatera Selatan dengan hutan lumut yang masih sangat alami.',
    ),
    _TargetGunung(
      nama: 'Gunung Maras',
      slugWikiId: 'Gunung_Maras',
      slugWikiEn: 'Mount_Maras',
      kataKunciCommons: 'Mount Maras',
      provinsi: 'Kepulauan Bangka Belitung',
      lat: -1.8944,
      lon: 105.8472,
      deskripsiCadangan:
          'Gunung Maras adalah titik tertinggi di Pulau Bangka, Provinsi Kepulauan Bangka Belitung, dengan pemandangan hutan tropis dan garis pantai utara Bangka.',
    ),
    _TargetGunung(
      nama: 'Gunung Tanggamus',
      slugWikiId: 'Gunung_Tanggamus',
      slugWikiEn: 'Mount_Tanggamus',
      kataKunciCommons: 'Mount Tanggamus',
      provinsi: 'Lampung',
      lat: -5.4214,
      lon: 104.6869,
      deskripsiCadangan:
          'Gunung Tanggamus adalah gunung tertinggi kedua di Provinsi Lampung yang menjulang di atas Teluk Semangka, Kabupaten Tanggamus.',
    ),
    _TargetGunung(
      nama: 'Gunung Rajabasa',
      slugWikiId: 'Gunung_Rajabasa',
      slugWikiEn: 'Rajabasa',
      kataKunciCommons: 'Rajabasa',
      provinsi: 'Lampung',
      lat: -5.7833,
      lon: 105.6250,
      deskripsiCadangan:
          'Gunung Rajabasa terletak di ujung tenggara Pulau Sumatera dekat Selat Sunda, Lampung Selatan, menawarkan panorama Gunung Anak Krakatau dari puncaknya.',
    ),

    // =========================================================================
    // 3. PULAU JAWA (Banten, Jawa Barat, Jawa Tengah, DIY, Jawa Timur)
    // =========================================================================
    _TargetGunung(
      nama: 'Gunung Karang',
      slugWikiId: 'Gunung_Karang',
      slugWikiEn: 'Mount_Karang',
      kataKunciCommons: 'Mount Karang',
      provinsi: 'Banten',
      lat: -6.2700,
      lon: 106.0422,
      deskripsiCadangan:
          'Gunung Karang adalah gunung berapi kerucut di Kabupaten Pandeglang yang menjadi titik tertinggi di Provinsi Banten.',
    ),
    _TargetGunung(
      nama: 'Gunung Gede',
      slugWikiId: 'Gunung_Gede',
      slugWikiEn: 'Mount_Gede',
      kataKunciCommons: 'Mount Gede',
      provinsi: 'Jawa Barat',
      lat: -6.7889,
      lon: 106.9822,
      deskripsiCadangan:
          'Gunung Gede berada dalam kawasan Taman Nasional Gunung Gede Pangrango, Jawa Barat, terkenal dengan Alun-alun Suryakencana yang ditumbuhi edelweis.',
    ),
    _TargetGunung(
      nama: 'Gunung Ciremai',
      slugWikiId: 'Gunung_Ciremai',
      slugWikiEn: 'Mount_Cereme',
      kataKunciCommons: 'Mount Cereme',
      provinsi: 'Jawa Barat',
      lat: -6.8925,
      lon: 108.4067,
      deskripsiCadangan:
          'Gunung Ciremai merupakan gunung berapi kerucut yang menjadi titik tertinggi di Provinsi Jawa Barat dengan ketinggian 3.078 mdpl.',
    ),
    _TargetGunung(
      nama: 'Gunung Papandayan',
      slugWikiId: 'Gunung_Papandayan',
      slugWikiEn: 'Mount_Papandayan',
      kataKunciCommons: 'Mount Papandayan',
      provinsi: 'Jawa Barat',
      lat: -7.3194,
      lon: 107.7306,
      deskripsiCadangan:
          'Gunung Papandayan di Kabupaten Garut, Jawa Barat, terkenal dengan kawah belerang aktif, Hutan Mati yang ikonik, serta padang edelweis Tegal Alun.',
    ),
    _TargetGunung(
      nama: 'Gunung Slamet',
      slugWikiId: 'Gunung_Slamet',
      slugWikiEn: 'Mount_Slamet',
      kataKunciCommons: 'Mount Slamet',
      provinsi: 'Jawa Tengah',
      lat: -7.2422,
      lon: 109.2083,
      deskripsiCadangan:
          'Gunung Slamet adalah gunung berapi tunggal terbesar dan tertinggi kedua di Pulau Jawa setelah Semeru dengan ketinggian 3.428 mdpl.',
    ),
    _TargetGunung(
      nama: 'Gunung Prau',
      slugWikiId: 'Gunung_Prau',
      slugWikiEn: 'Mount_Prau',
      kataKunciCommons: 'Mount Prau',
      provinsi: 'Jawa Tengah',
      lat: -7.1869,
      lon: 109.9225,
      deskripsiCadangan:
          'Gunung Prau di Dataran Tinggi Dieng memiliki salah satu titik matahari terbit (golden sunrise) terbaik dengan panorama deretan gunung Jawa Tengah.',
    ),
    _TargetGunung(
      nama: 'Gunung Sindoro',
      slugWikiId: 'Gunung_Sindoro',
      slugWikiEn: 'Mount_Sundoro',
      kataKunciCommons: 'Mount Sundoro',
      provinsi: 'Jawa Tengah',
      lat: -7.3000,
      lon: 109.9922,
      deskripsiCadangan:
          'Gunung Sindoro adalah gunung berapi aktif berbentuk kerucut simetris di Temanggung dan Wonosobo, Jawa Tengah, berdampingan dengan Gunung Sumbing.',
    ),
    _TargetGunung(
      nama: 'Gunung Merapi',
      slugWikiId: 'Gunung_Merapi',
      slugWikiEn: 'Mount_Merapi',
      kataKunciCommons: 'Mount Merapi',
      provinsi: 'DI Yogyakarta & Jawa Tengah',
      lat: -7.5407,
      lon: 110.4457,
      deskripsiCadangan:
          'Gunung Merapi terletak di perbatasan Daerah Istimewa Yogyakarta dan Jawa Tengah, dikenal sebagai salah satu gunung berapi paling aktif di Indonesia.',
    ),
    _TargetGunung(
      nama: 'Gunung Bromo',
      slugWikiId: 'Gunung_Bromo',
      slugWikiEn: 'Mount_Bromo',
      kataKunciCommons: 'Mount Bromo',
      provinsi: 'Jawa Timur',
      lat: -7.9425,
      lon: 112.9530,
      deskripsiCadangan:
          'Gunung Bromo adalah gunung berapi aktif di Jawa Timur yang terkenal dengan lautan pasir Tengger dan pemandangan matahari terbit dari Penanjakan.',
    ),
    _TargetGunung(
      nama: 'Gunung Arjuno',
      slugWikiId: 'Gunung_Arjuno',
      slugWikiEn: 'Arjuno-Welirang',
      kataKunciCommons: 'Arjuno-Welirang',
      provinsi: 'Jawa Timur',
      lat: -7.7650,
      lon: 112.5894,
      deskripsiCadangan:
          'Gunung Arjuno merupakan gunung berapi tertinggi kedua di Jawa Timur (3.339 mdpl) yang berada dalam satu kompleks pegunungan dengan Gunung Welirang.',
    ),
    _TargetGunung(
      nama: 'Gunung Ijen',
      slugWikiId: 'Gunung_Ijen',
      slugWikiEn: 'Ijen',
      kataKunciCommons: 'Ijen',
      provinsi: 'Jawa Timur',
      lat: -8.0583,
      lon: 114.2417,
      deskripsiCadangan:
          'Gunung Ijen di Banyuwangi dan Bondowoso, Jawa Timur, terkenal dengan danau kawah asam berwarna biru toska dan fenomena api biru (blue fire).',
    ),

    // =========================================================================
    // 4. BALI & NUSA TENGGARA (Bali, NTB, NTT)
    // =========================================================================
    _TargetGunung(
      nama: 'Gunung Agung',
      slugWikiId: 'Gunung_Agung',
      slugWikiEn: 'Mount_Agung',
      kataKunciCommons: 'Mount Agung',
      provinsi: 'Bali',
      lat: -8.3433,
      lon: 115.5071,
      deskripsiCadangan:
          'Gunung Agung adalah titik tertinggi di Pulau Bali dengan ketinggian 3.142 mdpl yang berada di Kabupaten Karangasem.',
    ),
    _TargetGunung(
      nama: 'Gunung Batur',
      slugWikiId: 'Gunung_Batur',
      slugWikiEn: 'Mount_Batur',
      kataKunciCommons: 'Mount Batur',
      provinsi: 'Bali',
      lat: -8.2417,
      lon: 115.3750,
      deskripsiCadangan:
          'Gunung Batur terletak di Kintamani, Kabupaten Bangli, Bali, menawarkan kaldera luas dan Danau Batur yang menawan saat matahari terbit.',
    ),
    _TargetGunung(
      nama: 'Gunung Tambora',
      slugWikiId: 'Gunung_Tambora',
      slugWikiEn: 'Mount_Tambora',
      kataKunciCommons: 'Mount Tambora',
      provinsi: 'Nusa Tenggara Barat',
      lat: -8.2478,
      lon: 117.9911,
      deskripsiCadangan:
          'Gunung Tambora adalah gunung berapi aktif di Pulau Sumbawa, NTB, yang terkenal dengan letusan dahsyat tahun 1815 dan kaldera raksasa berdiameter 7 kilometer.',
    ),
    _TargetGunung(
      nama: 'Gunung Kelimutu',
      slugWikiId: 'Gunung_Kelimutu',
      slugWikiEn: 'Kelimutu',
      kataKunciCommons: 'Kelimutu',
      provinsi: 'Nusa Tenggara Timur',
      lat: -8.7667,
      lon: 121.8167,
      deskripsiCadangan:
          'Gunung Kelimutu di Kabupaten Ende, Pulau Flores, Nusa Tenggara Timur, terkenal dengan tiga danau kawah yang warnanya dapat berubah-ubah secara alami.',
    ),
    _TargetGunung(
      nama: 'Gunung Inerie',
      slugWikiId: 'Gunung_Inerie',
      slugWikiEn: 'Inierie',
      kataKunciCommons: 'Inierie',
      provinsi: 'Nusa Tenggara Timur',
      lat: -8.8750,
      lon: 120.9500,
      deskripsiCadangan:
          'Gunung Inerie adalah gunung berapi kerucut simetris di Kabupaten Ngada, Flores, Nusa Tenggara Timur, dengan panorama kampung adat Bena di kakinya.',
    ),

    // =========================================================================
    // 5. PULAU KALIMANTAN (Kalbar, Kalteng, Kalsel, Kaltim, Kaltara)
    // =========================================================================
    _TargetGunung(
      nama: 'Gunung Palung',
      slugWikiId: 'Taman_Nasional_Gunung_Palung',
      slugWikiEn: 'Gunung_Palung_National_Park',
      kataKunciCommons: 'Gunung Palung',
      provinsi: 'Kalimantan Barat',
      lat: -1.2167,
      lon: 110.1333,
      deskripsiCadangan:
          'Gunung Palung berada di Kabupaten Kayong Utara dan Ketapang, Kalimantan Barat, merupakan kawasan hutan hujan tropis dataran rendah hingga pegunungan habitat orangutan.',
    ),
    _TargetGunung(
      nama: 'Gunung Bukit Raya',
      slugWikiId: 'Gunung_Bukit_Raya',
      slugWikiEn: 'Bukit_Raya',
      kataKunciCommons: 'Bukit Raya',
      provinsi: 'Kalimantan Tengah & Barat',
      lat: -0.6594,
      lon: 112.6819,
      deskripsiCadangan:
          'Gunung Bukit Raya adalah titik tertinggi di wilayah Kalimantan Indonesia (2.278 mdpl) yang termasuk dalam deretan Seven Summits of Indonesia.',
    ),
    _TargetGunung(
      nama: 'Gunung Halau-Halau',
      slugWikiId: 'Gunung_Halau-Halau',
      slugWikiEn: 'Mount_Halau-Halau',
      kataKunciCommons: 'Meratus',
      provinsi: 'Kalimantan Selatan',
      lat: -2.7111,
      lon: 115.6222,
      deskripsiCadangan:
          'Gunung Halau-Halau atau Gunung Besar adalah puncak tertinggi di Pegunungan Meratus sekaligus titik tertinggi Provinsi Kalimantan Selatan.',
    ),
    _TargetGunung(
      nama: 'Gunung Liangpran',
      slugWikiId: 'Gunung_Liangpran',
      slugWikiEn: 'East_Kalimantan',
      kataKunciCommons: 'Kalimantan mountain',
      provinsi: 'Kalimantan Timur',
      lat: 1.0833,
      lon: 114.3500,
      deskripsiCadangan:
          'Gunung Liangpran merupakan titik tertinggi di Provinsi Kalimantan Timur yang terletak di kawasan Pegunungan Muller di Kabupaten Mahakam Ulu.',
    ),
    _TargetGunung(
      nama: 'Gunung Kayan',
      slugWikiId: 'Taman_Nasional_Kayan_Mentarang',
      slugWikiEn: 'Kayan_Mentarang_National_Park',
      kataKunciCommons: 'Kayan Mentarang',
      provinsi: 'Kalimantan Utara',
      lat: 3.1667,
      lon: 115.6667,
      deskripsiCadangan:
          'Kawasan pegunungan pedalaman Taman Nasional Kayan Mentarang di Kabupaten Malinau, Kalimantan Utara, yang menjadi hulu sungai-sungai besar Borneo.',
    ),

    // =========================================================================
    // 6. PULAU SULAWESI (Sulsel, Sulbar, Sulteng, Sultra, Gorontalo, Sulut)
    // =========================================================================
    _TargetGunung(
      nama: 'Gunung Lompobattang',
      slugWikiId: 'Gunung_Lompobattang',
      slugWikiEn: 'Mount_Lompobattang',
      kataKunciCommons: 'Lompobattang',
      provinsi: 'Sulawesi Selatan',
      lat: -5.3469,
      lon: 119.9319,
      deskripsiCadangan:
          'Gunung Lompobattang adalah gunung berapi tidak aktif di Kabupaten Gowa dan Bantaeng, Sulawesi Selatan, yang bertetangga langsung dengan Gunung Bawakaraeng.',
    ),
    _TargetGunung(
      nama: 'Gunung Bulusaraung',
      slugWikiId: 'Gunung_Bulusaraung',
      slugWikiEn: 'Bulusaraung',
      kataKunciCommons: 'Bulusaraung',
      provinsi: 'Sulawesi Selatan',
      lat: -4.9333,
      lon: 119.7500,
      deskripsiCadangan:
          'Gunung Bulusaraung berada di kawasan Taman Nasional Bantimurung-Bulusaraung, Kabupaten Pangkep, terkenal dengan puncak menara karst dan pemandangan awannya.',
    ),
    _TargetGunung(
      nama: 'Gunung Gandang Dewata',
      slugWikiId: 'Gunung_Gandang_Dewata',
      slugWikiEn: 'Gandang_Dewata',
      kataKunciCommons: 'Gandang Dewata',
      provinsi: 'Sulawesi Barat',
      lat: -2.7500,
      lon: 119.3667,
      deskripsiCadangan:
          'Gunung Gandang Dewata adalah puncak tertinggi di Provinsi Sulawesi Barat (3.037 mdpl) yang terletak di Kabupaten Mamasa dengan ekosistem hutan lumut yang lebat.',
    ),
    _TargetGunung(
      nama: 'Gunung Sojol',
      slugWikiId: 'Gunung_Sojol',
      slugWikiEn: 'Mount_Sojol',
      kataKunciCommons: 'Central Sulawesi mountain',
      provinsi: 'Sulawesi Tengah',
      lat: 0.5833,
      lon: 120.2000,
      deskripsiCadangan:
          'Gunung Sojol merupakan salah satu puncak tertinggi di Provinsi Sulawesi Tengah yang terletak di Kabupaten Donggala dan Parigi Moutong.',
    ),
    _TargetGunung(
      nama: 'Gunung Mekongga',
      slugWikiId: 'Gunung_Mekongga',
      slugWikiEn: 'Mount_Mekongga',
      kataKunciCommons: 'Mekongga',
      provinsi: 'Sulawesi Tenggara',
      lat: -3.6667,
      lon: 121.2333,
      deskripsiCadangan:
          'Gunung Mekongga adalah titik tertinggi di Provinsi Sulawesi Tenggara (2.620 mdpl) yang berada di Kabupaten Kolaka Utara dengan puncak karst yang menjulang.',
    ),
    _TargetGunung(
      nama: 'Gunung Tentolomatinan',
      slugWikiId: 'Gunung_Tentolomatinan',
      slugWikiEn: 'Gorontalo',
      kataKunciCommons: 'Gorontalo mountain',
      provinsi: 'Gorontalo',
      lat: 0.9500,
      lon: 121.8167,
      deskripsiCadangan:
          'Gunung Tentolomatinan merupakan titik tertinggi di Provinsi Gorontalo yang terletak di perbatasan Kabupaten Buol dan Gorontalo Utara.',
    ),
    _TargetGunung(
      nama: 'Gunung Klabat',
      slugWikiId: 'Gunung_Klabat',
      slugWikiEn: 'Mount_Klabat',
      kataKunciCommons: 'Mount Klabat',
      provinsi: 'Sulawesi Utara',
      lat: 1.4544,
      lon: 125.0314,
      deskripsiCadangan:
          'Gunung Klabat adalah gunung berapi tertinggi di Provinsi Sulawesi Utara yang terletak di Kabupaten Minahasa Utara dengan danau kawah kecil di puncaknya.',
    ),
    _TargetGunung(
      nama: 'Gunung Lokon',
      slugWikiId: 'Gunung_Lokon',
      slugWikiEn: 'Mount_Lokon',
      kataKunciCommons: 'Mount Lokon',
      provinsi: 'Sulawesi Utara',
      lat: 1.3583,
      lon: 124.7917,
      deskripsiCadangan:
          'Gunung Lokon adalah gunung berapi aktif di Kota Tomohon, Sulawesi Utara, yang terkenal dengan kawah Tompaluan di antara puncak Lokon dan Empung.',
    ),

    // =========================================================================
    // 7. KEPULAUAN MALUKU & PAPUA
    // =========================================================================
    _TargetGunung(
      nama: 'Gunung Binaiya',
      slugWikiId: 'Gunung_Binaiya',
      slugWikiEn: 'Mount_Binaiya',
      kataKunciCommons: 'Mount Binaiya',
      provinsi: 'Maluku',
      lat: -3.1733,
      lon: 129.4550,
      deskripsiCadangan:
          'Gunung Binaiya (3.027 mdpl) di Pulau Seram adalah puncak tertinggi di Provinsi Maluku dan Kepulauan Maluku yang termasuk dalam Seven Summits of Indonesia.',
    ),
    _TargetGunung(
      nama: 'Gunung Gamalama',
      slugWikiId: 'Gunung_Gamalama',
      slugWikiEn: 'Gamalama',
      kataKunciCommons: 'Gamalama',
      provinsi: 'Maluku Utara',
      lat: 0.8083,
      lon: 127.3333,
      deskripsiCadangan:
          'Gunung Gamalama adalah gunung berapi kerucut yang membentuk keseluruhan Pulau Ternate di Provinsi Maluku Utara.',
    ),
    _TargetGunung(
      nama: 'Gunung Arfak',
      slugWikiId: 'Pegunungan_Arfak',
      slugWikiEn: 'Arfak_Mountains',
      kataKunciCommons: 'Arfak Mountains',
      provinsi: 'Papua Barat',
      lat: -1.1500,
      lon: 133.9667,
      deskripsiCadangan:
          'Pegunungan Arfak di Kabupaten Pegunungan Arfak, Papua Barat, terkenal dengan Danau Anggi Giji dan Anggi Gida serta keanekaragaman burung cenderawasih.',
    ),
    _TargetGunung(
      nama: 'Gunung Cycloops',
      slugWikiId: 'Pegunungan_Cycloops',
      slugWikiEn: 'Cyclops_Mountains',
      kataKunciCommons: 'Cyclops Mountains',
      provinsi: 'Papua',
      lat: -2.5333,
      lon: 140.5333,
      deskripsiCadangan:
          'Pegunungan Cycloops membentang di bagian utara Kota dan Kabupaten Jayapura, Provinsi Papua, memisahkan kawasan pesisir Pasifik dengan Danau Sentani.',
    ),
    _TargetGunung(
      nama: 'Puncak Jaya',
      slugWikiId: 'Puncak_Jaya',
      slugWikiEn: 'Puncak_Jaya',
      kataKunciCommons: 'Puncak Jaya',
      provinsi: 'Papua Tengah',
      lat: -4.0789,
      lon: 137.1583,
      deskripsiCadangan:
          'Puncak Jaya atau Piramida Carstensz (4.884 mdpl) merupakan puncak tertinggi di Indonesia sekaligus puncak tertinggi di Oseania yang memiliki gletser abadi.',
    ),
    _TargetGunung(
      nama: 'Puncak Trikora',
      slugWikiId: 'Puncak_Trikora',
      slugWikiEn: 'Puncak_Trikora',
      kataKunciCommons: 'Puncak Trikora',
      provinsi: 'Papua Pegunungan',
      lat: -4.2625,
      lon: 138.6817,
      deskripsiCadangan:
          'Puncak Trikora (4.750 mdpl) terletak di Pegunungan Jayawijaya, Provinsi Papua Pegunungan, dan merupakan puncak tertinggi kedua atau ketiga di Indonesia.',
    ),
  ];

  /// Mengambil 6 gunung unggulan untuk tampilan beranda awal
  Future<List<Gunung>> fetchDaftarGunung({bool paksaRefresh = false}) async {
    if (paksaRefresh) _cacheGunung.clear();
    final daftarUnggulan = _katalogGunung.where((g) => g.unggulan).toList();
    return _fetchBatchTarget(daftarUnggulan);
  }

  /// Mencari gunung dari seluruh 48 katalog Indonesia berdasarkan nama atau provinsi
  Future<List<Gunung>> cariGunung(String kataKunci) async {
    final q = kataKunci.trim().toLowerCase();
    if (q.isEmpty) {
      return fetchDaftarGunung();
    }

    final targetCocok = _katalogGunung.where((g) {
      return g.nama.toLowerCase().contains(q) ||
          g.provinsi.toLowerCase().contains(q);
    }).toList();

    return _fetchBatchTarget(targetCocok);
  }

  Future<List<Gunung>> _fetchBatchTarget(List<_TargetGunung> targets) async {
    try {
      final List<Gunung> hasil = [];
      const int batchSize = 5;

      for (int i = 0; i < targets.length; i += batchSize) {
        final akhir = (i + batchSize < targets.length) ? i + batchSize : targets.length;
        final subDaftar = targets.sublist(i, akhir);
        final hasilBatch = await Future.wait(
          subDaftar.map((target) => _fetchDetailSatuGunung(target)),
        );
        hasil.addAll(hasilBatch);
      }
      return hasil;
    } on TimeoutException {
      throw const GunungException('Koneksi timeout. Periksa jaringan internetmu.');
    } catch (e) {
      if (e is GunungException) rethrow;
      throw GunungException('Gagal memuat data gunung: $e');
    }
  }

  Future<Gunung> _fetchDetailSatuGunung(_TargetGunung target) async {
    if (_cacheGunung.containsKey(target.nama)) {
      return _cacheGunung[target.nama]!;
    }

    final wikiIdUri = Uri.parse(
      'https://id.wikipedia.org/api/rest_v1/page/summary/${target.slugWikiId}',
    );
    final meteoUri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=${target.lat}&longitude=${target.lon}&current_weather=true',
    );

    final responses = await Future.wait([
      http.get(wikiIdUri).timeout(_timeout),
      http.get(meteoUri).timeout(_timeout),
    ]);

    final wikiRes = responses[0];
    final meteoRes = responses[1];

    if (meteoRes.statusCode != 200) {
      throw GunungException('Server cuaca merespons error (${meteoRes.statusCode})');
    }

    Map<String, dynamic> wikiJson = {};
    if (wikiRes.statusCode == 200) {
      wikiJson = jsonDecode(utf8.decode(wikiRes.bodyBytes)) as Map<String, dynamic>;
    }

    String extract = (wikiJson['extract'] as String? ?? '').trim();
    bool hasThumb = wikiJson['thumbnail'] != null;

    if (extract.isEmpty || !hasThumb) {
      try {
        final wikiEnUri = Uri.parse(
          'https://en.wikipedia.org/api/rest_v1/page/summary/${target.slugWikiEn}',
        );
        final wikiEnRes = await http.get(wikiEnUri).timeout(_timeout);

        if (wikiEnRes.statusCode == 200) {
          final wikiEnJson = jsonDecode(utf8.decode(wikiEnRes.bodyBytes)) as Map<String, dynamic>;
          if (!hasThumb && wikiEnJson['thumbnail'] != null) {
            wikiJson['thumbnail'] = wikiEnJson['thumbnail'];
            hasThumb = true;
          }
          if (extract.isEmpty && (wikiEnJson['extract'] as String? ?? '').trim().isNotEmpty) {
            wikiJson['extract'] = wikiEnJson['extract'];
          }
        }
      } catch (_) {}
    }

    if (!hasThumb) {
      final commonsUrl = await _cariFotoWikimediaCommons(target.kataKunciCommons);
      if (commonsUrl != null) {
        wikiJson['thumbnail'] = {'source': commonsUrl};
      }
    }

    if ((wikiJson['extract'] as String? ?? '').trim().isEmpty) {
      wikiJson['extract'] = target.deskripsiCadangan;
    }

    wikiJson['title'] = target.nama;
    final meteoJson = jsonDecode(utf8.decode(meteoRes.bodyBytes)) as Map<String, dynamic>;

    final gunung = Gunung.fromCombinedJson(
      namaDefault: target.nama,
      provinsi: target.provinsi,
      wikiJson: wikiJson,
      meteoJson: meteoJson,
    );

    _cacheGunung[target.nama] = gunung;
    return gunung;
  }

  Future<String?> _cariFotoWikimediaCommons(String query) async {
    try {
      final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
        'action': 'query',
        'generator': 'search',
        'gsrsearch': 'filetype:bitmap $query',
        'gsrnamespace': '6',
        'gsrlimit': '1',
        'prop': 'imageinfo',
        'iiprop': 'url',
        'iiurlwidth': '800',
        'origin': '*',
        'format': 'json',
      });

      final res = await http.get(uri).timeout(_timeout);
      if (res.statusCode != 200) return null;

      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final pages = (data['query'] as Map<String, dynamic>?)?['pages'] as Map<String, dynamic>?;
      if (pages == null || pages.isEmpty) return null;

      final firstPage = pages.values.first as Map<String, dynamic>;
      final imageInfo = (firstPage['imageinfo'] as List<dynamic>?)?.first as Map<String, dynamic>?;
      return (imageInfo?['thumburl'] ?? imageInfo?['url']) as String?;
    } catch (_) {
      return null;
    }
  }
}