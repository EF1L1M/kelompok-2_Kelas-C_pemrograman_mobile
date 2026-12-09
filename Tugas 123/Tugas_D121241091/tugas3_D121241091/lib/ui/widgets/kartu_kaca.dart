import 'package:flutter/material.dart';

/// Kartu semi-transparan (efek kaca) di atas latar gradien.
class KartuKaca extends StatelessWidget {
  const KartuKaca({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: child,
    );
  }
}

/// Kartu kecil berisi satu informasi cuaca (mis. kelembapan 78%).
class KartuInfo extends StatelessWidget {
  const KartuInfo({
    super.key,
    required this.ikon,
    required this.judul,
    required this.nilai,
    this.keterangan,
  });

  final IconData ikon;
  final String judul;
  final String nilai;
  final String? keterangan;

  @override
  Widget build(BuildContext context) {
    final redup = Colors.white.withValues(alpha: 0.75);
    return KartuKaca(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 18, color: redup),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  judul.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: redup,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            nilai,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (keterangan != null) ...[
            const SizedBox(height: 2),
            Text(
              keterangan!,
              style: TextStyle(color: redup, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }
}
