import 'dart:async';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/exceptions/auth_exception.dart';
import '../core/extensions/format_extensions.dart';
import '../models/erd_models.dart';

// ============================================================================
// DEBT LEDGER REPOSITORY — FITUR UTANG & PIUTANG (PEMBAYARAN TOTAL / SEBAGIAN)
// Penanggung Jawab: Andika Fauzan Sunarko (D121241091)
//
// Konsep:
// - Utang selalu dihitung ke PENALANG (pembuat tagihan / yang bayar dulu).
// - Setiap tagihan menambah utang anggota sebesar bagiannya (total_due_idr).
// - Anggota membayar nominal bebas (lunas atau sebagian) -> status `pending`.
// - Penalang mengonfirmasi -> nominal dialokasikan ke tagihan PALING LAMA dulu
//   (FIFO) dan sisa utang berkurang. Ditolak -> sisa utang tetap.
// - Notifikasi: pembayaran masuk (ke penalang), diterima/ditolak (ke anggota).
//
// Perhitungan saldo dibuat sebagai fungsi murni (DebtLedgerCalculator) agar
// bisa diuji tanpa Firebase (test/debt_ledger_calculator_test.dart).
// ============================================================================

/// Satu tagihan dalam hubungan utang anggota -> penalang.
class DebtBillLine {
  final BillModel bill;
  final double totalDueIdr;
  final double paidIdr;
  final PaymentStatus status;

  const DebtBillLine({
    required this.bill,
    required this.totalDueIdr,
    required this.paidIdr,
    required this.status,
  });

  double get outstandingIdr => status == PaymentStatus.paid
      ? 0
      : math.max(0, totalDueIdr - paidIdr).toDouble();

  bool get isPartiallyPaid => outstandingIdr > 0 && paidIdr > 0;
}

/// Ringkasan utang satu anggota (debtor) kepada satu penalang (creditor).
class DebtPair {
  final String debtorUid;
  final String creditorUid;
  final AppUser debtor;
  final AppUser creditor;

  /// Tagihan terkait, urut dari yang paling lama (urutan alokasi FIFO).
  final List<DebtBillLine> lines;

  /// Riwayat pembayaran, urut dari yang terbaru.
  final List<DebtPaymentModel> payments;

  const DebtPair({
    required this.debtorUid,
    required this.creditorUid,
    required this.debtor,
    required this.creditor,
    required this.lines,
    required this.payments,
  });

  double get totalBilledIdr =>
      lines.fold<double>(0, (acc, l) => acc + l.totalDueIdr);

  double get outstandingIdr =>
      lines.fold<double>(0, (acc, l) => acc + l.outstandingIdr);

  double get paidIdr => math.max(0, totalBilledIdr - outstandingIdr).toDouble();

  List<DebtPaymentModel> get pendingPayments => payments
      .where((p) => p.status == DebtPaymentStatus.pending)
      .toList();

  double get pendingIdr =>
      pendingPayments.fold<double>(0, (acc, p) => acc + p.amountIdr);

  /// Nominal maksimal yang masih boleh dibayarkan sekarang
  /// (sisa utang dikurangi pembayaran yang masih menunggu konfirmasi).
  double get payableNowIdr =>
      math.max(0, outstandingIdr - pendingIdr).toDouble();

  bool get isSettled => outstandingIdr <= 0.5;
}

/// Buku utang & piutang pengguna dalam satu grup.
class GroupDebtLedger {
  /// Utang pengguna ke penalang lain (pengguna = debtor).
  final List<DebtPair> iOwe;

  /// Piutang pengguna dari anggota lain (pengguna = creditor/penalang).
  final List<DebtPair> owedToMe;

  const GroupDebtLedger({required this.iOwe, required this.owedToMe});

  double get totalIOweIdr =>
      iOwe.fold<double>(0, (acc, p) => acc + p.outstandingIdr);

