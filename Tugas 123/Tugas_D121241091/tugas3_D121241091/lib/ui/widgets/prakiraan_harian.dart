import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/cuaca.dart';
import '../../utils/format.dart';
import '../../utils/kondisi_cuaca.dart';
import 'kartu_kaca.dart';

/// Daftar prakiraan 7 hari dengan bar rentang suhu (min - maks).
class PrakiraanHarianList extends StatelessWidget {
  const PrakiraanHarianList({
    super.key,
    required this.daftar,
    required this.acuan,
  });

  final List<PrakiraanHarian> daftar;

  /// Tanggal hari ini di lokasi (untuk label "Hari ini" / "Besok").
  final DateTime acuan;

  @override
  Widget build(BuildContext context) {
    final redup = Colors.white.withValues(alpha: 0.75);
    final suhuTerendah = daftar.map((h) => h.suhuMin).fold<double>(
          double.infinity,
          math.min,
        );
    final suhuTertinggi = daftar.map((h) => h.suhuMaks).fold<double>(
          -double.infinity,
          math.max,
        );

    return KartuKaca(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_rounded, size: 18, color: redup),
              const SizedBox(width: 6),
              Text(
                'PRAKIRAAN 7 HARI',
                style: TextStyle(
                  color: redup,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final hari in daftar)
            _BarisHari(
              hari: hari,
              label: labelHari(hari.tanggal, acuan),
              suhuTerendah: suhuTerendah,
              suhuTertinggi: suhuTertinggi,
            ),
        ],
      ),
    );
  }
}

class _BarisHari extends StatelessWidget {
  const _BarisHari({
    required this.hari,
    required this.label,
    required this.suhuTerendah,
    required this.suhuTertinggi,
  });

  final PrakiraanHarian hari;
  final String label;
  final double suhuTerendah;
  final double suhuTertinggi;

  @override
  Widget build(BuildContext context) {
    final kondisi = KondisiCuaca.dariKode(hari.kodeCuaca);
    final redup = Colors.white.withValues(alpha: 0.75);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Icon(kondisi.ikon, color: Colors.white, size: 22),
          ),
          SizedBox(
            width: 40,
            child: Text(
              hari.peluangHujan >= 20 ? '${hari.peluangHujan}%' : '',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF9FDBFF),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 34,
            child: Text(
              suhu(hari.suhuMin),
              textAlign: TextAlign.right,
              style: TextStyle(color: redup, fontSize: 15),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _BarSuhu(
              min: hari.suhuMin,
              maks: hari.suhuMaks,
              batasBawah: suhuTerendah,
              batasAtas: suhuTertinggi,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 34,
            child: Text(
              suhu(hari.suhuMaks),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bar horizontal yang menunjukkan posisi suhu min-maks hari itu
/// dibandingkan rentang suhu seminggu.
class _BarSuhu extends StatelessWidget {
  const _BarSuhu({
    required this.min,
    required this.maks,
    required this.batasBawah,
    required this.batasAtas,
  });

  final double min;
  final double maks;
  final double batasBawah;
  final double batasAtas;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 6,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final lebarTotal = constraints.maxWidth;
          final rentang = (batasAtas - batasBawah) < 0.1
              ? 1.0
              : (batasAtas - batasBawah);
          final lebarMinimal = math.min(6.0, lebarTotal);
          final lebar = ((maks - min) / rentang * lebarTotal)
              .clamp(lebarMinimal, lebarTotal);
          final kiri = ((min - batasBawah) / rentang * lebarTotal)
              .clamp(0.0, lebarTotal - lebar);

          return Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Positioned(
                left: kiri,
                width: lebar,
                top: 0,
                bottom: 0,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF8FD3FF), Color(0xFFFFC56E)],
                    ),
                    borderRadius: BorderRadius.all(Radius.circular(3)),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
