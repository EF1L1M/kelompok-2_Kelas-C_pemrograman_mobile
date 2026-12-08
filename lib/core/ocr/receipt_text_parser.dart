// ============================================================================
// RECEIPT TEXT PARSER (FR-03, UFD-3a)
// Penanggung Jawab: Andika Fauzan Sunarko (D121241091)
//
// Mengubah baris teks mentah hasil OCR (ML Kit di Android / Tesseract.js di Web)
// menjadi payload JSON dengan skema yang SAMA seperti contoh struk demo:
//   { merchant_title, currency, items: [{name, qty, unit_price}],
//     tax, service, discount, printed_subtotal }
// sehingga hasilnya bisa langsung masuk ke pipeline `parseOcrJsonInIsolate`.
//
// File ini murni Dart (tanpa Flutter / plugin) agar:
//   1. Bisa dijalankan di dalam `Isolate.run`.
//   2. Bisa diuji dengan unit test tanpa perangkat (test/receipt_text_parser_test.dart).
//
// Catatan: ini parser heuristik. Struk yang buram, miring, atau berformat tidak
// lazim bisa terbaca sebagian — pengguna tetap bisa mengoreksi item secara manual.
// ============================================================================

/// Potongan teks OCR beserta posisinya (dipakai untuk menyusun ulang baris).
class OcrTextFragment {
  final String text;
  final double left;
  final double top;
  final double bottom;

  const OcrTextFragment({
    required this.text,
    required this.left,
    required this.top,
    required this.bottom,
  });

  double get centerY => (top + bottom) / 2;
  double get height => (bottom - top).abs();
}

/// Menyusun ulang potongan teks OCR menjadi baris struk.
///
/// ML Kit sering memisahkan kolom "nama item" dan kolom "harga" ke blok yang
/// berbeda. Fungsi ini menggabungkan potongan yang sejajar secara vertikal
/// (titik tengah Y-nya berdekatan), lalu mengurutkannya dari kiri ke kanan.
List<String> groupFragmentsIntoRows(List<OcrTextFragment> fragments) {
  final sorted = fragments
      .where((f) => f.text.trim().isNotEmpty)
      .toList()
    ..sort((a, b) => a.centerY.compareTo(b.centerY));

  final rows = <List<OcrTextFragment>>[];
  for (final fragment in sorted) {
    if (rows.isNotEmpty && _belongsToRow(rows.last, fragment)) {
      rows.last.add(fragment);
    } else {
      rows.add([fragment]);
    }
  }

  return rows.map((row) {
    final ordered = [...row]..sort((a, b) => a.left.compareTo(b.left));
    return ordered.map((f) => f.text.trim()).join(' ');
  }).toList();
}

/// Potongan dianggap satu baris bila titik tengah Y-nya berselisih kurang dari
/// setengah tinggi teks (dipakai tinggi terkecil agar baris rapat tidak menyatu).
bool _belongsToRow(List<OcrTextFragment> row, OcrTextFragment fragment) {
  final rowCenter = row.fold<double>(0, (s, f) => s + f.centerY) / row.length;
  final rowHeight = row.fold<double>(0, (s, f) => s + f.height) / row.length;
  final minHeight = rowHeight < fragment.height ? rowHeight : fragment.height;
  return (fragment.centerY - rowCenter).abs() <= 0.5 * minHeight;
}

class _NumberToken {
  final double value;
  final int start;
  final int end;

  const _NumberToken(this.value, this.start, this.end);
}

class ReceiptTextParser {
  const ReceiptTextParser();

  static const String defaultTitle = 'Struk Hasil Pindai';