  double get totalOwedToMeIdr =>
      owedToMe.fold<double>(0, (acc, p) => acc + p.outstandingIdr);

  int get pendingConfirmationCount =>
      owedToMe.fold<int>(0, (acc, p) => acc + p.pendingPayments.length);
}

/// Fungsi murni perhitungan buku utang (tanpa Firebase).
class DebtLedgerCalculator {
  const DebtLedgerCalculator._();

  static AppUser _fallbackUser(String uid) => AppUser(
        uid: uid,
        fullName: 'Anggota',
        email: '-',
        photoUrl: '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      );

  /// Daftar tagihan utang [debtorUid] ke [creditorUid], urut paling lama dulu.
  static List<DebtBillLine> linesFor({
    required List<BillModel> bills,
    required String debtorUid,
    required String creditorUid,
  }) {
    final lines = bills
        .where((b) => b.creatorUid == creditorUid && debtorUid != creditorUid)
        .map((b) {
          final summary = b.participantSummaries[debtorUid];
          if (summary == null || summary.totalDueIdr <= 0) return null;
          return DebtBillLine(
            bill: b,
            totalDueIdr: summary.totalDueIdr,
            paidIdr: summary.paymentStatus == PaymentStatus.paid
                ? summary.totalDueIdr
                : summary.paidAmountIdr,
            status: summary.paymentStatus,
          );
        })
        .whereType<DebtBillLine>()
        .toList()
      ..sort((a, b) => a.bill.createdAt.compareTo(b.bill.createdAt));
    return lines;
  }

  /// Total sisa utang [debtorUid] ke [creditorUid].
  static double outstandingFor({
    required List<BillModel> bills,
    required String debtorUid,
    required String creditorUid,
  }) =>
      linesFor(bills: bills, debtorUid: debtorUid, creditorUid: creditorUid)
          .fold<double>(0, (acc, l) => acc + l.outstandingIdr);

  /// Alokasi pembayaran ke tagihan paling lama terlebih dahulu (FIFO).
  /// Mengembalikan billId -> nominal yang dialokasikan. Kelebihan (bila ada)
  /// tidak dialokasikan.
  static Map<String, double> allocateFifo({
    required double amountIdr,
    required List<DebtBillLine> linesOldestFirst,
  }) {
    final Map<String, double> result = {};
    var remaining = amountIdr;
    for (final line in linesOldestFirst) {
      if (remaining <= 0.5) break;
      final take = math.min(remaining, line.outstandingIdr);
      if (take <= 0) continue;
      result[line.bill.billId] = take;
      remaining -= take;
    }
    return result;
  }

  /// Menyusun buku utang & piutang [userUid] dari tagihan & pembayaran grup.
  static GroupDebtLedger build({
    required String userUid,
    required List<BillModel> bills,
    required List<DebtPaymentModel> payments,
    Map<String, AppUser> profiles = const {},
  }) {
    // Kumpulkan semua pasangan (debtor, creditor) yang melibatkan pengguna.
    final Set<(String, String)> pairs = {};
    for (final bill in bills) {
      for (final summary in bill.participantSummaries.values) {
        final debtor = summary.debtorUid;
        final creditor = bill.creatorUid;
        if (debtor == creditor || summary.totalDueIdr <= 0) continue;
        if (debtor == userUid || creditor == userUid) {
          pairs.add((debtor, creditor));
        }
      }
    }
    for (final p in payments) {
      if (p.payerUid == userUid || p.payeeUid == userUid) {
        pairs.add((p.payerUid, p.payeeUid));
      }
    }

    DebtPair toPair((String, String) key) {
      final (debtorUid, creditorUid) = key;
      final pairPayments = payments
          .where((p) => p.payerUid == debtorUid && p.payeeUid == creditorUid)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return DebtPair(
        debtorUid: debtorUid,
        creditorUid: creditorUid,
        debtor: profiles[debtorUid] ?? _fallbackUser(debtorUid),
        creditor: profiles[creditorUid] ?? _fallbackUser(creditorUid),
        lines: linesFor(
          bills: bills,
          debtorUid: debtorUid,
          creditorUid: creditorUid,
        ),
        payments: pairPayments,
      );
    }

    // Urutkan: yang masih ada sisa / menunggu konfirmasi di atas.
    int byUrgency(DebtPair a, DebtPair b) {
      final pendingCmp =
          b.pendingPayments.length.compareTo(a.pendingPayments.length);
      if (pendingCmp != 0) return pendingCmp;
      return b.outstandingIdr.compareTo(a.outstandingIdr);
    }

    final iOwe = pairs
        .where((k) => k.$1 == userUid)
        .map(toPair)
        .toList()
      ..sort(byUrgency);
    final owedToMe = pairs
        .where((k) => k.$2 == userUid)
        .map(toPair)
        .toList()
      ..sort(byUrgency);

    return GroupDebtLedger(iOwe: iOwe, owedToMe: owedToMe);
  }
}

class DebtLedgerRepository {
  final FirebaseFirestore? _injectedFirestore;

