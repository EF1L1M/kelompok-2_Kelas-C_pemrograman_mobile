import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/lokasi.dart';
import '../../services/cuaca_service.dart';

/// Halaman pencarian kota (Open-Meteo Geocoding API).
/// Mengembalikan [Lokasi] yang dipilih lewat Navigator.pop.
class CariKotaScreen extends StatefulWidget {
  const CariKotaScreen({super.key, required this.service});

  final CuacaService service;

  @override
  State<CariKotaScreen> createState() => _CariKotaScreenState();
}

class _CariKotaScreenState extends State<CariKotaScreen> {
  final _controller = TextEditingController();
  Timer? _jedaKetik;
  String _kataTerakhir = '';
  List<Lokasi> _hasil = const [];
  bool _memuat = false;
  String? _pesanError;

  @override
  void dispose() {
    _jedaKetik?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Menunggu 500 ms setelah pengguna berhenti mengetik (debounce),
  /// supaya API tidak dipanggil di setiap huruf.
  void _saatMengetik(String teks) {
    _jedaKetik?.cancel();
    _jedaKetik = Timer(const Duration(milliseconds: 500), () => _cari(teks));
    setState(() {}); // perbarui tombol hapus & daftar kota populer
  }

  Future<void> _cari(String teks) async {
    final kata = teks.trim();
    _kataTerakhir = kata;
    if (kata.length < 2) {
      setState(() {
        _hasil = const [];
        _memuat = false;
        _pesanError = null;
      });
      return;
    }

    setState(() {
      _memuat = true;
      _pesanError = null;
    });
    try {
      final hasil = await widget.service.cariLokasi(kata);
      // Abaikan jawaban lama bila pengguna sudah mengetik kata lain
      if (!mounted || kata != _kataTerakhir) return;
      setState(() {
        _hasil = hasil;
        _memuat = false;
      });
    } catch (e) {
      if (!mounted || kata != _kataTerakhir) return;
      setState(() {
        _pesanError = e.toString();
        _memuat = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sedangMencari = _controller.text.trim().length >= 2;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _saatMengetik,
          onSubmitted: _cari,
          decoration: InputDecoration(
            hintText: 'Cari kota, mis. Makassar',
            border: InputBorder.none,
            suffixIcon: _controller.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _controller.clear();
                      _saatMengetik('');
                    },
                  ),
          ),
        ),
      ),
      body: sedangMencari ? _buildHasil() : _buildKotaPopuler(),
    );
  }

  Widget _buildKotaPopuler() {
    return ListView(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Kota populer',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
        for (final kota in kotaPopuler) _TileLokasi(lokasi: kota),
      ],
    );
  }

  Widget _buildHasil() {
    if (_memuat) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_pesanError != null) {
      return _PesanTengah(
        ikon: Icons.wifi_off_rounded,
        teks: _pesanError!,
      );
    }
    if (_hasil.isEmpty) {
      return _PesanTengah(
        ikon: Icons.location_off_rounded,
        teks: 'Kota "${_controller.text.trim()}" tidak ditemukan.',
      );
    }
    return ListView.builder(
      itemCount: _hasil.length,
      itemBuilder: (context, index) => _TileLokasi(lokasi: _hasil[index]),
    );
  }
}

class _TileLokasi extends StatelessWidget {
  const _TileLokasi({required this.lokasi});

  final Lokasi lokasi;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.location_city_rounded),
      title: Text(lokasi.nama),
      subtitle: lokasi.keterangan.isEmpty ? null : Text(lokasi.keterangan),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => Navigator.of(context).pop(lokasi),
    );
  }
}

class _PesanTengah extends StatelessWidget {
  const _PesanTengah({required this.ikon, required this.teks});

  final IconData ikon;
  final String teks;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 48),
            const SizedBox(height: 12),
            Text(teks, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
