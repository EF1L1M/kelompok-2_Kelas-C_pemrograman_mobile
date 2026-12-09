import 'package:flutter/material.dart';

import '../../models/cuaca.dart';
import '../../utils/format.dart';
import '../../utils/kondisi_cuaca.dart';
import 'kartu_kaca.dart';

/// Daftar horizontal prakiraan 24 jam ke depan.
class PrakiraanPerJam extends StatelessWidget {
  const PrakiraanPerJam({super.key, required this.daftar});

  final List<PrakiraanJam> daftar;

  @override
  Widget build(BuildContext context) {
    final redup = Colors.white.withValues(alpha: 0.75);
    return KartuKaca(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, size: 18, color: redup),
                const SizedBox(width: 6),
                Text(
                  '24 JAM KE DEPAN',
                  style: TextStyle(
                    color: redup,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: daftar.length,
              separatorBuilder: (_, __) => const SizedBox(width: 4),
              itemBuilder: (context, index) {
                final jam = daftar[index];
                final kondisi =
                    KondisiCuaca.dariKode(jam.kodeCuaca, siang: jam.siang);
                return SizedBox(
                  width: 62,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        index == 0 ? 'Kini' : jamMenit(jam.waktu),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight:
                              index == 0 ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      Icon(kondisi.ikon, color: Colors.white, size: 26),
                      Text(
                        jam.peluangHujan > 0 ? '${jam.peluangHujan}%' : '',
                        style: const TextStyle(
                          color: Color(0xFF9FDBFF),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        suhu(jam.suhu),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
