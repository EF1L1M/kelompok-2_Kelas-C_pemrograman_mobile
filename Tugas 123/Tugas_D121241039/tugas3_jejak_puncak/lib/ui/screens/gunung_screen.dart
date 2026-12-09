import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/gunung.dart';
import '../../services/gunung_service.dart';
import 'gunung_detail_screen.dart';

class GunungScreen extends StatefulWidget {
  final GunungService service;

  const GunungScreen({super.key, required this.service});

  @override
  State<GunungScreen> createState() => _GunungScreenState();
}

class _GunungScreenState extends State<GunungScreen> {
  late Future<List<Gunung>> _futureGunung;
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _kataKunci = '';

  @override
  void initState() {
    super.initState();
    _futureGunung = widget.service.fetchDaftarGunung();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() => _kataKunci = value);

    // Debounce 450ms agar tidak memanggil API setiap 1 huruf diketik
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      setState(() {
        _futureGunung = value.trim().isEmpty
            ? widget.service.fetchDaftarGunung()
            : widget.service.cariGunung(value);
      });
    });
  }

  void _muatUlang({bool paksaRefresh = true}) {
    setState(() {
      _futureGunung = _kataKunci.trim().isEmpty
          ? widget.service.fetchDaftarGunung(paksaRefresh: paksaRefresh)
          : widget.service.cariGunung(_kataKunci);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSearching = _kataKunci.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.terrain_rounded, size: 26),
            SizedBox(width: 8),
            Text(
              'Jejak Puncak',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Perbarui Data Cuaca',
            onPressed: () => _muatUlang(paksaRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // Kolom Pencarian Tetap Terlihat di Atas
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Cari gunung lain (mis. Binaiya, Gamalama, Prau)...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: isSearching
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: colorScheme.surfaceContainerHigh,
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // Keterangan Bagian Daftar
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
            child: Row(
              children: [
                Text(
                  isSearching
                      ? 'Hasil Pencarian "${_kataKunci.trim()}"'
                      : 'Gunung Unggulan Indonesia',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),

          // Daftar Kartu Gunung (Hasil FutureBuilder)
          Expanded(
            child: FutureBuilder<List<Gunung>>(
              future: _futureGunung,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          isSearching
                              ? 'Mencari data gunung & cuaca puncak...'
                              : 'Mengambil profil & cuaca puncak gunung...',
                        ),
                      ],
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_off_rounded, size: 56, color: colorScheme.error),
                          const SizedBox(height: 12),
                          Text(
                            snapshot.error.toString(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 15),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => _muatUlang(paksaRefresh: true),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final daftarGunung = snapshot.data ?? [];
                if (daftarGunung.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Gunung "$_kataKunci" belum tersedia di katalog.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => _muatUlang(paksaRefresh: true),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: daftarGunung.length,
                    itemBuilder: (context, index) {
                      final gunung = daftarGunung[index];
                      return _KartuGunung(
                        gunung: gunung,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => GunungDetailScreen(gunung: gunung),
                            ),
                          );
                        },
                      );
                    },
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

class _KartuGunung extends StatelessWidget {
  final Gunung gunung;
  final VoidCallback onTap;

  const _KartuGunung({required this.gunung, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 3,
      color: colorScheme.surfaceContainerHigh,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: 'foto-${gunung.nama}',
              child: SizedBox(
                height: 175,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (gunung.fotoUrl != null)
                      Image.network(
                        gunung.fotoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _BannerFallback(colorScheme: colorScheme),
                      )
                    else
                      _BannerFallback(colorScheme: colorScheme),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.height_rounded, size: 15, color: Colors.lightGreenAccent),
                            const SizedBox(width: 4),
                            Text(
                              '${gunung.ketinggianMdpl.toStringAsFixed(0)} mdpl',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          gunung.nama,
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: colorScheme.primary),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.location_on_rounded, size: 16, color: colorScheme.primary),
                      const SizedBox(width: 4),
                      Text(
                        gunung.provinsi,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _InfoBadge(
                        icon: Icons.thermostat_rounded,
                        label: 'Suhu ${gunung.suhuPuncak.toStringAsFixed(1)}°C',
                      ),
                      _InfoBadge(
                        icon: Icons.air_rounded,
                        label: 'Angin ${gunung.kecepatanAngin.toStringAsFixed(1)} km/j',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Text(
                    gunung.deskripsi,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.45,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Baca selengkapnya',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 15, color: colorScheme.primary),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerFallback extends StatelessWidget {
  final ColorScheme colorScheme;
  const _BannerFallback({required this.colorScheme});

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
          size: 56,
          color: colorScheme.onPrimaryContainer.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colorScheme.onSecondaryContainer),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSecondaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}