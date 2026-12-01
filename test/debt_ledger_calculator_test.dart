import 'package:flutter_test/flutter_test.dart';
import 'package:smart_split_bill/core/ocr/ai_receipt_reader.dart';
import 'package:smart_split_bill/models/erd_models.dart';
import 'package:smart_split_bill/repositories/debt_ledger_repository.dart';

// Unit test fitur Utang & Piutang (pembayaran total / sebagian) & normalisasi AI.
// Jalankan: flutter test test/debt_ledger_calculator_test.dart

BillModel _bill({
  required String id,
  required String creator,
  required DateTime createdAt,
  required Map<String, BillParticipantSummary> summaries,
}) =>
    BillModel(
      billId: id,
      groupId: 'g1',
      creatorUid: creator,
      title: 'Tagihan $id',
      currencyCode: 'IDR',
      exchangeRate: 1,
      rateDate: createdAt,
      subtotalIdr: 0,
      taxAmountIdr: 0,
      serviceAmountIdr: 0,
      discountAmountIdr: 0,
      grandTotalIdr: 0,
      status: BillStatus.open,
      participantSummaries: summaries,
      createdAt: createdAt,
    );

BillParticipantSummary _part(
  String uid,
  double due, {
  PaymentStatus status = PaymentStatus.unpaid,
  double paid = 0,
}) =>
    BillParticipantSummary(
      debtorUid: uid,
      totalDueIdr: due,
      paymentStatus: status,
      paidAmountIdr: paid,
    );

DebtPaymentModel _payment(
  String id,
  double amount,
  DebtPaymentStatus status, {
  String payer = 'andika',
  String payee = 'tsaqif',
}) =>
    DebtPaymentModel(
      paymentId: id,
      groupId: 'g1',
      payerUid: payer,
      payeeUid: payee,
      amountIdr: amount,
      method: 'QRIS',
      note: '',
      status: status,
      createdAt: DateTime(2026, 11, 30),
    );

