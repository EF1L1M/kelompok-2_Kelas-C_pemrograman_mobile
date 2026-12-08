import 'dart:typed_data';

// Fallback untuk platform tanpa mesin OCR (dipilih lewat conditional import).

const String ocrEngineName = 'Tidak tersedia';

Future<List<String>> recognizeReceiptRows(Uint8List imageBytes) {
  throw UnsupportedError(
    'Pindai struk belum didukung di platform ini. Gunakan Android atau Chrome.',
  );
}
