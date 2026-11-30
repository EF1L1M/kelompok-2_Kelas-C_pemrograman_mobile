import 'dart:io';
import 'dart:typed_data';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';
import 'receipt_text_parser.dart';

// ============================================================================
// OCR ANDROID: Google ML Kit Text Recognition (on-device, model Latin bawaan)
// Penanggung Jawab: Andika Fauzan Sunarko (D121241091)
// Tidak butuh internet maupun server, sehingga cocok untuk demo localhost.
// ============================================================================

const String ocrEngineName = 'Google ML Kit Text Recognition (on-device)';

Future<List<String>> recognizeReceiptRows(Uint8List imageBytes) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    throw UnsupportedError(
      'Pindai struk hanya tersedia di Android dan Chrome (Web).',
    );
  }

  // ML Kit membaca JPEG paling andal dari file, jadi simpan sementara di cache.
  final Directory tempDir = await getTemporaryDirectory();
  final File tempFile = File(
    '${tempDir.path}/bagitigakan_struk_${DateTime.now().microsecondsSinceEpoch}.jpg',
  );
  await tempFile.writeAsBytes(imageBytes, flush: true);

  final TextRecognizer recognizer =
      TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final RecognizedText recognized =
        await recognizer.processImage(InputImage.fromFilePath(tempFile.path));

    // ML Kit memecah kolom nama & harga ke blok berbeda -> susun ulang per baris.
    final fragments = recognized.blocks
        .expand((block) => block.lines)
        .map(
          (line) => OcrTextFragment(
            text: line.text,
            left: line.boundingBox.left,
            top: line.boundingBox.top,
            bottom: line.boundingBox.bottom,
          ),
        )
        .toList();
    return groupFragmentsIntoRows(fragments);
  } finally {
    await recognizer.close();
    if (await tempFile.exists()) {
      await tempFile.delete();
    }
  }
}
