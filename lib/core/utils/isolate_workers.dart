import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../ocr/receipt_text_parser.dart';

// ============================================================================
// ADVANCE DART: CONCURRENCY / ISOLATE (Isolate.run)
// Penanggung Jawab: Anggota 2 (Tabel 1.3, FR-03, NFR-02, Bab 2.9, UFD-3a)
// Pindai struk nyata: Andika Fauzan Sunarko (D121241091)
//
// Menjalankan pekerjaan komputasi berat di background Isolate terpisah
// agar UI thread utama (60/120 FPS) tidak membeku (jank-free):
// 1. Pra-pemrosesan foto struk sebelum OCR: koreksi orientasi EXIF, resize
//    (sisi terpanjang maks. 1600 px), grayscale, lalu kompres ulang ke JPEG.
// 2. Parsing teks hasil OCR menjadi item, pajak, layanan, dan diskon.
// 3. Decoding JSON contoh struk demo.
// Di Web (Chrome/Edge) `Isolate.run` tidak didukung, sehingga otomatis
// dijalankan di thread utama sebagai fallback.
// ============================================================================

class ParsedReceiptDraft {
  final String merchantTitle;
  final String detectedCurrency;
  final List<ParsedReceiptItem> items;
  final double detectedTaxAmount;
  final double detectedServiceAmount;
  final double detectedDiscountAmount;
  final int isolateDurationMs;
  final int compressedSizeBytes;

  /// Subtotal yang tercetak di struk (bila terbaca) untuk validasi hasil OCR.
  final double? printedSubtotal;

  /// Mesin OCR yang dipakai (Gemini AI, ML Kit, Tesseract.js, atau demo).
  final String engineName;

  /// Alasan AI tidak dipakai (bila hasil berasal dari OCR cadangan).
  final String fallbackNote;

  const ParsedReceiptDraft({
    required this.merchantTitle,
    required this.detectedCurrency,
    required this.items,
    required this.detectedTaxAmount,
    required this.detectedServiceAmount,
    required this.detectedDiscountAmount,
    required this.isolateDurationMs,
    required this.compressedSizeBytes,
    this.printedSubtotal,
    this.engineName = '',
    this.fallbackNote = '',
  });

  bool get isFromAi => engineName.startsWith('Gemini');

  ParsedReceiptDraft withFallbackNote(String note) => ParsedReceiptDraft(
        merchantTitle: merchantTitle,
        detectedCurrency: detectedCurrency,
        items: items,
        detectedTaxAmount: detectedTaxAmount,
        detectedServiceAmount: detectedServiceAmount,
        detectedDiscountAmount: detectedDiscountAmount,
        isolateDurationMs: isolateDurationMs,
        compressedSizeBytes: compressedSizeBytes,
        printedSubtotal: printedSubtotal,
        engineName: engineName,
        fallbackNote: note,
      );

  /// Jumlah (qty x harga satuan) seluruh item hasil baca, dalam mata uang struk.
  double get itemsSubtotal =>
      items.fold<double>(0, (sum, item) => sum + item.qty * item.unitPrice);
}

class ParsedReceiptItem {
  final String name;
  final int qty;
  final double unitPrice;

  const ParsedReceiptItem({
    required this.name,
    required this.qty,
    required this.unitPrice,
  });
}

class IsolateWorkers {
  /// Sisi terpanjang foto setelah resize. 1600 px cukup tajam untuk OCR struk
  /// dan jauh lebih ringan daripada foto kamera asli (4000+ px).
  static const int maxReceiptImageSide = 1600;

  static Uint8List _prepareReceiptImageSync(Uint8List rawBytes) {
    final img.Image? decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      // Format modern seperti HEIC/HEIF/AVIF kadang tidak dikenali decoder
      // pure-Dart, tetapi masih bisa dibaca langsung oleh Gemini AI / ML Kit
      // native Android. Kembalikan byte asli bila tidak kosong.
      if (rawBytes.isEmpty) {
        throw const FormatException(
          'File gambar kosong. Coba ambil ulang atau pilih foto struk lain.',
        );
      }
      return rawBytes;
    }

    // Terapkan orientasi EXIF agar foto dari kamera tidak terbaca miring.
    img.Image image = img.bakeOrientation(decoded);

    final int longestSide =
        image.width > image.height ? image.width : image.height;
    if (longestSide > maxReceiptImageSide) {
      // Interpolasi linear menjaga tepi huruf tetap halus (nearest = bergerigi).
      image = image.width >= image.height
          ? img.copyResize(
              image,
              width: maxReceiptImageSide,
              interpolation: img.Interpolation.linear,
            )
          : img.copyResize(
              image,
              height: maxReceiptImageSide,
              interpolation: img.Interpolation.linear,
            );
    }

