import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../core/network/api_response.dart';
import '../core/ocr/ai_receipt_reader.dart';
import '../core/ocr/receipt_text_recognizer.dart';
import '../core/utils/isolate_workers.dart';

// ============================================================================
// OPEN-SOURCE API REPOSITORY (FR-03, BR-02, NFR-02, NFR-03, BAB 6 ANGGOTA 2)
// 1. Frankfurter API (Open-Source Kurs Bank Sentral):
//    Endpoint utama sesuai dokumen halaman 2:
//    https://api.frankfurter.dev/v2/rates?base=USD&quotes=IDR
//    Dilengkapi fallback ke v1 (api.frankfurter.app) & cache kurs offline (NFR-03).
// 2. Pindai Struk Nyata (Andika Fauzan Sunarko, D121241091):
//    Foto dari kamera/galeri -> pra-proses di Isolate.run -> OCR on-device
//    (ML Kit di Android, Tesseract.js di Web) -> parser teks di Isolate.run.
// 3. Contoh Struk (Demo): 3 payload JSON siap pakai untuk presentasi saat
//    tidak ada struk fisik. Diberi label "Contoh" agar tidak dikira hasil scan.
// ============================================================================

class ExchangeRateResult {
  final String baseCurrency;
  final String quoteCurrency;
  final double rateToIdr;
  final DateTime rateDate;
  final String sourceEndpoint;

  const ExchangeRateResult({
    required this.baseCurrency,
    required this.quoteCurrency,
    required this.rateToIdr,
    required this.rateDate,
    required this.sourceEndpoint,
  });
}

enum ReceiptPresetType {
  restoJepangIdr('Contoh: Restoran Jepang (IDR)'),
  langgananSaasUsd('Contoh: Langganan Digital (USD)'),
  belanjaKosSgd('Contoh: Belanja & Travel (SGD)');

  final String label;
  const ReceiptPresetType(this.label);
}

class OpenSourceApiRepository {
  // Cache kurs lokal sebagai fallback saat perangkat offline / timeout (NFR-03)
  static final Map<String, double> _cachedRatesToIdr = {
    'IDR': 1.0,
    'USD': 16250.0,
    'SGD': 12120.0,
    'EUR': 17180.0,
    'JPY': 106.5,
    'MYR': 3680.0,
  };

