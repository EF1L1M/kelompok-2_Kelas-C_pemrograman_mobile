// ============================================================================
// RECEIPT TEXT RECOGNIZER (FR-03) — Conditional Import per Platform
// Penanggung Jawab: Andika Fauzan Sunarko (D121241091)
//
// Satu API untuk semua platform:
//   Future<List<String>> recognizeReceiptRows(Uint8List jpegBytes)
//   String ocrEngineName
//
// - Android / iOS  -> Google ML Kit Text Recognition (on-device, tanpa internet)
// - Web (Chrome)   -> Tesseract.js (open-source, dimuat dari CDN di web/index.html)
// - Lainnya        -> stub yang melempar UnsupportedError
// ============================================================================

export 'receipt_text_recognizer_stub.dart'
    if (dart.library.js_interop) 'receipt_text_recognizer_web.dart'
    if (dart.library.io) 'receipt_text_recognizer_mlkit.dart';
