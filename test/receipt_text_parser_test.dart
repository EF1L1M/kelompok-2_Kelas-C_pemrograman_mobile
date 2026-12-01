import 'package:flutter_test/flutter_test.dart';
import 'package:smart_split_bill/core/ocr/receipt_text_parser.dart';

// Unit test parser teks struk hasil OCR (FR-03).
// Jalankan: flutter test test/receipt_text_parser_test.dart

List<Map<String, dynamic>> _items(Map<String, dynamic> payload) =>
    (payload['items'] as List).cast<Map<String, dynamic>>();

void main() {
  const parser = ReceiptTextParser();

  group('ReceiptTextParser.parseAmount', () {
    test('Format Rupiah & internasional', () {
      expect(ReceiptTextParser.parseAmount('62.000'), 62000);
      expect(ReceiptTextParser.parseAmount('1.250.500'), 1250500);
      expect(ReceiptTextParser.parseAmount('62.000,00'), 62000);
      expect(ReceiptTextParser.parseAmount('4,85'), 4.85);
      expect(ReceiptTextParser.parseAmount('20.00'), 20.0);
      expect(ReceiptTextParser.parseAmount('1,250.50'), 1250.5);
      expect(ReceiptTextParser.parseAmount('27.800.'), 27800);
      expect(ReceiptTextParser.parseAmount('abc'), isNull);
    });
  });

  group('ReceiptTextParser.detectCurrency', () {
    test('Mendeteksi mata uang dari simbol/kode', () {
      expect(ReceiptTextParser.detectCurrency('Total S\$ 12.00'), 'SGD');
      expect(ReceiptTextParser.detectCurrency('RM 5.00'), 'MYR');
      expect(ReceiptTextParser.detectCurrency('Total \$50.00'), 'USD');
      expect(ReceiptTextParser.detectCurrency('Rp 5.000'), 'IDR');
      expect(ReceiptTextParser.detectCurrency('Nasi 5.000'), 'IDR');
    });
  });

  test('Struk restoran IDR: item, qty, item 2 baris, pajak, layanan, diskon',
      () {
    final payload = parser.parse(const [
      'MARUGAME UDON',
      'Kota Kasablanka Lt. 2',
      'Jakarta 12870',
      'Telp. 021-555-1234',
      '30/11/2026 19:30 Kasir: Rina',
      'Niku Udon Regular 2 x 62.000 124.000',
      'Chicken Katsu Curry Udon 1 58.000',
      'Beef Croquette',
      '3 x 18.000 54.000',
      'Cold Ocha Refill 3 42.000',
      'Sub Total 278.000',
      'PB1 10% 27.800',
      'Service 5% 13.900',
      'Diskon Promo Mahasiswa -15.000',
      'TOTAL 304.700',
      'TUNAI 310.000',
      'KEMBALI 5.300',
      'Terima Kasih',
    ]);

    expect(payload['merchant_title'], 'MARUGAME UDON');
    expect(payload['currency'], 'IDR');
    expect(payload['tax'], 27800);
    expect(payload['service'], 13900);
    expect(payload['discount'], 15000);
    expect(payload['printed_subtotal'], 278000);

    final items = _items(payload);
    expect(items.map((i) => i['name']), [
      'Niku Udon Regular',
      'Chicken Katsu Curry Udon',
      'Beef Croquette',
      'Cold Ocha Refill',
    ]);
    expect(items.map((i) => i['qty']), [2, 1, 3, 3]);
    expect(items.map((i) => i['unit_price']), [62000, 58000, 18000, 14000]);
  });

  test('Struk USD: desimal, abaikan angka alamat, "Credit Discount" = diskon',
      () {
    final payload = parser.parse(const [
      'CLOUD TOOLS INC',
      'Invoice #A-1023',
      'Suite 400',
      'Cursor Pro Seat \$20.00',
      'Claude Team Seat 1 \$20.00',
      'VPS Backup \$8.50',
      'Subtotal \$48.50',
      'Tax 10% \$4.85',
      'Student Credit Discount -\$3.35',
      'Total \$50.00',
      'Paid by card',
    ]);

    expect(payload['currency'], 'USD');
    expect(payload['tax'], 4.85);
    expect(payload['discount'], 3.35);
    expect(payload['printed_subtotal'], 48.5);
    final items = _items(payload);
    expect(items.length, 3);
    expect(items.map((i) => i['unit_price']), [20.0, 20.0, 8.5]);
  });

  test('Format "Rp", qty "x2", dan PPN "sudah termasuk" tidak dihitung ganda',
      () {
    final payload = parser.parse(const [
      'Kopi Kenangan',
      'Es Kopi Susu x2 Rp 36.000,00',
      'Roti Bakar Rp18.000',
      'PPN 11% (termasuk) Rp 5.346',
      'Total Rp 54.000,00',
      'QRIS Rp 54.000,00',
    ]);

    expect(payload['merchant_title'], 'Kopi Kenangan');
    expect(payload['tax'], 0);
    final items = _items(payload);
    expect(items.map((i) => i['name']), ['Es Kopi Susu', 'Roti Bakar']);
    expect(items.map((i) => i['qty']), [2, 1]);
    expect(items.map((i) => i['unit_price']), [18000, 18000]);
  });

  test('Qty di depan nama & format "3 @ 5.000"; pembulatan diabaikan', () {
    final payload = parser.parse(const [
      'WARUNG BU SRI',
      '2 Nasi Goreng Spesial 50.000',
      'Es Teh Manis 3 @ 5.000 15.000',
      'Pembulatan 0',
      'Total (Incl. PPN) 65.000',
    ]);

    final items = _items(payload);
    expect(items.map((i) => i['name']), ['Nasi Goreng Spesial', 'Es Teh Manis']);
    expect(items.map((i) => i['qty']), [2, 3]);
    expect(items.map((i) => i['unit_price']), [25000, 5000]);
    expect(payload['tax'], 0);
  });

  test('Teks tanpa item menghasilkan daftar kosong & judul default', () {
    final payload = parser.parse(const ['TOTAL 10.000', 'Terima kasih']);
    expect(_items(payload), isEmpty);
    expect(payload['merchant_title'], ReceiptTextParser.defaultTitle);
  });

  test('groupFragmentsIntoRows menggabungkan kolom nama & harga yang sejajar',
      () {
    final rows = groupFragmentsIntoRows(const [
      OcrTextFragment(text: '124.000', left: 300, top: 102, bottom: 122),
      OcrTextFragment(text: 'Niku Udon', left: 10, top: 100, bottom: 120),
      OcrTextFragment(text: 'Ocha', left: 10, top: 130, bottom: 150),
      OcrTextFragment(text: '14.000', left: 300, top: 131, bottom: 151),
    ]);
    expect(rows, ['Niku Udon 124.000', 'Ocha 14.000']);
  });

  test(
      'Menolak teks ngasal OCR, footer EDC/telepon, tahun, kode pos, dan anomali harga',
      () {
    final payload = parser.parse(const [
      'KEDAI KOPI NUSANTARA',
      'Makassar 90245',
      'WA: 0812-3456-7890',
      'Buka 08.00 - 22.00',
      'Est 2026',
      'a!@# k 1500',
      'No. 4123',
      '8991234567890 Kopi Susu Aren 22.000',
      'Pisang Goreng Keju 18.000',
      'Anomali Salah Baca 950.000',
      'Subtotal 40.000',
      'TOTAL 40.000',
      'QRIS 40.000',
      'Ref: 88219402',
      'Appr Code 654321',
      'BCA EDC 40.000',
      'Promo Member 15.000',
      'Hotline 021-8899776',
    ]);

    expect(payload['merchant_title'], 'KEDAI KOPI NUSANTARA');
    expect(payload['printed_subtotal'], 40000);
    expect(payload['discount'], 0);
    final items = _items(payload);
    expect(items.map((i) => i['name']), [
      'Kopi Susu Aren',
      'Pisang Goreng Keju',
    ]);
    expect(items.map((i) => i['unit_price']), [22000, 18000]);
  });
}