  /// Mengambil kurs mata uang ke IDR dari Frankfurter API (Open-Source)
  /// Sesuai catatan kepatuhan Halaman 2:
  /// Endpoint terkini: https://api.frankfurter.dev/v2/rates?base=USD&quotes=IDR
  Future<ApiResponse<ExchangeRateResult>> fetchExchangeRateToIdr(
    String baseCurrency,
  ) async {
    final code = baseCurrency.trim().toUpperCase();
    if (code == 'IDR') {
      return ApiSuccess(
        data: ExchangeRateResult(
          baseCurrency: 'IDR',
          quoteCurrency: 'IDR',
          rateToIdr: 1.0,
          rateDate: DateTime.now(),
          sourceEndpoint: 'Rupiah (tanpa konversi)',
        ),
      );
    }

    final Stopwatch sw = Stopwatch()..start();

    // 1. Coba panggil Frankfurter API v2 sesuai spesifikasi dokumen Halaman 2
    final Uri v2Uri = Uri.parse(
      'https://api.frankfurter.dev/v2/rates?base=$code&quotes=IDR',
    );

    try {
      final response = await http
          .get(v2Uri)
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);
        double? parsedRate;
        DateTime parsedDate = DateTime.now();

        // Frankfurter v2 mengembalikan list objek rate atau map tergantung query
        if (decoded is List && decoded.isNotEmpty) {
          final first = decoded.first as Map<String, dynamic>;
          parsedRate = (first['rate'] as num?)?.toDouble();
          final dateStr = first['date'] as String?;
          if (dateStr != null) {
            parsedDate = DateTime.tryParse(dateStr) ?? DateTime.now();
          }
        } else if (decoded is Map<String, dynamic>) {
          final rates = decoded['rates'] as Map<String, dynamic>?;
          parsedRate = (rates?['IDR'] as num?)?.toDouble();
          final dateStr = decoded['date'] as String?;
          if (dateStr != null) {
            parsedDate = DateTime.tryParse(dateStr) ?? DateTime.now();
          }
        }

        if (parsedRate != null && parsedRate > 0) {
          _cachedRatesToIdr[code] = parsedRate;
          sw.stop();
          return ApiSuccess(
            data: ExchangeRateResult(
              baseCurrency: code,
              quoteCurrency: 'IDR',
              rateToIdr: parsedRate,
              rateDate: parsedDate,
              sourceEndpoint: 'Kurs hari ini',
            ),
            executionTimeMs: sw.elapsedMilliseconds,
          );
        }
      }
    } catch (_) {
      // Lanjut ke fallback cache di bawah (NFR-03)
    }

    // 2. Fallback kurs cache lokal (NFR-03: Keandalan saat offline/kuota API)
    sw.stop();
    final fallbackRate = _cachedRatesToIdr[code] ?? 16000.0;
    return ApiSuccess(
      data: ExchangeRateResult(
        baseCurrency: code,
        quoteCurrency: 'IDR',
        rateToIdr: fallbackRate,
        rateDate: DateTime.now(),
        sourceEndpoint: 'Kurs cadangan (offline)',
      ),
      isFromFallbackCache: true,
      executionTimeMs: sw.elapsedMilliseconds,
    );
  }

  /// Pindai Struk Nyata dari foto kamera / galeri (FR-03, NFR-02, UFD-3a).
  /// 1. Pra-proses foto (orientasi, resize, grayscale, JPEG) di `Isolate.run`.
  /// 2. Baca struk dengan AI Gemini (Firebase AI Logic, gratis) — paling akurat.
  /// 3. Bila AI gagal/tidak aktif: OCR on-device ML Kit (Android) / Tesseract.js
  ///    (Web), lalu parsing teks di `Isolate.run`.
  Future<ApiResponse<ParsedReceiptDraft>> scanReceiptImage(
    Uint8List imageBytes, {
    bool allowAi = true,
  }) async {
    final Stopwatch sw = Stopwatch()..start();
    try {
      final Uint8List preparedBytes =
          await IsolateWorkers.compressReceiptImageInIsolate(imageBytes);

      // Langkah 2: AI Gemini (opsional — menghormati preferensi Pengaturan)
      String aiFallbackNote = '';
      if (allowAi && AiReceiptReader.enabled) {
        try {
          final payload = await _aiReader.read(preparedBytes);
          final ParsedReceiptDraft aiDraft =
              await IsolateWorkers.parseOcrJsonInIsolate(
            rawJsonPayload: jsonEncode(payload),
            compressedSizeBytes: preparedBytes.length,
          );
          if (aiDraft.items.isNotEmpty) {
            sw.stop();
            return ApiSuccess(
              data: aiDraft,
              executionTimeMs: sw.elapsedMilliseconds,
            );
          }
          aiFallbackNote = 'AI tidak menemukan item';
        } on FormatException catch (e) {
          // AI yakin foto bukan struk / kosong -> tidak perlu OCR cadangan.
          return ApiFailure(errorMessage: e.message);
        } catch (e) {
          aiFallbackNote = _describeAiError(e);
        }
      }

      // Langkah 3: OCR cadangan on-device
      final List<String> rows = await recognizeReceiptRows(preparedBytes);
      if (rows.isEmpty) {
        return const ApiFailure(
          errorMessage:
              'Tidak ada teks yang terbaca. Pastikan struk terang, tidak buram, '
              'dan memenuhi layar, lalu coba lagi.',
        );
      }

      final ParsedReceiptDraft draft =
          await IsolateWorkers.parseReceiptTextInIsolate(
        rows: rows,
        compressedSizeBytes: preparedBytes.length,
        engineName: ocrEngineName,
      );
      if (draft.items.isEmpty) {
        return ApiFailure(
          errorMessage:
              'Teks struk terbaca (${rows.length} baris), tetapi tidak ada item '
              'berharga yang dikenali. Foto ulang lebih dekat atau isi item manual.',
        );
      }

      sw.stop();
      return ApiSuccess(
        data: aiFallbackNote.isEmpty
            ? draft
            : draft.withFallbackNote(aiFallbackNote),
        executionTimeMs: sw.elapsedMilliseconds,
      );
    } on UnsupportedError catch (e) {
      return ApiFailure(
        errorMessage: e.message ?? 'Pindai struk tidak didukung di perangkat ini.',
      );
    } on FormatException catch (e) {
      return ApiFailure(errorMessage: e.message);
    } on TimeoutException {
      return const ApiFailure(
        errorMessage:
            'Pemindaian struk melebihi batas waktu. Periksa koneksi internetmu atau coba foto ulang lebih dekat.',
      );
    } catch (e, st) {
      debugPrint('scanReceiptImage error: $e\n$st');
      return const ApiFailure(
        errorMessage:
            'Gagal memindai struk. Pastikan foto jelas (JPG/PNG) dan koneksi aktif, lalu coba lagi atau isi item manual.',
      );
    }
  }

  final AiReceiptReader _aiReader = const AiReceiptReader();

  /// Ringkasan singkat penyebab AI gagal untuk ditampilkan di badge.
  static String _describeAiError(Object e) {
    final text = e.toString().toLowerCase();
    if (e is TimeoutException) return 'AI terlalu lama merespons';
    if (text.contains('quota') || text.contains('resource_exhausted')) {
      return 'kuota AI harian habis';
    }
    if (text.contains('firebasevertexai') ||
        text.contains('api has not been used') ||
        text.contains('get started')) {
      return 'Firebase AI Logic belum diaktifkan';
    }
    if (text.contains('not found') || text.contains('is not supported')) {
      return 'model AI tidak tersedia';
    }
    if (text.contains('network') ||
        text.contains('socket') ||
        text.contains('failed host lookup')) {
      return 'tidak ada koneksi internet';
    }
    return 'AI tidak tersedia';
  }

  /// Memuat Contoh Struk (Demo) — bukan hasil OCR, ditandai jelas di UI.
  /// JSON tetap di-decode di `Isolate.run` seperti alur pindai sungguhan.
  Future<ApiResponse<ParsedReceiptDraft>> loadDemoReceipt(
    ReceiptPresetType preset,
  ) async {
    try {
      final String rawJson = _buildDemoReceiptJsonPayload(preset);
      final ParsedReceiptDraft draft =
          await IsolateWorkers.parseOcrJsonInIsolate(
        rawJsonPayload: rawJson,
        compressedSizeBytes: 0,
      );
      return ApiSuccess(data: draft, executionTimeMs: draft.isolateDurationMs);
    } catch (e) {
      return ApiFailure(errorMessage: 'Gagal memuat contoh struk ($e).');
    }
  }

  String _buildDemoReceiptJsonPayload(ReceiptPresetType preset) {
    final Map<String, dynamic> payload = switch (preset) {
      ReceiptPresetType.restoJepangIdr => {
          'engine': 'Contoh Struk (Demo)',
          'merchant_title': 'Marugame Udon & Tempura Kota Kasablanka',
          'currency': 'IDR',
          'items': [
            {'name': 'Niku Udon Regular', 'qty': 2, 'unit_price': 62000},
            {'name': 'Chicken Katsu Curry Udon', 'qty': 1, 'unit_price': 58000},
            {'name': 'Beef Croquette & Ebi Tempura (Sharing)', 'qty': 3, 'unit_price': 18000},
            {'name': 'Cold Ocha Refill', 'qty': 3, 'unit_price': 14000},
          ],
          'tax': 27800, // PB1 10%
          'service': 13900, // Service 5%
          'discount': 15000, // Diskon Promo Mahasiswa
        },
      ReceiptPresetType.langgananSaasUsd => {
          'engine': 'Contoh Struk (Demo)',
          'merchant_title': 'Patungan Claude Pro, Cursor & Vercel (USD)',
          'currency': 'USD',
          'items': [
            {'name': 'Cursor Pro IDE Team Seat', 'qty': 1, 'unit_price': 20.00},
            {'name': 'Claude 3.5 Workspace Shared', 'qty': 1, 'unit_price': 20.00},
            {'name': 'Cloud VPS & Domain Backup', 'qty': 1, 'unit_price': 8.50},
          ],
          'tax': 4.85, // Digital VAT 10% (USD)
          'service': 0.0,
          'discount': 3.35, // Student Promo Credit (USD)
        },
      ReceiptPresetType.belanjaKosSgd => {
          'engine': 'Contoh Struk (Demo)',
          'merchant_title': 'Titip Beli Snack & Adaptor Travel (SGD)',
          'currency': 'SGD',
          'items': [
            {'name': 'Irvins Salted Egg Fish Skin (Sharing)', 'qty': 2, 'unit_price': 9.50},
            {'name': 'GaN Fast Charger 65W Multi-Port', 'qty': 1, 'unit_price': 28.00},
            {'name': 'Kaya Toast Jam Jar Bundle', 'qty': 2, 'unit_price': 6.50},
          ],
          'tax': 5.40, // GST 9% (SGD)
          'service': 0.0,
          'discount': 2.00,
        },
    };
    return jsonEncode(payload);
  }
}