  DebtLedgerRepository({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _billsCol(String groupId) =>
      _firestore.collection('groups').doc(groupId).collection('bills');

  CollectionReference<Map<String, dynamic>> _paymentsCol(String groupId) =>
      _firestore.collection('groups').doc(groupId).collection('payments');

  CollectionReference<Map<String, dynamic>> get _usersCol =>
      _firestore.collection('users');

  static const Duration _profileCacheTtl = Duration(seconds: 15);
  final Map<String, AppUser> _profileCache = {};
  final Map<String, DateTime> _profileCacheFetchedAt = {};

  Future<Map<String, AppUser>> _profilesFor(Iterable<String> uids) async {
    final now = DateTime.now();
    final staleOrMissing = uids.where((u) {
      final fetchedAt = _profileCacheFetchedAt[u];
      if (!_profileCache.containsKey(u) || fetchedAt == null) return true;
      return now.difference(fetchedAt) > _profileCacheTtl;
    }).toSet();

    await Future.wait(
      staleOrMissing.map((uid) async {
        try {
          final doc = await _usersCol.doc(uid).get();
          if (doc.exists && doc.data() != null) {
            _profileCache[uid] = AppUser.fromMap(doc.data()!, docId: doc.id);
            _profileCacheFetchedAt[uid] = DateTime.now();
          }
        } catch (_) {
          // Profil gagal dimuat -> pertahankan cache lama atau nama cadangan "Anggota".
        }
      }),
    );
    return Map.unmodifiable(_profileCache);
  }

  Future<String> _nameOf(String uid) async {
    final profiles = await _profilesFor([uid]);
    return profiles[uid]?.fullName ?? 'Anggota';
  }

  /// Stream real-time buku utang & piutang pengguna dalam satu grup.
  Stream<GroupDebtLedger> watchGroupLedger({
    required String groupId,
    required String userUid,
  }) {
    late StreamController<GroupDebtLedger> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? billsSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? paymentsSub;
    List<BillModel>? latestBills;
    List<DebtPaymentModel>? latestPayments;

    Future<void> emit() async {
      final bills = latestBills;
      final payments = latestPayments;
      if (bills == null || payments == null) return;

      final uids = <String>{
        for (final b in bills) ...[
          b.creatorUid,
          ...b.participantSummaries.keys,
        ],
        for (final p in payments) ...[p.payerUid, p.payeeUid],
      };
      final profiles = await _profilesFor(uids);
      if (controller.isClosed) return;
      controller.add(
        DebtLedgerCalculator.build(
          userUid: userUid,
          bills: bills,
          payments: payments,
          profiles: profiles,
        ),
      );
    }

    void forwardError(Object e) {
      if (!controller.isClosed) controller.addError(e);
    }

    controller = StreamController<GroupDebtLedger>(
      onListen: () {
        billsSub = _billsCol(groupId).snapshots().listen(
          (snap) {
            latestBills = snap.docs
                .map((d) => BillModel.fromMap(d.data(), docId: d.id))
                .toList();
            emit();
          },
          onError: forwardError,
        );
        paymentsSub = _paymentsCol(groupId).snapshots().listen(
          (snap) {
            latestPayments = snap.docs
                .map((d) => DebtPaymentModel.fromMap(d.data(), docId: d.id))
                .toList();
            emit();
          },
          onError: forwardError,
        );
      },
      onCancel: () async {
        await billsSub?.cancel();
        await paymentsSub?.cancel();
      },
    );
    return controller.stream;
  }

  /// Stream real-time seluruh pembayaran berstatus `pending` dalam satu grup.
  Stream<List<DebtPaymentModel>> watchGroupPendingPayments(String groupId) {
    return _paymentsCol(groupId)
        .where('status', isEqualTo: DebtPaymentStatus.pending.name)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => DebtPaymentModel.fromMap(d.data(), docId: d.id))
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
        );
  }