void main() {
  // Andika berutang ke Tsaqif dari 3 tagihan: 100.000 + 45.000 + 40.000 = 185.000
  final bills = [
    _bill(
      id: 'b2',
      creator: 'tsaqif',
      createdAt: DateTime(2026, 11, 28),
      summaries: {
        'tsaqif': _part('tsaqif', 30000, status: PaymentStatus.paid),
        'andika': _part('andika', 45000),
      },
    ),
    _bill(
      id: 'b1',
      creator: 'tsaqif',
      createdAt: DateTime(2026, 11, 25),
      summaries: {
        'andika': _part('andika', 100000),
        'rina': _part('rina', 50000),
      },
    ),
    _bill(
      id: 'b3',
      creator: 'tsaqif',
      createdAt: DateTime(2026, 11, 30),
      summaries: {'andika': _part('andika', 40000)},
    ),
    // Tagihan dari penalang lain (Rina) -> utang terpisah
    _bill(
      id: 'b4',
      creator: 'rina',
      createdAt: DateTime(2026, 11, 29),
      summaries: {'andika': _part('andika', 20000)},
    ),
  ];

  group('DebtLedgerCalculator', () {
    test('Total utang berjalan per penalang', () {
      expect(
        DebtLedgerCalculator.outstandingFor(
          bills: bills,
          debtorUid: 'andika',
          creditorUid: 'tsaqif',
        ),
        185000,
      );
      expect(
        DebtLedgerCalculator.outstandingFor(
          bills: bills,
          debtorUid: 'andika',
          creditorUid: 'rina',
        ),
        20000,
      );
    });

    test('Tagihan diurutkan paling lama dulu (urutan FIFO)', () {
      final lines = DebtLedgerCalculator.linesFor(
        bills: bills,
        debtorUid: 'andika',
        creditorUid: 'tsaqif',
      );
      expect(lines.map((l) => l.bill.billId), ['b1', 'b2', 'b3']);
    });

    test('Bayar sebagian 45.000 dialokasikan ke tagihan paling lama', () {
      final lines = DebtLedgerCalculator.linesFor(
        bills: bills,
        debtorUid: 'andika',
        creditorUid: 'tsaqif',
      );
      expect(
        DebtLedgerCalculator.allocateFifo(
          amountIdr: 45000,
          linesOldestFirst: lines,
        ),
        {'b1': 45000},
      );
      expect(
        DebtLedgerCalculator.allocateFifo(
          amountIdr: 130000,
          linesOldestFirst: lines,
        ),
        {'b1': 100000, 'b2': 30000},
      );
      expect(
        DebtLedgerCalculator.allocateFifo(
          amountIdr: 185000,
          linesOldestFirst: lines,
        ),
        {'b1': 100000, 'b2': 45000, 'b3': 40000},
      );
    });

    test('Cicilan & status lunas mengurangi sisa utang', () {
      final paidBills = [
        _bill(
          id: 'b1',
          creator: 'tsaqif',
          createdAt: DateTime(2026, 11, 25),
          summaries: {'andika': _part('andika', 100000, paid: 45000)},
        ),
        _bill(
          id: 'b2',
          creator: 'tsaqif',
          createdAt: DateTime(2026, 11, 28),
          summaries: {
            'andika': _part('andika', 45000, status: PaymentStatus.paid),
          },
        ),
      ];
      expect(
        DebtLedgerCalculator.outstandingFor(
          bills: paidBills,
          debtorUid: 'andika',
          creditorUid: 'tsaqif',
        ),
        55000,
      );
    });

    test('Buku utang: pembayaran pending membatasi nominal yang bisa dibayar',
        () {
      final ledger = DebtLedgerCalculator.build(
        userUid: 'andika',
        bills: bills,
        payments: [
          _payment('p1', 45000, DebtPaymentStatus.pending),
          _payment('p0', 10000, DebtPaymentStatus.rejected),
        ],
      );

      expect(ledger.iOwe.length, 2); // ke Tsaqif & ke Rina
      expect(ledger.owedToMe, isEmpty);
      expect(ledger.totalIOweIdr, 205000);

      final toTsaqif = ledger.iOwe.firstWhere((p) => p.creditorUid == 'tsaqif');
      expect(toTsaqif.outstandingIdr, 185000);
      expect(toTsaqif.pendingIdr, 45000);
      expect(toTsaqif.payableNowIdr, 140000);
      expect(toTsaqif.payments.length, 2);
    });

    test('Penalang melihat piutang & jumlah pembayaran menunggu konfirmasi',
        () {
      final ledger = DebtLedgerCalculator.build(
        userUid: 'tsaqif',
        bills: bills,
        payments: [_payment('p1', 45000, DebtPaymentStatus.pending)],
      );
      expect(ledger.iOwe, isEmpty);
      expect(ledger.owedToMe.map((p) => p.debtorUid).toSet(), {'andika', 'rina'});
      expect(ledger.totalOwedToMeIdr, 235000); // 185.000 + 50.000
      expect(ledger.pendingConfirmationCount, 1);
      // Yang punya pembayaran menunggu konfirmasi tampil paling atas
      expect(ledger.owedToMe.first.debtorUid, 'andika');
    });
  });

  group('AiReceiptReader.normalizePayload', () {
    test('Merapikan jawaban AI: mata uang, qty, harga, diskon positif', () {
      final payload = AiReceiptReader.normalizePayload(
        {
          'is_receipt': true,
          'merchant_title': '  Marugame Udon ',
          'currency': 'rp',
          'items': [
            {'name': 'Niku Udon', 'qty': 2, 'unit_price': 62000.4},
            {'name': 'Ocha', 'qty': 0, 'unit_price': '14.000'},
            {'name': '', 'qty': 1, 'unit_price': 5000},
            {'name': 'Gratis', 'qty': 1, 'unit_price': 0},
          ],
          'tax': 27800,
          'service': 13900,
          'discount': -15000,
        },
        engine: 'Gemini AI (test)',
      );

      expect(payload['currency'], 'IDR');
      expect(payload['merchant_title'], 'Marugame Udon');
      expect(payload['discount'], 15000);
      expect(payload['printed_subtotal'], isNull);
      final items = (payload['items'] as List).cast<Map<String, dynamic>>();
      expect(items.map((i) => i['name']), ['Niku Udon', 'Ocha']);
      expect(items.map((i) => i['qty']), [2, 1]);
      expect(items.map((i) => i['unit_price']), [62000, 14000]);
    });

    test('Mata uang tidak didukung jatuh ke IDR', () {
      final payload = AiReceiptReader.normalizePayload(
        {'currency': 'THB', 'items': []},
        engine: 'Gemini AI (test)',
      );
      expect(payload['currency'], 'IDR');
      expect(payload['merchant_title'], isNotEmpty);
    });
  });
}