  // --- Pola kata kunci (dicocokkan pada teks huruf kecil) -------------------
  static final RegExp _subtotalRe = RegExp(r'sub\s*-?\s*total|sub\s*ttl');
  static final RegExp _paymentRe = RegExp(
    r'\b(tunai|cash|kembali|kembalian|change|bayar|dibayar|payment|paid|'
    r'debit|kredit|credit|card|kartu|qris|ovo|gopay|go-pay|dana|shopeepay|'
    r'shopee\s*pay|linkaja|edc|transfer)\b',
  );
  static final RegExp _totalRe =
      RegExp(r'\b(grand\s*total|total|ttl|jumlah|amount\s*due)\b');
  static final RegExp _inclusiveRe =
      RegExp(r'\b(incl|include|included|inclusive|termasuk)\b');
  static final RegExp _roundingRe = RegExp(r'pembulatan|rounding');
  static final RegExp _taxRe =
      RegExp(r'\b(pajak|tax|ppn|pb\s*1|pbjt|vat|gst)\b');
  static final RegExp _serviceRe = RegExp(
    r'\b(service|servis|svc|layanan|sc)\b|s/c|srv\s*chg',
  );
  static final RegExp _discountRe = RegExp(
    r'\b(disc|diskon|discount|potongan|promo|voucher|hemat|cashback)\b',
  );
  static final RegExp _noiseRe = RegExp(
    r'\b(telp|tlp|phone|npwp|alamat|kasir|cashier|waiter|meja|table|'
    r'struk|nota|receipt|invoice|terima\s*kasih|thank|www|wifi|password|'
    r'pax|guest|tamu|dpp|member|poin|point|order\s*no|no\.?\s*order|'
    r'trx|transaksi|lantai|blok|ruko|kode\s*pos|'
    r'appr|approval|trace|batch|rrn|stan|terminal|merchant\s*id|'
    r'auth\s*code|bca|bri|bni|mandiri|permata|cimb|visa|mastercard|jcb|amex|'
    r'instagram|whatsapp|antrian|queue|check\s*no|bill\s*no|outlet|cabang|'
    r'branch|selamat\s*datang|kembali\s*lagi|follow\s*us|call\s*center|'
    r'customer\s*care|hotline|tiktok)\b|'
    r'\b(ref|mid|tid|aid|ig|wa)\s*[:#.]|'
    r'jl\.|lt\.|kec\.|kel\.|kab\.|\.com|http',
  );
  static final RegExp _phoneOrTimeRangeRe = RegExp(
    r'(?:\+?62|08\d|02\d)[\d\-\s]{6,}|'
    r'\b\d{1,2}[.:]\d{2}\s*[-–]\s*\d{1,2}[.:]\d{2}\b',
  );
  static final RegExp _dateTimeRe = RegExp(
    r'\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4}|\b\d{1,2}:\d{2}\b',
  );

  static const Set<String> _itemStopwords = {
    'no',
    'id',
    'tgl',
    'tanggal',
    'jam',
    'qty',
    'pcs',
    'item',
    'items',
    'menu',
    'harga',
    'price',
    'amount',
    'bank',
    'card',
    'store',
    'toko',
    'pos',
    'bill',
    'nota',
    'struk',
    'subtotal',
    'total',
    'tunai',
    'cash',
    'qris',
    'kembali',
    'bayar',
    'diskon',
    'pajak',
    'ppn',
    'service',
    'kasir',
    'meja',
    'order',
    'ref',
    'trace',
    'batch',
    'appr',
    'auth',
    'kode',
    'code',
  };

  // --- Pola angka & jumlah ---------------------------------------------------
  static final RegExp _numberRe = RegExp(r'\d[\d.,]*');
  static final RegExp _rawBarcodeRe = RegExp(r'^\d{8,}$');
  static final RegExp _qtyTimesPriceRe =
      RegExp(r'(\d{1,3})\s*[xX×*]\s*@?\s*(\d[\d.,]*)');
  static final RegExp _qtyAtPriceRe = RegExp(r'(\d{1,3})\s*@\s*(\d[\d.,]*)');
  static final RegExp _timesQtyRe = RegExp(r'[xX×]\s*(\d{1,3})\b');
  static final RegExp _leadingQtyRe = RegExp(r'^(\d{1,2})\s+(?=[A-Za-z])');
  static final RegExp _letterRe = RegExp(r'[A-Za-z]');
  static final RegExp _wordThreeLettersRe = RegExp(r'[A-Za-z]{3,}');

