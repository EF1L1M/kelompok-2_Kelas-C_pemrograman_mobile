import 'package:flutter/material.dart';
import 'services/gunung_service.dart';
import 'ui/screens/gunung_screen.dart';

void main() {
  runApp(const MountainTrackerApp());
}

class MountainTrackerApp extends StatelessWidget {
  const MountainTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jejak Puncak',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32), // Hijau rimba/pegunungan
          brightness: Brightness.dark,
        ),
      ),
      home: GunungScreen(service: GunungService()),
    );
  }
}