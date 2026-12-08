import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_ai/firebase_ai.dart';
import 'receipt_text_parser.dart';

// ============================================================================
// AI RECEIPT READER — Gemini via Firebase AI Logic (Gemini Developer API)
// Penanggung Jawab: Andika Fauzan Sunarko (D121241091)
//
// - GRATIS: memakai "free tier" Gemini Developer API pada paket Spark Firebase.
// - AMAN: tidak ada API key di kode aplikasi. Akses Gemini dikelola Firebase
//   (aktifkan di Firebase Console -> AI Logic -> Get started -> Gemini Developer API).
// - Output dipaksa berupa JSON terstruktur (responseSchema) dengan skema yang
//   SAMA seperti parser OCR, sehingga tetap lewat pipeline Isolate yang ada.
// - Bila AI gagal (kuota habis, offline, belum diaktifkan), aplikasi otomatis
//   kembali ke OCR on-device (ML Kit Android / Tesseract.js Web).
//
// Konfigurasi opsional saat run/build:
//   --dart-define=AI_RECEIPT=false             (matikan AI, pakai OCR saja)
//   --dart-define=GEMINI_MODEL=gemini-2.5-flash (ganti model utama)
// ============================================================================

class AiReceiptReader {
  const AiReceiptReader();

  static const bool enabled =
      bool.fromEnvironment('AI_RECEIPT', defaultValue: true);

  /// Model utama & cadangan aktif di Firebase AI Logic (Gemini Developer API).
  static const String primaryModel =
      String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-2.5-flash');
  static const String fallbackModel = 'gemini-2.5-flash-lite';

  static const Duration timeout = Duration(seconds: 15);

  static const Set<String> supportedCurrencies = {
    'IDR',
    'USD',
    'SGD',
    'EUR',
    'JPY',
    'MYR',
  };

  static final Schema _responseSchema = Schema.object(
    properties: {
      'is_receipt': Schema.boolean(
        description: 'true bila foto adalah struk / nota / invoice pembelian',
      ),
      'merchant_title': Schema.string(
        description: 'Nama toko / restoran / merchant',
      ),
      'currency': Schema.string(
        description: 'Kode mata uang ISO 4217, mis. IDR, USD, SGD',
      ),
      'items': Schema.array(
        items: Schema.object(
          properties: {
            'name': Schema.string(description: 'Nama item seperti di struk'),
            'qty': Schema.integer(description: 'Jumlah, minimal 1'),
            'unit_price': Schema.number(
              description: 'Harga SATUAN dalam mata uang struk',
            ),
          },
        ),
      ),
      'tax': Schema.number(description: 'Total pajak yang ditambahkan'),
      'service': Schema.number(description: 'Total service charge'),
      'discount': Schema.number(description: 'Total diskon (angka positif)'),
      'printed_subtotal': Schema.number(
        description: 'Subtotal tercetak sebelum pajak/service',
        nullable: true,
      ),
    },
    optionalProperties: ['printed_subtotal'],
  );

  static const String _prompt = '''
Kamu membaca foto struk belanja / restoran / invoice. Ekstrak data PERSIS seperti tercetak, jangan mengarang.

Aturan:
- items: setiap barang / makanan / minuman yang dibeli.
  - name: nama item seperti di struk (rapikan huruf besar-kecil seperlunya).
  - qty: jumlah (bilangan bulat, minimal 1).
  - unit_price: harga SATUAN dalam mata uang struk. Jika struk hanya mencetak total per baris, bagi dengan qty.
- JANGAN masukkan baris subtotal, total, pajak, service, diskon, pembayaran (tunai, kartu, QRIS, e-wallet), kembalian, atau pembulatan sebagai item.
- tax: total pajak (PB1 / PPN / Tax / VAT) yang DITAMBAHKAN ke tagihan. Isi 0 jika pajak sudah termasuk harga (mis. "harga termasuk PPN").
- service: total service charge (0 bila tidak ada).
- discount: total seluruh diskon / potongan / promo / voucher sebagai angka POSITIF, termasuk diskon per item (0 bila tidak ada).
- printed_subtotal: subtotal tercetak sebelum pajak & service, atau null bila tidak ada.
- currency: kode ISO 4217. Rupiah = IDR. Tulis angka tanpa pemisah ribuan (Rp62.000 -> 62000, \$4.85 -> 4.85).
- merchant_title: nama toko / restoran.
- is_receipt: false jika foto bukan struk; dalam kasus itu items kosong.
''';