  /// Mengubah token angka berformat Indonesia / internasional menjadi double.
  ///   "62.000" -> 62000, "1.250.500" -> 1250500, "62.000,00" -> 62000,
  ///   "4,85" -> 4.85, "20.00" -> 20.0, "1,250.50" -> 1250.5
  static double? parseAmount(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'[.,]+$'), '');
    s = s.replaceAll(RegExp(r'^[.,]+'), '');
    if (s.isEmpty || !RegExp(r'^\d[\d.,]*$').hasMatch(s)) return null;

    final lastDot = s.lastIndexOf('.');
    final lastComma = s.lastIndexOf(',');
    String intPart = s;
    String decPart = '';

    if (lastDot >= 0 && lastComma >= 0) {
      final sep = lastDot > lastComma ? lastDot : lastComma;
      intPart = s.substring(0, sep);
      decPart = s.substring(sep + 1);
    } else if (lastDot >= 0 || lastComma >= 0) {
      final sepChar = lastDot >= 0 ? '.' : ',';
      final groups = s.split(sepChar);
      if (groups.length == 2 && groups.last.length <= 2) {
        intPart = groups.first;
        decPart = groups.last;
      }
    }

    intPart = intPart.replaceAll(RegExp(r'[.,]'), '');
    if (intPart.isEmpty) intPart = '0';
    return double.tryParse(decPart.isEmpty ? intPart : '$intPart.$decPart');
  }

  /// Deteksi mata uang dari seluruh teks struk (default IDR).
  static String detectCurrency(String fullText) {
    final upper = fullText.toUpperCase();
    if (RegExp(r'\bRP\b|\bRP\.|\bRP\d|\bIDR\b').hasMatch(upper)) return 'IDR';
    if (RegExp(r'\bSGD\b|S\$').hasMatch(upper)) return 'SGD';
    if (RegExp(r'\bMYR\b|\bRM\s?\d').hasMatch(upper)) return 'MYR';
    if (RegExp(r'\bEUR\b|€').hasMatch(upper)) return 'EUR';
    if (RegExp(r'\bJPY\b|¥|円').hasMatch(upper)) return 'JPY';
    if (RegExp(r'\bUSD\b|US\$|\$').hasMatch(upper)) return 'USD';
    return 'IDR';
  }

  List<_NumberToken> _amountTokens(String line) {
    return _numberRe.allMatches(line).where((m) {
      final raw = m.group(0)!;
      // Abaikan barcode / nomor transaksi 8+ digit tanpa pemisah ribuan.
      if (_rawBarcodeRe.hasMatch(raw)) return false;
      // Abaikan persentase ("10%") — itu tarif, bukan nominal.
      final after = line.substring(m.end).trimLeft();
      return !after.startsWith('%');
    }).map((m) {
      final value = parseAmount(m.group(0)!);
      return value == null ? null : _NumberToken(value, m.start, m.end);
    }).whereType<_NumberToken>().toList();
  }

  String _cleanName(String line) {
    var name = line
        .replaceAll(_qtyTimesPriceRe, ' ')
        .replaceAll(_qtyAtPriceRe, ' ')
        .replaceAll(_timesQtyRe, ' ')
        .replaceAll(_leadingQtyRe, ' ')
        .replaceAll(
            RegExp(r'\b(Rp|IDR|USD|SGD|MYR|EUR|JPY|RM)\.?(?=[\d\s]|$)',
                caseSensitive: false),
            ' ')
        .replaceAll(RegExp(r'[\$€¥]'), ' ')
        .replaceAll(_numberRe, ' ')
        .replaceAll(RegExp(r'[%@#*=:|_~]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    name = name.replaceAll(RegExp(r'^[\-–.,/()\s]+|[\-–.,/(\s]+$'), '');
    return name.trim();
  }

  bool _hasEnoughLetters(String text) =>
      _letterRe.allMatches(text).length >= 2;

  /// Validasi ketat agar teks rusak/acak hasil OCR (mis. "a!@# k", "No.")
  /// tidak lolos sebagai nama menu atau nama toko.
  bool _looksLikeValidItemName(String name) {
    final trimmed = name.trim();
    if (!_wordThreeLettersRe.hasMatch(trimmed)) return false;
    final compact = trimmed.replaceAll(RegExp(r'\s+'), '');
    if (compact.length < 3) return false;
    final letterCount = _letterRe.allMatches(compact).length;
    if (letterCount / compact.length < 0.55) return false;
    if (_itemStopwords.contains(trimmed.toLowerCase())) return false;
    return true;
  }

  bool _isPlausibleIdrAmount(
    double amount,
    String rawToken,
    String lowerLine,
  ) {
    if (amount < 500 || amount > 50000000) return false;
    final hasSeparator = rawToken.contains(RegExp(r'[.,]'));
    final hasRpMarker =
        lowerLine.contains('rp') || lowerLine.contains('idr');
    // Hindari angka tahun (1990-2099) yang berdiri sendiri tanpa format Rp.
    if (!hasSeparator && !hasRpMarker && amount >= 1990 && amount <= 2099) {
      return false;
    }
    // Angka mentah tanpa pemisah ribuan & tanpa "Rp" (mis. kode pos 90245,
    // nomor antrean 4123) hampir tidak pernah berupa harga Rupiah non-kelipatan 10.
    // Kelipatan 10 tetap meloloskan harga retail seperti 14990 / 4290 bila titik hilang.
    if (!hasSeparator && !hasRpMarker && (amount % 10 != 0)) {
      return false;
    }
    return true;
  }

  /// Mengurai baris-baris teks OCR menjadi payload JSON struk.
  Map<String, dynamic> parse(
    List<String> rawLines, {
    String engineName = 'OCR',
  }) {
    final lines = rawLines
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final currency = detectCurrency(lines.join('\n'));
    final isIdr = currency == 'IDR';

    String? merchantTitle;
    String? pendingName;
    bool reachedFooter = false;
    double tax = 0;
    double service = 0;
    double discount = 0;
    double? printedSubtotal;
    final items = <Map<String, dynamic>>[];

    for (final line in lines) {
      // Setelah melewati TOTAL/pembayaran, jangan baca baris di bawahnya
      // (biasanya nomor telepon, ref EDC, promo kunjungan berikutnya, catatan).
      if (reachedFooter) continue;

      final lower = line.toLowerCase();
      final amounts = _amountTokens(line);
      final double? lastAmount = amounts.isEmpty ? null : amounts.last.value;

      // 1. Pembulatan kasir -> diabaikan (bukan item).
      if (_roundingRe.hasMatch(lower)) continue;

      // 2. Subtotal tercetak -> hanya untuk validasi hasil baca.
      if (_subtotalRe.hasMatch(lower)) {
        if (lastAmount != null && (!isIdr || lastAmount <= 50000000)) {
          printedSubtotal = lastAmount;
        }
        pendingName = null;
        continue;
      }

      // 3. Pajak, layanan, diskon (kecuali "sudah termasuk"). Dicek sebelum
      //    baris pembayaran agar "Credit Discount" tetap terbaca sebagai diskon.
      final isTax = _taxRe.hasMatch(lower);
      final isService = _serviceRe.hasMatch(lower);
      final isDiscount = _discountRe.hasMatch(lower);
      if (isTax || isService || isDiscount) {
        if (!_inclusiveRe.hasMatch(lower) &&
            lastAmount != null &&
            (!isIdr || lastAmount <= 50000000)) {
          if (isDiscount) {
            discount += lastAmount;
          } else if (isTax) {
            tax += lastAmount;
          } else {
            service += lastAmount;
          }
        }
        pendingName = null;
        continue;
      }

      // 4. Baris pembayaran (tunai, kembalian, QRIS, kartu) -> tandai footer.
      if (_paymentRe.hasMatch(lower)) {
        if (items.isNotEmpty) reachedFooter = true;
        pendingName = null;
        continue;
      }

      // 5. Total / grand total -> tandai footer (dihitung ulang oleh aplikasi).
      if (_totalRe.hasMatch(lower)) {
        if (items.isNotEmpty) reachedFooter = true;
        pendingName = null;
        continue;
      }

      // 6. Header, informasi toko, nomor telepon, jam operasional & tanggal.
      if (_noiseRe.hasMatch(lower) ||
          _phoneOrTimeRangeRe.hasMatch(line) ||
          _dateTimeRe.hasMatch(line)) {
        pendingName = null;
        continue;
      }

      // 7. Baris tanpa nominal: kandidat nama toko atau nama item 2 baris.
      if (amounts.isEmpty) {
        final cleaned = _cleanName(line);
        if (!_looksLikeValidItemName(cleaned)) continue;
        if (merchantTitle == null && items.isEmpty) {
          merchantTitle = cleaned;
        } else {
          pendingName = cleaned;
        }
        continue;
      }

      final rawLast = line.substring(amounts.last.start, amounts.last.end);

      // 7b. Kode pos di header alamat (mis. "Jakarta 12950") bukan item.
      if (items.isEmpty &&
          amounts.length == 1 &&
          RegExp(r'^\d{5}$').hasMatch(rawLast) &&
          !lower.contains('rp')) {
        continue;
      }

      // 7c. Struk mata uang asing (kecuali JPY) selalu mencetak desimal (20.00);
      //     angka bulat tanpa simbol mata uang biasanya nomor lantai/alamat.
      if (!isIdr &&
          currency != 'JPY' &&
          !rawLast.contains(RegExp(r'[.,]')) &&
          !line.contains(RegExp(r'[\$€¥]|\b(USD|SGD|MYR|EUR|RM)\b',
              caseSensitive: false))) {
        continue;
      }

      // 8. Baris item.
      var name = _cleanName(line);
      if (!_looksLikeValidItemName(name)) {
        if (pendingName == null || !_looksLikeValidItemName(pendingName)) {
          continue;
        }
        name = pendingName;
      }
      pendingName = null;

      final double total = lastAmount!;
      if (total <= 0) continue;
      if (isIdr && !_isPlausibleIdrAmount(total, rawLast, lower)) continue;

      int qty = 1;
      double? unitPrice;

      final explicit =
          _qtyTimesPriceRe.firstMatch(line) ?? _qtyAtPriceRe.firstMatch(line);
      if (explicit != null) {
        qty = int.tryParse(explicit.group(1)!) ?? 1;
        unitPrice = parseAmount(explicit.group(2)!);
      } else {
        final timesQty = _timesQtyRe.firstMatch(line);
        final leadingQty = _leadingQtyRe.firstMatch(line);
        if (timesQty != null) {
          qty = int.tryParse(timesQty.group(1)!) ?? 1;
        } else if (leadingQty != null) {
          qty = int.tryParse(leadingQty.group(1)!) ?? 1;
        } else if (amounts.length >= 2) {
          // Format tabel: "Nama  Qty  Harga  Jumlah" atau "Nama  Qty  Jumlah"
          final first = amounts.first;
          final rawFirst = line.substring(first.start, first.end);
          final looksLikeQty = first.value >= 1 &&
              first.value < 100 &&
              first.value == first.value.roundToDouble() &&
              !rawFirst.contains(RegExp(r'[.,]'));
          if (looksLikeQty) qty = first.value.toInt();
        }
        if (qty > 1 && amounts.length >= 2) {
          final candidate = amounts[amounts.length - 2].value;
          if ((candidate * qty - total).abs() <= 1) unitPrice = candidate;
        }
      }

      if (qty < 1) qty = 1;
      if (unitPrice == null || (unitPrice * qty - total).abs() > 1) {
        unitPrice = total / qty;
      }
      if (isIdr) unitPrice = unitPrice.roundToDouble();

      items.add({'name': name, 'qty': qty, 'unit_price': unitPrice});
    }

    // Filter anomali pasca-parse: satu item tidak mungkin lebih besar dari
    // subtotal tercetak seluruh struk (toleransi 5% untuk beda pembulatan).
    if (printedSubtotal != null && printedSubtotal > 0) {
      final ceiling = printedSubtotal * 1.05;
      items.removeWhere((item) {
        final lineTotal =
            (item['qty'] as int) * (item['unit_price'] as num).toDouble();
        return lineTotal > ceiling;
      });
    }

    final title = (merchantTitle == null || !_hasEnoughLetters(merchantTitle))
        ? defaultTitle
        : merchantTitle;

    return {
      'engine': engineName,
      'merchant_title': title,
      'currency': currency,
      'items': items,
      'tax': tax,
      'service': service,
      'discount': discount,
      'printed_subtotal': printedSubtotal,
    };
  }
}
