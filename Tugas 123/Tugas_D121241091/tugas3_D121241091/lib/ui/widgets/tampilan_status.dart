import 'package:flutter/material.dart';

/// Tampilan saat data cuaca sedang dimuat.
class TampilanMemuat extends StatelessWidget {
  const TampilanMemuat({super.key, required this.namaKota});

  final String namaKota;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: Colors.white),
          const SizedBox(height: 16),
          Text(
            'Mengambil cuaca $namaKota...',
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

/// Tampilan saat terjadi kesalahan, dengan tombol coba lagi.
class TampilanError extends StatelessWidget {
  const TampilanError({
    super.key,
    required this.pesan,
    required this.onCobaLagi,
    required this.onGantiKota,
  });

  final String pesan;
  final VoidCallback onCobaLagi;
  final VoidCallback onGantiKota;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 56, color: Colors.white),
            const SizedBox(height: 16),
            const Text(
              'Gagal memuat cuaca',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onCobaLagi,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onGantiKota,
              icon: const Icon(Icons.search_rounded, color: Colors.white),
              label: const Text(
                'Pilih kota lain',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