  /// Stream real-time seluruh pembayaran berstatus `pending` lintas grup pengguna.
  Stream<List<DebtPaymentModel>> watchPendingPaymentsForGroups(
    List<GroupModel> groups,
  ) {
    if (groups.isEmpty) {
      return Stream.value(const []);
    }

    late StreamController<List<DebtPaymentModel>> controller;
    final Map<String, List<DebtPaymentModel>> byGroup = {};
    final List<StreamSubscription<List<DebtPaymentModel>>> subs = [];

    void emitCombined() {
      if (controller.isClosed) return;
      final combined = byGroup.values.expand((list) => list).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      controller.add(combined);
    }

    controller = StreamController<List<DebtPaymentModel>>(
      onListen: () {
        for (final group in groups) {
          byGroup[group.groupId] = const [];
          final sub = watchGroupPendingPayments(group.groupId).listen(
            (payments) {
              byGroup[group.groupId] = payments;
              emitCombined();
            },
            onError: (_) {
              byGroup[group.groupId] = const [];
              emitCombined();
            },
          );
          subs.add(sub);
        }
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
      },
    );

    return controller.stream;
  }

  static const Duration reminderCooldown = Duration(hours: 6);

  /// Memastikan pengingat ramah ke anggota yang sama tidak dispam lintas sesi/perangkat.
  /// Melempar [AppAuthException] jika pengingat sebelumnya dikirim < 6 jam yang lalu.
  static Future<void> enforceAndRecordReminderCooldown({
    required FirebaseFirestore firestore,
    required String groupId,
    required String senderUid,
    required String receiverUid,
  }) async {
    final logRef = firestore
        .collection('groups')
        .doc(groupId)
        .collection('reminder_logs')
        .doc('${senderUid}_$receiverUid');

    final now = DateTime.now();
    final snap = await logRef.get();
    if (snap.exists && snap.data() != null) {
      final raw = snap.data()!['last_sent_at'];
      DateTime? lastSent;
      if (raw is Timestamp) {
        lastSent = raw.toDate();
      } else if (raw is String) {
        lastSent = DateTime.tryParse(raw);
      }
      if (lastSent != null) {
        final elapsed = now.difference(lastSent);
        if (elapsed < reminderCooldown) {
          final remaining = reminderCooldown - elapsed;
          final hours = remaining.inHours;
          final mins = remaining.inMinutes % 60;
          final waitLabel = hours > 0
              ? (mins > 0 ? '$hours jam $mins menit' : '$hours jam')
              : '${math.max(1, mins)} menit';
          throw AppAuthException(
            code: 'reminder-cooldown',
            message:
                'Kamu baru saja mengirim pengingat ke teman ini. Tunggu $waitLabel lagi ya biar tidak mengganggu.',
          );
        }
      }
    }

    await logRef.set({
      'sender_uid': senderUid,
      'receiver_uid': receiverUid,
      'last_sent_at': now.toIso8601String(),
    });
  }