    // Pertahankan warna asli tanpa clipping kontras agresif agar tulisan tipis
    // kertas thermal tidak hilang jadi putih polos saat dibaca AI maupun OCR.
    return img.encodeJpg(image, quality: 88);
  }

  static ParsedReceiptDraft _draftFromPayload(
    Map<String, dynamic> decoded, {
    required int compressedSizeBytes,
    required Stopwatch stopwatch,
  }) {
    final String title =
        (decoded['merchant_title'] as String?) ?? ReceiptTextParser.defaultTitle;
    final String currency =
        ((decoded['currency'] as String?) ?? 'IDR').toUpperCase();

    final List<dynamic> rawItems = (decoded['items'] as List<dynamic>?) ?? [];
    final List<ParsedReceiptItem> parsedItems = rawItems
        .map((dynamic entry) {
          final map = entry as Map<String, dynamic>;
          return ParsedReceiptItem(
            name: (map['name'] as String?)?.trim() ?? 'Item Struk',
            qty: (map['qty'] as num?)?.toInt() ?? 1,
            unitPrice: (map['unit_price'] as num?)?.toDouble() ?? 0.0,
          );
        })
        .where((item) => item.unitPrice > 0)
        .toList();

    final double tax = (decoded['tax'] as num?)?.toDouble() ?? 0.0;
    final double service = (decoded['service'] as num?)?.toDouble() ?? 0.0;
    final double discount = (decoded['discount'] as num?)?.toDouble() ?? 0.0;

    stopwatch.stop();
    return ParsedReceiptDraft(
      merchantTitle: title,
      detectedCurrency: currency,
      items: parsedItems,
      detectedTaxAmount: tax,
      detectedServiceAmount: service,
      detectedDiscountAmount: discount,
      isolateDurationMs: stopwatch.elapsedMilliseconds,
      compressedSizeBytes: compressedSizeBytes,
      printedSubtotal: (decoded['printed_subtotal'] as num?)?.toDouble(),
      engineName: (decoded['engine'] as String?) ?? '',
    );
  }

  static ParsedReceiptDraft _parseOcrJsonSync(
    String rawJsonPayload,
    int compressedSizeBytes,
  ) {
    final Stopwatch stopwatch = Stopwatch()..start();
    final Map<String, dynamic> decoded =
        jsonDecode(rawJsonPayload) as Map<String, dynamic>;
    return _draftFromPayload(
      decoded,
      compressedSizeBytes: compressedSizeBytes,
      stopwatch: stopwatch,
    );
  }

  static ParsedReceiptDraft _parseReceiptTextSync(
    List<String> rows,
    int compressedSizeBytes,
    String engineName,
  ) {
    final Stopwatch stopwatch = Stopwatch()..start();
    final payload =
        const ReceiptTextParser().parse(rows, engineName: engineName);
    return _draftFromPayload(
      payload,
      compressedSizeBytes: compressedSizeBytes,
      stopwatch: stopwatch,
    );
  }

  /// Koreksi orientasi, resize, grayscale & kompres foto struk di `Isolate.run`.
  /// Melempar [FormatException] bila byte bukan gambar yang valid.
  static Future<Uint8List> compressReceiptImageInIsolate(
    Uint8List rawBytes,
  ) async {
    try {
      return await Isolate.run(() => _prepareReceiptImageSync(rawBytes));
    } on UnsupportedError {
      // Fallback otomatis saat dijalankan pada platform Web (Chrome / Edge)
      return _prepareReceiptImageSync(rawBytes);
    }
  }

  /// Mengurai baris teks hasil OCR menjadi draft tagihan di `Isolate.run`.
  static Future<ParsedReceiptDraft> parseReceiptTextInIsolate({
    required List<String> rows,
    required int compressedSizeBytes,
    required String engineName,
  }) async {
    try {
      return await Isolate.run(
        () => _parseReceiptTextSync(rows, compressedSizeBytes, engineName),
      );
    } on UnsupportedError {
      // Fallback otomatis saat dijalankan pada platform Web (Chrome / Edge)
      return _parseReceiptTextSync(rows, compressedSizeBytes, engineName);
    }
  }

  /// Decoding & parsing JSON contoh struk demo di dalam `Isolate.run`.
  static Future<ParsedReceiptDraft> parseOcrJsonInIsolate({
    required String rawJsonPayload,
    required int compressedSizeBytes,
  }) async {
    try {
      return await Isolate.run(
        () => _parseOcrJsonSync(rawJsonPayload, compressedSizeBytes),
      );
    } on UnsupportedError {
      // Fallback otomatis saat dijalankan pada platform Web (Chrome / Edge)
      return _parseOcrJsonSync(rawJsonPayload, compressedSizeBytes);
    }
  }
}