  /// Membaca foto struk (JPEG) dengan Gemini. Mengembalikan payload JSON
  /// berskema sama dengan parser OCR. Melempar exception bila gagal.
  Future<Map<String, dynamic>> read(Uint8List jpegBytes) async {
    Object? lastError;
    final models = {primaryModel, fallbackModel};

    for (final modelName in models) {
      try {
        final model = FirebaseAI.googleAI().generativeModel(
          model: modelName,
          generationConfig: GenerationConfig(
            responseMimeType: 'application/json',
            responseSchema: _responseSchema,
            temperature: 0,
          ),
        );

        final response = await model.generateContent([
          Content.multi([
            TextPart(_prompt),
            InlineDataPart('image/jpeg', jpegBytes),
          ]),
        ]).timeout(timeout);

        final text = response.text;
        if (text == null || text.trim().isEmpty) {
          throw const FormatException('AI tidak mengembalikan data struk.');
        }

        final decoded = jsonDecode(text);
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('Format jawaban AI tidak dikenali.');
        }
        if (decoded['is_receipt'] == false) {
          throw const FormatException(
            'Foto tidak terlihat seperti struk. Coba foto ulang strukmu.',
          );
        }
        return normalizePayload(decoded, engine: 'Gemini AI ($modelName)');
      } on FormatException {
        rethrow; // jawaban AI jelas (bukan struk / kosong) -> jangan coba model lain
      } catch (e) {
        lastError = e;
        // Jika Firebase AI Logic belum diaktifkan / akses ditolak / offline,
        // langsung hentikan agar segera fallback ke OCR lokal tanpa menunggu model ke-2.
        final msg = e.toString().toLowerCase();
        if (msg.contains('firebasevertexai') ||
            msg.contains('api has not been used') ||
            msg.contains('permission') ||
            msg.contains('unauthorized') ||
            msg.contains('socket') ||
            msg.contains('failed host lookup') ||
            msg.contains('network')) {
          break;
        }
      }
    }
    throw lastError ?? StateError('AI tidak tersedia.');
  }

  /// Menyaring & merapikan jawaban AI (fungsi murni, diuji di unit test).
  static Map<String, dynamic> normalizePayload(
    Map<String, dynamic> raw, {
    required String engine,
  }) {
    double num0(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return ReceiptTextParser.parseAmount(v) ?? 0;
      return 0;
    }

    var currency = ((raw['currency'] as String?) ?? 'IDR').trim().toUpperCase();
    if (currency == 'RP') currency = 'IDR';
    if (!supportedCurrencies.contains(currency)) currency = 'IDR';
    final isIdr = currency == 'IDR';

    final rawItems = raw['items'];
    final items = <Map<String, dynamic>>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is! Map) continue;
        final name = (entry['name']?.toString() ?? '').trim();
        final qtyRaw = num0(entry['qty']).round();
        final qty = qtyRaw < 1 ? 1 : qtyRaw;
        var unitPrice = num0(entry['unit_price']).abs();
        if (isIdr) unitPrice = unitPrice.roundToDouble();
        if (name.isEmpty || unitPrice <= 0) continue;
        items.add({'name': name, 'qty': qty, 'unit_price': unitPrice});
      }
    }

    final title = (raw['merchant_title']?.toString() ?? '').trim();
    final printed = raw['printed_subtotal'];

    return {
      'engine': engine,
      'merchant_title': title.isEmpty ? ReceiptTextParser.defaultTitle : title,
      'currency': currency,
      'items': items,
      'tax': num0(raw['tax']).abs(),
      'service': num0(raw['service']).abs(),
      'discount': num0(raw['discount']).abs(),
      'printed_subtotal': printed == null ? null : num0(printed),
    };
  }
}