  Future<List<BillModel>> _billsByCreditor(
    String groupId,
    String creditorUid,
  ) async {
    final snap = await _billsCol(groupId)
        .where('creator_uid', isEqualTo: creditorUid)
        .get();
    return snap.docs
        .map((d) => BillModel.fromMap(d.data(), docId: d.id))
        .toList();
  }

  Future<List<DebtPaymentModel>> _pendingPayments({
    required String groupId,
    required String payerUid,
    required String payeeUid,
  }) async {
    final snap = await _paymentsCol(groupId)
        .where('payer_uid', isEqualTo: payerUid)
        .get();
    return snap.docs
        .map((d) => DebtPaymentModel.fromMap(d.data(), docId: d.id))
        .where(
          (p) =>
              p.payeeUid == payeeUid && p.status == DebtPaymentStatus.pending,
        )
        .toList();
  }

  /// Aksi Anggota: membayar utang ke penalang (lunas atau sebagian).
  /// Status awal `pending` sampai penalang mengonfirmasi.
  Future<void> submitPayment({
    required String groupId,
    required String payerUid,
    required String payeeUid,
    required double amountIdr,
    required String method,
    String note = '',
  }) async {
    try {
      final amount = amountIdr.roundToDouble();
      if (amount <= 0) {
        throw const AppAuthException(
          code: 'invalid-amount',
          message: 'Nominal pembayaran harus lebih dari Rp 0.',
        );
      }

      final bills = await _billsByCreditor(groupId, payeeUid);
      final outstanding = DebtLedgerCalculator.outstandingFor(
        bills: bills,
        debtorUid: payerUid,
        creditorUid: payeeUid,
      );
      final pending = await _pendingPayments(
        groupId: groupId,
        payerUid: payerUid,
        payeeUid: payeeUid,
      );
      final pendingSum =
          pending.fold<double>(0, (acc, p) => acc + p.amountIdr);
      final payable = math.max(0, outstanding - pendingSum).toDouble();

      if (payable <= 0.5) {
        throw const AppAuthException(
          code: 'nothing-to-pay',
          message:
              'Tidak ada sisa utang yang bisa dibayar (mungkin masih menunggu konfirmasi).',
        );
      }
      if (amount > payable + 0.5) {
        throw AppAuthException(
          code: 'amount-too-large',
          message:
              'Nominal melebihi sisa utang yang bisa dibayar (${payable.toRupiah()}).',
        );
      }

      final docRef = _paymentsCol(groupId).doc();
      final payment = DebtPaymentModel(
        paymentId: docRef.id,
        groupId: groupId,
        payerUid: payerUid,
        payeeUid: payeeUid,
        amountIdr: amount,
        method: method.trim(),
        note: note.trim(),
        status: DebtPaymentStatus.pending,
        createdAt: DateTime.now(),
      );
      await docRef.set(payment.toMap());

      final payerName = await _nameOf(payerUid);
      final remainingAfter = math.max(0, outstanding - amount).toDouble();
      final viaMethod = payment.method.isEmpty ? '' : ' via ${payment.method}';
      final isFull = remainingAfter <= 0.5;

      await _notify(
        receiverUid: payeeUid,
        senderUid: payerUid,
        groupId: groupId,
        type: NotifType.debtPaymentClaim,
        message: isFull
            ? '$payerName melunasi seluruh utangnya ${amount.toRupiah()}$viaMethod. '
                'Cek lalu konfirmasi di menu Utang Bareng.'
            : '$payerName membayar ${amount.toRupiah()}$viaMethod dari total '
                '${outstanding.toRupiah()}. Sisa setelah dikonfirmasi: '
                '${remainingAfter.toRupiah()}.',
      );
    } on AppAuthException {
      rethrow;
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Aksi Penalang: menerima (alokasi FIFO ke tagihan) atau menolak pembayaran.
  Future<void> resolvePayment({
    required String groupId,
    required String paymentId,
    required String requesterUid,
    required bool approve,
  }) async {
    try {
      final paymentRef = _paymentsCol(groupId).doc(paymentId);
      final paymentSnap = await paymentRef.get();
      if (!paymentSnap.exists || paymentSnap.data() == null) return;
      final payment =
          DebtPaymentModel.fromMap(paymentSnap.data()!, docId: paymentSnap.id);

      if (payment.payeeUid != requesterUid) {
        throw const AppAuthException(
          code: 'permission-denied',
          message: 'Hanya penerima pembayaran yang bisa mengonfirmasi.',
        );
      }
      if (payment.status != DebtPaymentStatus.pending) return;

      final bills = await _billsByCreditor(groupId, requesterUid);
      final lines = DebtLedgerCalculator.linesFor(
        bills: bills,
        debtorUid: payment.payerUid,
        creditorUid: requesterUid,
      );
      final outstandingBefore =
          lines.fold<double>(0, (acc, l) => acc + l.outstandingIdr);
      final now = DateTime.now();
      final payeeName = await _nameOf(requesterUid);

      if (!approve) {
        await paymentRef.update({
          'status': DebtPaymentStatus.rejected.name,
          'resolved_at': now.toIso8601String(),
        });
        await _notify(
          receiverUid: payment.payerUid,
          senderUid: requesterUid,
          groupId: groupId,
          type: NotifType.debtPaymentRejected,
          message:
              'Pembayaran ${payment.amountIdr.toRupiah()} ditolak $payeeName. '
              'Sisa utangmu tetap ${outstandingBefore.toRupiah()}. '
              'Cek bukti transfer lalu kirim ulang.',
        );
        return;
      }

      if (payment.amountIdr > outstandingBefore + 0.5) {
        throw AppAuthException(
          code: 'amount-exceeds-outstanding',
          message:
              'Nominal pembayaran (${payment.amountIdr.toRupiah()}) melebihi sisa utang saat ini (${outstandingBefore.toRupiah()}). Tolak pembayaran ini agar temanmu bisa kirim nominal terbaru.',
        );
      }

      final allocations = DebtLedgerCalculator.allocateFifo(
        amountIdr: payment.amountIdr,
        linesOldestFirst: lines,
      );

      // Jalankan dalam transaksi atomik agar konfirmasi ganda tidak terjadi
      await _firestore.runTransaction((tx) async {
        final freshPaymentSnap = await tx.get(paymentRef);
        if (!freshPaymentSnap.exists || freshPaymentSnap.data() == null) {
          throw const AppAuthException(
            code: 'payment-not-found',
            message: 'Data pembayaran tidak ditemukan.',
          );
        }
        final freshStatus = DebtPaymentStatus.fromString(
          (freshPaymentSnap.data()!['status'] as String?) ?? 'pending',
        );
        if (freshStatus != DebtPaymentStatus.pending) {
          throw const AppAuthException(
            code: 'already-resolved',
            message: 'Pembayaran ini sudah diproses sebelumnya.',
          );
        }

        // Baca seluruh dokumen tagihan terkait terlebih dahulu di dalam transaksi
        final Map<String, BillModel> freshBills = {};
        for (final line in lines) {
          if (!allocations.containsKey(line.bill.billId)) continue;
          final billSnap = await tx.get(_billsCol(groupId).doc(line.bill.billId));
          if (billSnap.exists && billSnap.data() != null) {
            freshBills[line.bill.billId] =
                BillModel.fromMap(billSnap.data()!, docId: billSnap.id);
          }
        }

        for (final line in lines) {
          final alloc = allocations[line.bill.billId];
          final freshBill = freshBills[line.bill.billId];
          if (alloc == null || freshBill == null) continue;

          final debtor = payment.payerUid;
          final freshSummary = freshBill.participantSummaries[debtor];
          final currentPaid = freshSummary?.paidAmountIdr ?? line.paidIdr;
          final currentDue = freshSummary?.totalDueIdr ?? line.totalDueIdr;
          final newPaid = math.min(currentDue, currentPaid + alloc).toDouble();
          final fullyPaid = newPaid >= currentDue - 0.5;
          final currentStatus = freshSummary?.paymentStatus ?? line.status;
          final PaymentStatus newStatus = fullyPaid
              ? PaymentStatus.paid
              : (currentStatus == PaymentStatus.rejected
                  ? PaymentStatus.unpaid
                  : currentStatus);

          // Status tagihan menjadi `settled` bila semua peserta sudah lunas.
          final allSettled = freshBill.participantSummaries.values.every(
            (s) => s.debtorUid == debtor
                ? fullyPaid
                : s.paymentStatus == PaymentStatus.paid ||
                    s.outstandingIdr <= 0.5,
          );

          final billRef = _billsCol(groupId).doc(line.bill.billId);
          final partRef = billRef.collection('participants').doc(debtor);
          tx.update(partRef, {
            'paid_amount_idr': fullyPaid ? currentDue : newPaid,
            'payment_status': newStatus.name,
            'payment_method': payment.method,
            if (fullyPaid) 'verified_at': now.toIso8601String(),
          });
          tx.update(billRef, {
            'participant_summaries.$debtor.paid_amount_idr':
                fullyPaid ? currentDue : newPaid,
            'participant_summaries.$debtor.payment_status': newStatus.name,
            'status':
                allSettled ? BillStatus.settled.name : BillStatus.open.name,
          });
        }

        tx.update(paymentRef, {
          'status': DebtPaymentStatus.confirmed.name,
          'resolved_at': now.toIso8601String(),
          'allocations': allocations,
        });
      });

      final allocated = allocations.values.fold<double>(0, (s, v) => s + v);
      final remaining = math.max(0, outstandingBefore - allocated).toDouble();
      await _notify(
        receiverUid: payment.payerUid,
        senderUid: requesterUid,
        groupId: groupId,
        type: NotifType.debtPaymentConfirmed,
        message: remaining <= 0.5
            ? 'Pembayaran ${payment.amountIdr.toRupiah()} diterima $payeeName. '
                'Utangmu ke $payeeName sudah LUNAS!'
            : 'Pembayaran ${payment.amountIdr.toRupiah()} diterima $payeeName. '
                'Sisa utangmu: ${remaining.toRupiah()}.',
      );
    } on AppAuthException {
      rethrow;
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Aksi Yang Bayar Dulu: mengingatkan anggota tentang total sisa utangnya.
  Future<void> sendDebtReminder({
    required String groupId,
    required String creditorUid,
    required String debtorUid,
    required double outstandingIdr,
  }) async {
    try {
      await enforceAndRecordReminderCooldown(
        firestore: _firestore,
        groupId: groupId,
        senderUid: creditorUid,
        receiverUid: debtorUid,
      );
      final creditorName = await _nameOf(creditorUid);
      await _notify(
        receiverUid: debtorUid,
        senderUid: creditorUid,
        groupId: groupId,
        type: NotifType.reminder,
        message:
            'Pengingat ramah dari $creditorName: total utangmu saat ini '
            '${outstandingIdr.toRupiah()}. Bisa dibayar lunas atau sebagian.',
      );
    } on AppAuthException {
      rethrow;
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  Future<void> _notify({
    required String receiverUid,
    required String senderUid,
    required String groupId,
    required NotifType type,
    required String message,
  }) async {
    final docRef = _firestore.collection('notifications').doc();
    final notif = AppNotification(
      notifId: docRef.id,
      receiverUid: receiverUid,
      senderUid: senderUid,
      billId: '', // kosong -> notifikasi membuka halaman Utang & Piutang
      groupId: groupId,
      type: type,
      message: message,
      isRead: false,
      createdAt: DateTime.now(),
    );
    await docRef.set(notif.toMap());
  }
}
