import 'package:flutter/material.dart';
import '../../models/gunung.dart';

class GunungDetailScreen extends StatelessWidget {
  final Gunung gunung;

  const GunungDetailScreen({super.key, required this.gunung});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                gunung.nama,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(blurRadius: 8, color: Colors.black87)],
                ),
              ),
              background: Hero(
                tag: 'foto-${gunung.nama}',
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (gunung.fotoUrl != null)
                      Image.network(
                        gunung.fotoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _PlaceholderBanner(colorScheme: colorScheme),
                      )
                    else
                      _PlaceholderBanner(colorScheme: colorScheme),
                    // Gradasi gelap di bagian bawah agar judul terbaca jelas
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black87],
                          stops: [0.5, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Lokasi Provinsi
                  Row(
                    children: [
                      Icon(Icons.location_on, color: colorScheme.primary, size: 20),
                      const SizedBox(width: 6),
                      Text(
                        gunung.provinsi,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Kartu Statistik Puncak (Elevasi, Suhu, Angin)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _StatItem(
                          icon: Icons.height,
                          label: 'Ketinggian',
                          value: '${gunung.ketinggianMdpl.toStringAsFixed(0)} mdpl',
                        ),
                        _DividerVertikal(color: colorScheme.outlineVariant),
                        _StatItem(
                          icon: Icons.thermostat,
                          label: 'Suhu Puncak',
                          value: '${gunung.suhuPuncak.toStringAsFixed(1)}°C',
                        ),
                        _DividerVertikal(color: colorScheme.outlineVariant),
                        _StatItem(
                          icon: Icons.air,
                          label: 'Kecepatan Angin',
                          value: '${gunung.kecepatanAngin.toStringAsFixed(1)} km/j',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Judul & Deskripsi Lengkap
                  Text(
                    'Tentang Gunung',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    gunung.deskripsi,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      height: 1.65,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        Icon(icon, color: colorScheme.primary, size: 24),
        const SizedBox(height: 6),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _DividerVertikal extends StatelessWidget {
  final Color color;
  const _DividerVertikal({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(height: 36, width: 1, color: color.withValues(alpha: 0.4));
  }
}

class _PlaceholderBanner extends StatelessWidget {
  final ColorScheme colorScheme;
  const _PlaceholderBanner({required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primaryContainer,
            colorScheme.surfaceContainerHighest,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.terrain_rounded,
          size: 72,
          color: colorScheme.onPrimaryContainer.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}