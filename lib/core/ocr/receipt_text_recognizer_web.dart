import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

// ============================================================================
// OCR WEB (CHROME): Tesseract.js 7 via dart:js_interop
// Penanggung Jawab: Andika Fauzan Sunarko (D121241091)
// Library dimuat dari CDN jsDelivr di web/index.html, dan data bahasa Inggris
// (~ beberapa MB) diunduh saat pindai pertama -> butuh koneksi internet.
// ============================================================================

const String ocrEngineName = 'Tesseract.js 7 (Web, open-source)';

@JS('Tesseract')
external _TesseractGlobal? get _tesseractGlobal;

extension type _TesseractGlobal._(JSObject _) implements JSObject {
  external JSPromise<_TesseractWorker> createWorker(JSString langs);
}

extension type _TesseractWorker._(JSObject _) implements JSObject {
  external JSPromise<_RecognizeResult> recognize(JSString image);
}

extension type _RecognizeResult._(JSObject _) implements JSObject {
  external _RecognizeData get data;
}

extension type _RecognizeData._(JSObject _) implements JSObject {
  external JSString get text;
}

// Worker dipakai ulang agar pindai berikutnya tidak memuat model lagi.
Future<_TesseractWorker>? _workerFuture;

Future<List<String>> recognizeReceiptRows(Uint8List imageBytes) async {
  final _TesseractGlobal? tesseract = _tesseractGlobal;
  if (tesseract == null) {
    throw UnsupportedError(
      'Library OCR (Tesseract.js) belum termuat. Pastikan internet aktif, '
      'lalu muat ulang halaman.',
    );
  }

  // Gunakan bahasa Indonesia + Inggris agar nama menu lokal jauh lebih akurat,
  // dengan fallback ke 'eng' bila unduhan model 'ind' gagal.
  final Future<_TesseractWorker> workerFuture = _workerFuture ??= tesseract
      .createWorker('ind+eng'.toJS)
      .toDart
      .catchError((_) => tesseract.createWorker('eng'.toJS).toDart);
  final _TesseractWorker worker;
  try {
    worker = await workerFuture;
  } catch (_) {
    _workerFuture = null; // izinkan coba lagi bila unduhan model gagal
    rethrow;
  }

  final String dataUrl = 'data:image/jpeg;base64,${base64Encode(imageBytes)}';
  final _RecognizeResult result = await worker.recognize(dataUrl.toJS).toDart;
  final String text = result.data.text.toDart;

  return const LineSplitter()
      .convert(text)
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();
}
