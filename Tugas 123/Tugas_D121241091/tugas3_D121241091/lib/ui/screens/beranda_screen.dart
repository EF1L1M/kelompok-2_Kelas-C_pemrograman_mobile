import 'package:flutter/material.dart';

import '../../models/cuaca.dart';
import '../../models/lokasi.dart';
import '../../services/cuaca_service.dart';
import '../../utils/format.dart';
import '../../utils/kondisi_cuaca.dart';
import '../widgets/kartu_kaca.dart';
import '../widgets/prakiraan_harian.dart';
import '../widgets/prakiraan_per_jam.dart';
import '../widgets/tampilan_status.dart';
import 'cari_kota_screen.dart';

/// Halaman utama: cuaca terkini, prakiraan 24 jam & 7 hari, detail cuaca.
class BerandaScreen extends StatefulWidget {
  const BerandaScreen({super.key, required this.service});

  final CuacaService service;

  @override
  State<BerandaScreen> createState() => _BerandaScreenState();
}

class _BerandaScreenState extends State<BerandaScreen> {
  static const _gradienAwal = [Color(0xFF1E7FD8), Color(0xFF5BB8F5)];

  Lokasi _lokasi = kotaPopuler.first; // Makassar
  late Future<DataCuaca> _futureCuaca;

  @override
  void initState() {
    super.initState();
    _futureCuaca = widget.service.ambilCuaca(_lokasi);
  }

  /// Memuat ulang cuaca kota yang sedang dipilih (tombol & tarik ke bawah).
  Future<void> _muatUlang() async {
    final future = widget.service.ambilCuaca(_lokasi);
    setState(() => _futureCuaca = future);
    try {
      await future;
    } catch (_) {
      // Error ditampilkan oleh FutureBuilder.
    }
  }

