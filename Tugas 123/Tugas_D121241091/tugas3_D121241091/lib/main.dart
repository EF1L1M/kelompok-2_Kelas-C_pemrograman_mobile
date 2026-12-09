// =============================================================================
// Tugas 3 - Aplikasi Mobile Cuaca dengan REST API
// Nama : Andika Fauzan Sunarko
// NIM  : D121241091
//
// "Cuaca Kita" menampilkan cuaca terkini, prakiraan 24 jam, dan prakiraan
// 7 hari untuk kota mana pun, memakai Open-Meteo API (gratis, tanpa API key).
// =============================================================================

import 'package:flutter/material.dart';

import 'services/cuaca_service.dart';
import 'ui/screens/beranda_screen.dart';

void main() {
  runApp(const CuacaApp());
}

class CuacaApp extends StatelessWidget {
  const CuacaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cuaca Kita',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E7FD8),
          brightness: Brightness.dark,
        ),
      ),
      home: BerandaScreen(service: CuacaService()),
    );
  }
}