  Future<void> _bukaPencarian() async {
    final dipilih = await Navigator.of(context).push<Lokasi>(
      MaterialPageRoute(
        builder: (_) => CariKotaScreen(service: widget.service),
      ),
    );
    if (dipilih == null || !mounted) return;
    setState(() {
      _lokasi = dipilih;
      _futureCuaca = widget.service.ambilCuaca(dipilih);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DataCuaca>(
      future: _futureCuaca,
      builder: (context, snapshot) {
        final memuat = snapshot.connectionState != ConnectionState.done;
        final data = snapshot.data;

        Widget isi;
        List<Color> gradien = _gradienAwal;

        if (!memuat && snapshot.hasError) {
          isi = TampilanError(
            pesan: snapshot.error.toString(),
            onCobaLagi: _muatUlang,
            onGantiKota: _bukaPencarian,
          );
        } else if (data != null) {
          // Saat memuat ulang, data lama tetap tampil + garis progres.
          final saatIni = data.saatIni;
          gradien =
              KondisiCuaca.dariKode(saatIni.kodeCuaca, siang: saatIni.siang)
                  .gradien;
          isi = _IsiCuaca(
            data: data,
            memuat: memuat,
            onMuatUlang: _muatUlang,
            onCari: _bukaPencarian,
          );
        } else {
          isi = TampilanMemuat(namaKota: _lokasi.nama);
        }

        return Scaffold(
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 700),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: gradien,
              ),
            ),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  // Tetap rapi saat dibuka di browser/tablet yang lebar
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: isi,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _IsiCuaca extends StatelessWidget {
  const _IsiCuaca({
    required this.data,
    required this.memuat,
    required this.onMuatUlang,
    required this.onCari,
  });

  final DataCuaca data;
  final bool memuat;
  final Future<void> Function() onMuatUlang;
  final VoidCallback onCari;

  String _ketTerasa(CuacaSaatIni c) {
    final selisih = c.terasaSeperti - c.suhu;
    if (selisih >= 2) return 'Lebih panas dari suhu asli';
    if (selisih <= -2) return 'Lebih sejuk dari suhu asli';
    return 'Mirip suhu asli';
  }

  String _ketKelembapan(int persen) {
    if (persen < 40) return 'Udara kering';
    if (persen < 70) return 'Nyaman';
    return 'Udara lembap';
  }

  String _ketAngin(double kmPerJam) {
    if (kmPerJam < 6) return 'Tenang';
    if (kmPerJam < 20) return 'Sepoi-sepoi';
    if (kmPerJam < 39) return 'Sedang';
    if (kmPerJam < 62) return 'Kencang';
    return 'Sangat kencang';
  }

  @override
  Widget build(BuildContext context) {
    final saatIni = data.saatIni;
    final kondisi =
        KondisiCuaca.dariKode(saatIni.kodeCuaca, siang: saatIni.siang);
    final hariIni = data.hariIni;
    final redup = Colors.white.withValues(alpha: 0.8);
    final uv = hariIni?.indeksUv ?? 0.0;
    final terbit = hariIni?.matahariTerbit;
    final terbenam = hariIni?.matahariTerbenam;

    return RefreshIndicator(
      onRefresh: onMuatUlang,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // ---------------- Header: nama kota + tombol ----------------
          Row(
            children: [
              const Icon(Icons.place_rounded, color: Colors.white),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.lokasi.nama,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (data.lokasi.keterangan.isNotEmpty)
                      Text(
                        data.lokasi.keterangan,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: redup, fontSize: 13),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Cari kota',
                onPressed: onCari,
                icon: const Icon(Icons.search_rounded, color: Colors.white),
              ),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: memuat ? null : onMuatUlang,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              ),
            ],
          ),
          SizedBox(
            height: 3,
            child: memuat
                ? const LinearProgressIndicator(
                    color: Colors.white,
                    backgroundColor: Colors.transparent,
                  )
                : null,
          ),

          // ---------------- Cuaca utama ----------------
          const SizedBox(height: 20),
          Icon(kondisi.ikon, size: 84, color: Colors.white),
          Text(
            suhu(saatIni.suhu),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 96,
              fontWeight: FontWeight.w300,
              height: 1.05,
            ),
          ),
          Text(
            kondisi.label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (hariIni != null) ...[
            const SizedBox(height: 4),
            Text(
              'Maks ${suhu(hariIni.suhuMaks)}   ·   Min ${suhu(hariIni.suhuMin)}',
              textAlign: TextAlign.center,
              style: TextStyle(color: redup, fontSize: 15),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${tanggalLengkap(saatIni.waktu)} · ${jamMenit(saatIni.waktu)} '
            '(waktu setempat)',
            textAlign: TextAlign.center,
            style: TextStyle(color: redup, fontSize: 12.5),
          ),
          const SizedBox(height: 24),

          // ---------------- Prakiraan ----------------
          if (data.duaPuluhEmpatJam.isNotEmpty) ...[
            PrakiraanPerJam(daftar: data.duaPuluhEmpatJam),
            const SizedBox(height: 12),
          ],
          if (data.harian.isNotEmpty) ...[
            PrakiraanHarianList(daftar: data.harian, acuan: saatIni.waktu),
            const SizedBox(height: 12),
          ],

          // ---------------- Detail cuaca (grid 2 kolom) ----------------
          _BarisDuaKartu(
            kiri: KartuInfo(
              ikon: Icons.thermostat_rounded,
              judul: 'Terasa seperti',
              nilai: suhu(saatIni.terasaSeperti),
              keterangan: _ketTerasa(saatIni),
            ),
            kanan: KartuInfo(
              ikon: Icons.water_drop_rounded,
              judul: 'Kelembapan',
              nilai: '${saatIni.kelembapan}%',
              keterangan: _ketKelembapan(saatIni.kelembapan),
            ),
          ),
          const SizedBox(height: 12),
          _BarisDuaKartu(
            kiri: KartuInfo(
              ikon: Icons.air_rounded,
              judul: 'Angin',
              nilai: '${saatIni.kecepatanAngin.round()} km/j',
              keterangan: _ketAngin(saatIni.kecepatanAngin),
            ),
            kanan: KartuInfo(
              ikon: Icons.light_mode_rounded,
              judul: 'Indeks UV',
              nilai: desimal(uv),
              keterangan: 'Maks. hari ini · ${kategoriUv(uv)}',
            ),
          ),
          const SizedBox(height: 12),
          _BarisDuaKartu(
            kiri: KartuInfo(
              ikon: Icons.umbrella_rounded,
              judul: 'Curah hujan',
              nilai: '${desimal(saatIni.curahHujan)} mm',
              keterangan: hariIni == null
                  ? 'Saat ini'
                  : 'Peluang hujan hari ini ${hariIni.peluangHujan}%',
            ),
            kanan: KartuInfo(
              ikon: Icons.wb_twilight_rounded,
              judul: 'Matahari terbit',
              nilai: terbit == null ? '-' : jamMenit(terbit),
              keterangan:
                  terbenam == null ? null : 'Terbenam ${jamMenit(terbenam)}',
            ),
          ),

          const SizedBox(height: 24),
          Text(
            'Sumber data: Open-Meteo.com (CC BY 4.0)\nTarik ke bawah untuk memperbarui',
            textAlign: TextAlign.center,
            style: TextStyle(color: redup, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Dua kartu berdampingan dengan tinggi yang sama.
class _BarisDuaKartu extends StatelessWidget {
  const _BarisDuaKartu({required this.kiri, required this.kanan});

  final Widget kiri;
  final Widget kanan;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: kiri),
          const SizedBox(width: 12),
          Expanded(child: kanan),
        ],
      ),
    );
  }
}
