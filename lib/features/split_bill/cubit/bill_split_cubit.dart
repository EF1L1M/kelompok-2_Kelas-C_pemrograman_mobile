import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/network/api_response.dart';
import '../../../core/ocr/receipt_text_parser.dart';
import '../../../core/utils/isolate_workers.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../../repositories/open_source_api_repository.dart';
import 'bill_state.dart';

// ============================================================================
// BILL SPLIT CUBIT & PROPORTIONAL CALCULATION ENGINE
// Penanggung Jawab: Anggota 2 (Tabel 1.3, FR-03, FR-04, BR-01..BR-05, Bab 2.9)
// Menerapkan Higher-Order Functions (.fold, .where, .map) TANPA for-loop
// konvensional pada algoritma pembagian proporsional dan pembulatan Rp0.
// ============================================================================

class BillSplitCubit extends Cubit<BillState> {
  final OpenSourceApiRepository _apiRepository;
  final BillSettlementRepository _settlementRepository;

  // Simpan status pembayaran & tanggal asli saat mengedit tagihan yang sudah ada
  // agar peserta yang sudah LUNAS tidak ikut ter-reset jadi belum bayar.
  Map<String, BillParticipantModel> _existingParticipantsByUid = const {};
  DateTime? _existingCreatedAt;
  int _itemIdCounter = 0;

  BillSplitCubit({
    required OpenSourceApiRepository apiRepository,
    required BillSettlementRepository settlementRepository,
  })  : _apiRepository = apiRepository,
        _settlementRepository = settlementRepository,
        super(const BillInitial());

  /// Inisialisasi editor tagihan baru atau mode edit tagihan (UFD-3a & UFD-3b)
  void initializeDraft({
    required List<AppUser> members,
    RichBillDetail? existingBill,
  }) {
    final defaultMemberUids = members.map((m) => m.uid).toSet();

    if (existingBill != null) {
      final b = existingBill.bill;
      _existingCreatedAt = b.createdAt;
      _existingParticipantsByUid = {
        for (final p in existingBill.participants)
          p.participant.debtorUid: p.participant,
      };
      final rate = b.exchangeRate <= 0 ? 1.0 : b.exchangeRate;
      final draftItems = existingBill.items.map((item) {
        final assigned =
            (existingBill.assignmentsByItem[item.itemId] ?? const [])
                .map((a) => a.debtorUid)
                .toSet();
        return DraftBillItem(
          id: item.itemId,
          name: item.itemName,
          qty: item.qty,
          unitPriceOrigin: item.unitPrice,
          assignedMemberUids:
              assigned.isEmpty ? Set<String>.from(defaultMemberUids) : assigned,
        );
      }).toList();

      _recalculateAndEmit(
        title: b.title,
        currencyCode: b.currencyCode,
        exchangeRate: rate,
        rateDate: b.rateDate,
        rateSourceInfo: 'Kurs terkunci pada tagihan (${b.currencyCode})',
        items: draftItems,
        taxOrigin: b.taxAmountIdr / rate,
        serviceOrigin: b.serviceAmountIdr / rate,
        discountOrigin: b.discountAmountIdr / rate,
        groupMembers: members,
      );
      return;
    }

    _existingCreatedAt = null;
    _existingParticipantsByUid = const {};

    // Mulai dengan draft bersih tanpa item fiktif bawaan
    _recalculateAndEmit(
      title: '',
      currencyCode: 'IDR',
      exchangeRate: 1.0,
      rateDate: DateTime.now(),
      rateSourceInfo: 'Rupiah (tanpa konversi)',
      items: const [],
      taxOrigin: 0,
      serviceOrigin: 0,
      discountOrigin: 0,
      groupMembers: members,
    );
  }

  /// Pindai Foto Struk Nyata (kamera / galeri) -> AI Gemini / OCR on-device
  Uint8List? _scannedReceiptBytes;

  Future<void> scanReceiptImage(
    Uint8List imageBytes, {
    bool allowAi = true,
  }) async {
    final currentLoaded = state is BillLoaded ? state as BillLoaded : null;
    if (currentLoaded == null) return;

    emit(
      BillLoading(
        allowAi
            ? 'Membaca teks struk dengan AI / OCR...'
            : 'Membaca teks struk secara lokal (OCR)...',
      ),
    );
    final result = await _apiRepository.scanReceiptImage(
      imageBytes,
      allowAi: allowAi,
    );
    if (result is ApiSuccess<ParsedReceiptDraft>) {
      _scannedReceiptBytes = imageBytes;
    }
    await _applyParsedReceipt(result, currentLoaded, isDemo: false);
  }

  /// Muat Contoh Struk (Demo) untuk presentasi tanpa struk fisik.
  Future<void> loadDemoReceipt(ReceiptPresetType preset) async {
    final currentLoaded = state is BillLoaded ? state as BillLoaded : null;
    if (currentLoaded == null) return;

    emit(const BillLoading('Memuat contoh struk...'));
    final result = await _apiRepository.loadDemoReceipt(preset);
    if (result is ApiSuccess<ParsedReceiptDraft>) {
      _scannedReceiptBytes = null;
    }
    await _applyParsedReceipt(result, currentLoaded, isDemo: true);
  }

  /// Ringkasan hasil baca untuk badge di layar, termasuk peringatan bila
  /// jumlah item hasil OCR tidak sama dengan subtotal yang tercetak di struk.
  static String buildReceiptBadge(
    ParsedReceiptDraft data, {
    required bool isDemo,
  }) {
    final count = data.items.length;
    if (isDemo) {
      return 'Contoh struk (demo): $count item dari "${data.merchantTitle}"';
    }

    final buffer = StringBuffer(
      data.isFromAi
          ? 'AI Gemini membaca $count item dari foto struk. Periksa kembali sebelum disimpan.'
          : 'OCR offline membaca $count item dari foto struk. Cek ulang nama & harga item sebelum disimpan.',
    );
    if (data.fallbackNote.isNotEmpty) {
      buffer.write(' (${data.fallbackNote}.)');
    }
    final printed = data.printedSubtotal;
    if (printed != null && printed > 0) {
      final read = data.itemsSubtotal;
      final mismatch = (read - printed).abs() / printed;
      if (mismatch > 0.01) {
        String fmt(double v) => data.detectedCurrency == 'IDR'
            ? v.toRupiah()
            : '${data.detectedCurrency} ${v.toStringAsFixed(2)}';
        buffer.write(
          ' Subtotal di struk ${fmt(printed)}, hasil baca ${fmt(read)}'
          ' — ada item yang terlewat/salah baca.',
        );
      }
    }
    return buffer.toString();
  }

  Future<void> _applyParsedReceipt(
    ApiResponse<ParsedReceiptDraft> ocrResult,
    BillLoaded currentLoaded, {
    required bool isDemo,
  }) async {
    // Pengguna bisa menutup layar saat OCR masih berjalan.
    if (isClosed) return;
    switch (ocrResult) {
      case ApiSuccess<ParsedReceiptDraft>(:final data):
        final allMemberUids =
            currentLoaded.groupMembers.map((m) => m.uid).toSet();

        final extractedItems = data.items
            .asMap()
            .entries
            .map(
              (entry) => DraftBillItem(
                id: 'ocr_${DateTime.now().millisecondsSinceEpoch}_${entry.key}',
                name: entry.value.name,
                qty: entry.value.qty,
                unitPriceOrigin: entry.value.unitPrice,
                assignedMemberUids: Set<String>.from(allMemberUids),
              ),
            )
            .toList();

        // Jika mata uang hasil deteksi OCR != IDR, langsung ambil kurs dari Frankfurter API v2!
        double rate = 1.0;
        DateTime rateDate = DateTime.now();
        String rateSource = 'Rupiah (tanpa konversi)';

        if (data.detectedCurrency != 'IDR') {
          emit(
            BillLoading(
              'Mengambil kurs ${data.detectedCurrency} ke IDR...',
            ),
          );
          final rateResp = await _apiRepository.fetchExchangeRateToIdr(
            data.detectedCurrency,
          );
          if (rateResp is ApiSuccess<ExchangeRateResult>) {
            rate = rateResp.data.rateToIdr;
            rateDate = rateResp.data.rateDate;
            rateSource = rateResp.data.sourceEndpoint;
          }
          if (isClosed) return;
        }

        // Pertahankan judul yang sudah diketik bila OCR tidak menemukan nama toko.
        final bool noMerchant =
            data.merchantTitle == ReceiptTextParser.defaultTitle;
        final String title = noMerchant && currentLoaded.title.trim().isNotEmpty
            ? currentLoaded.title
            : data.merchantTitle;

        _recalculateAndEmit(
          title: title,
          currencyCode: data.detectedCurrency,
          exchangeRate: rate,
          rateDate: rateDate,
          rateSourceInfo: rateSource,
          items: extractedItems,
          taxOrigin: data.detectedTaxAmount,
          serviceOrigin: data.detectedServiceAmount,
          discountOrigin: data.detectedDiscountAmount,
          groupMembers: currentLoaded.groupMembers,
          ocrIsolateBadge: buildReceiptBadge(data, isDemo: isDemo),
        );

      case ApiFailure<ParsedReceiptDraft>(:final errorMessage):
        emit(
          BillError(
            errorMessage: errorMessage,
            previousLoadedState: currentLoaded,
          ),
        );
        emit(currentLoaded);

      case ApiLoading<ParsedReceiptDraft>():
        break;
    }
  }

  /// Ganti Mata Uang Tagihan & Ambil Kurs dari Frankfurter API v2 (UFD-3b & BR-02)
  Future<void> changeCurrencyAndFetchRate(String newCurrencyCode) async {
    final currentLoaded = state is BillLoaded ? state as BillLoaded : null;
    if (currentLoaded == null) return;

    final code = newCurrencyCode.toUpperCase();
    emit(
      BillLoading(
        'Memperbarui nilai tukar $code ke IDR...',
      ),
    );

    final response = await _apiRepository.fetchExchangeRateToIdr(code);
    switch (response) {
      case ApiSuccess<ExchangeRateResult>(:final data):
        _recalculateAndEmit(
          title: currentLoaded.title,
          currencyCode: code,
          exchangeRate: data.rateToIdr,
          rateDate: data.rateDate,
          rateSourceInfo: data.sourceEndpoint,
          items: currentLoaded.items,
          taxOrigin: currentLoaded.taxOrigin,
          serviceOrigin: currentLoaded.serviceOrigin,
          discountOrigin: currentLoaded.discountOrigin,
          groupMembers: currentLoaded.groupMembers,
          ocrIsolateBadge: currentLoaded.ocrIsolateBadge,
        );

      case ApiFailure<ExchangeRateResult>(:final errorMessage):
        emit(
          BillError(
            errorMessage: errorMessage,
            previousLoadedState: currentLoaded,
          ),
        );
        emit(currentLoaded);

      case ApiLoading<ExchangeRateResult>():
        break;
    }
  }

  /// Override Kurs Manual (Mitigasi Risiko Tabel 2.10 & NFR-03)
  void updateManualExchangeRate(double customRate) {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null || customRate <= 0) return;

    _recalculateAndEmit(
      title: current.title,
      currencyCode: current.currencyCode,
      exchangeRate: customRate,
      rateDate: DateTime.now(),
      rateSourceInfo: 'Kurs manual',
      items: current.items,
      taxOrigin: current.taxOrigin,
      serviceOrigin: current.serviceOrigin,
      discountOrigin: current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  void updateHeaderAndCharges({
    String? title,
    double? taxOrigin,
    double? serviceOrigin,
    double? discountOrigin,
  }) {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null) return;

    _recalculateAndEmit(
      title: title ?? current.title,
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      rateSourceInfo: current.rateSourceInfo,
      items: current.items,
      taxOrigin: taxOrigin ?? current.taxOrigin,
      serviceOrigin: serviceOrigin ?? current.serviceOrigin,
      discountOrigin: discountOrigin ?? current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  void addDraftItem({
    required String name,
    required int qty,
    required double unitPriceOrigin,
  }) {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null) return;

    final allUids = current.groupMembers.map((m) => m.uid).toSet();
    final updatedItems = [
      ...current.items,
      DraftBillItem(
        id: 'item_${DateTime.now().microsecondsSinceEpoch}_${++_itemIdCounter}',
        name: name.trim(),
        qty: qty,
        unitPriceOrigin: unitPriceOrigin,
        assignedMemberUids: allUids,
      ),
    ];

    _recalculateAndEmit(
      title: current.title,
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      rateSourceInfo: current.rateSourceInfo,
      items: updatedItems,
      taxOrigin: current.taxOrigin,
      serviceOrigin: current.serviceOrigin,
      discountOrigin: current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  void updateDraftItem({
    required String itemId,
    required String name,
    required int qty,
    required double unitPriceOrigin,
  }) {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null) return;

    final updatedItems = current.items
        .map(
          (item) => item.id == itemId
              ? item.copyWith(
                  name: name.trim(),
                  qty: qty,
                  unitPriceOrigin: unitPriceOrigin,
                )
              : item,
        )
        .toList();

    _recalculateAndEmit(
      title: current.title,
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      rateSourceInfo: current.rateSourceInfo,
      items: updatedItems,
      taxOrigin: current.taxOrigin,
      serviceOrigin: current.serviceOrigin,
      discountOrigin: current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  void removeDraftItem(String itemId) {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null) return;

    final updatedItems =
        current.items.where((item) => item.id != itemId).toList();

    _recalculateAndEmit(
      title: current.title,
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      rateSourceInfo: current.rateSourceInfo,
      items: updatedItems,
      taxOrigin: current.taxOrigin,
      serviceOrigin: current.serviceOrigin,
      discountOrigin: current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  /// Pulihkan item yang baru saja dihapus (mendukung Undo SnackBar).
  void restoreDraftItem(DraftBillItem item, {int? atIndex}) {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null) return;
    if (current.items.any((existing) => existing.id == item.id)) return;

    final updatedItems = List<DraftBillItem>.from(current.items);
    final insertAt = atIndex == null
        ? updatedItems.length
        : atIndex.clamp(0, updatedItems.length);
    updatedItems.insert(insertAt, item);

    _recalculateAndEmit(
      title: current.title,
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      rateSourceInfo: current.rateSourceInfo,
      items: updatedItems,
      taxOrigin: current.taxOrigin,
      serviceOrigin: current.serviceOrigin,
      discountOrigin: current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  /// Pilih semua anggota untuk seluruh item sekaligus (Bagi Rata Semua).
  void selectAllMembersForAllItems() {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null || current.items.isEmpty) return;

    final allUids = current.groupMembers.map((m) => m.uid).toSet();
    final updatedItems = current.items
        .map(
          (item) => item.copyWith(
            assignedMemberUids: Set<String>.from(allUids),
          ),
        )
        .toList();

    _recalculateAndEmit(
      title: current.title,
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      rateSourceInfo: current.rateSourceInfo,
      items: updatedItems,
      taxOrigin: current.taxOrigin,
      serviceOrigin: current.serviceOrigin,
      discountOrigin: current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  /// Toggle centang anggota pada item tertentu -> Kalkulasi split langsung
  /// berubah seketika secara reaktif (FR-04 & Bukti Demo Tabel 1.3)
  void toggleMemberOnItem({
    required String itemId,
    required String memberUid,
  }) {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null) return;

    final updatedItems = current.items.map((item) {
      if (item.id != itemId) return item;
      final nextSet = Set<String>.from(item.assignedMemberUids);
      if (nextSet.contains(memberUid)) {
        nextSet.remove(memberUid);
      } else {
        nextSet.add(memberUid);
      }
      return item.copyWith(assignedMemberUids: nextSet);
    }).toList();

    _recalculateAndEmit(
      title: current.title,
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      rateSourceInfo: current.rateSourceInfo,
      items: updatedItems,
      taxOrigin: current.taxOrigin,
      serviceOrigin: current.serviceOrigin,
      discountOrigin: current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  /// Pilih semua anggota untuk item tertentu dengan satu ketukan
  void selectAllMembersForItem(String itemId) {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null) return;

    final allUids = current.groupMembers.map((m) => m.uid).toSet();
    final updatedItems = current.items.map((item) {
      if (item.id != itemId) return item;
      return item.copyWith(assignedMemberUids: Set<String>.from(allUids));
    }).toList();

    _recalculateAndEmit(
      title: current.title,
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      rateSourceInfo: current.rateSourceInfo,
      items: updatedItems,
      taxOrigin: current.taxOrigin,
      serviceOrigin: current.serviceOrigin,
      discountOrigin: current.discountOrigin,
      groupMembers: current.groupMembers,
      ocrIsolateBadge: current.ocrIsolateBadge,
    );
  }

  // ==========================================================================
  // INTI ALGORITMA PEMBAGIAN PROPORSIONAL (BR-01, BR-02, BR-03, BAB 2.9)
  // Menggunakan Higher-Order Functions (.fold, .where, .map) TANPA for-loop!
  // ==========================================================================
  void _recalculateAndEmit({
    required String title,
    required String currencyCode,
    required double exchangeRate,
    required DateTime rateDate,
    required String rateSourceInfo,
    required List<DraftBillItem> items,
    required double taxOrigin,
    required double serviceOrigin,
    required double discountOrigin,
    required List<AppUser> groupMembers,
    String? ocrIsolateBadge,
  }) {
    // 1. Sanitasi nilai agar tidak negatif & konversi ke IDR (BR-02 & BR-03)
    final double safeTaxOrigin = math.max(0.0, taxOrigin);
    final double safeServiceOrigin = math.max(0.0, serviceOrigin);
    final double safeDiscountOrigin = math.max(0.0, discountOrigin);

    final double subtotalIdr = items.fold<double>(
      0.0,
      (sum, item) => sum + item.totalIdr(exchangeRate),
    );
    final double assignedSubtotalIdr = items
        .where((item) => item.assignedMemberUids.isNotEmpty)
        .fold<double>(0.0, (sum, item) => sum + item.totalIdr(exchangeRate));

    final double taxIdr = (safeTaxOrigin * exchangeRate).roundToDouble();
    final double serviceIdr =
        (safeServiceOrigin * exchangeRate).roundToDouble();
    final double rawDiscountIdr =
        (safeDiscountOrigin * exchangeRate).roundToDouble();
    final double grossTotalIdr = subtotalIdr + taxIdr + serviceIdr;
    // Batasi diskon agar grand total tidak pernah negatif
    final double effectiveDiscountIdr =
        math.min(rawDiscountIdr, grossTotalIdr).roundToDouble();
    final double grandTotalIdr =
        math.max(0.0, grossTotalIdr - effectiveDiscountIdr).roundToDouble();

    // 2. Hitung subtotal item per anggota dari item yang memiliki penanggung
    final List<ComputedParticipantSplit> rawSplits = groupMembers.map((member) {
      final double memberSubtotal = items
          .where((item) => item.assignedMemberUids.contains(member.uid))
          .fold<double>(
            0.0,
            (sum, item) =>
                sum +
                (item.totalIdr(exchangeRate) / item.assignedMemberUids.length),
          );

      // BR-01: Proporsi pajak, layanan, dan diskon berdasarkan porsi subtotal item bertuan
      final double ratio = assignedSubtotalIdr > 0
          ? (memberSubtotal / assignedSubtotalIdr)
          : 0.0;
      final double memberTax = taxIdr * ratio;
      final double memberService = serviceIdr * ratio;
      final double memberDiscount = effectiveDiscountIdr * ratio;

      final double exactTotal = math.max(
        0.0,
        memberSubtotal + memberTax + memberService - memberDiscount,
      );

      return ComputedParticipantSplit(
        user: member,
        itemsSubtotalIdr: memberSubtotal.roundToDouble(),
        taxShareIdr: memberTax.roundToDouble(),
        serviceShareIdr: memberService.roundToDouble(),
        discountShareIdr: memberDiscount.roundToDouble(),
        totalDueIdr: exactTotal.roundToDouble(),
      );
    }).toList();

    // 3. BR-03: Koreksi selisih pembulatan Rp0 HANYA ketika seluruh item sudah dipilih
    //    anggotanya (mencegah harga item tak bertuan masuk ke peserta terbesar!).
    final bool allAssigned = items.isNotEmpty &&
        items.every((item) => item.assignedMemberUids.isNotEmpty);
    final double sumRounded = rawSplits.fold<double>(
      0.0,
      (sum, s) => sum + s.totalDueIdr,
    );
    final double diffIdr = (allAssigned && grandTotalIdr > 0)
        ? (grandTotalIdr - sumRounded).roundToDouble()
        : 0.0;

    List<ComputedParticipantSplit> finalSplits = rawSplits;
    if (diffIdr != 0 && rawSplits.isNotEmpty) {
      final ComputedParticipantSplit largestParticipant = rawSplits.reduce(
        (curr, next) =>
            next.itemsSubtotalIdr > curr.itemsSubtotalIdr ? next : curr,
      );

      finalSplits = rawSplits.map((split) {
        if (split.user.uid == largestParticipant.user.uid) {
          return ComputedParticipantSplit(
            user: split.user,
            itemsSubtotalIdr: split.itemsSubtotalIdr,
            taxShareIdr: split.taxShareIdr,
            serviceShareIdr: split.serviceShareIdr,
            discountShareIdr: split.discountShareIdr,
            totalDueIdr: math.max(0.0, split.totalDueIdr + diffIdr),
            roundingAdjustmentIdr: diffIdr,
          );
        }
        return split;
      }).toList();
    }

    emit(
      BillLoaded(
        title: title,
        currencyCode: currencyCode,
        exchangeRate: exchangeRate,
        rateDate: rateDate,
        rateSourceInfo: rateSourceInfo,
        items: items,
        taxOrigin: safeTaxOrigin,
        serviceOrigin: safeServiceOrigin,
        discountOrigin: safeDiscountOrigin,
        groupMembers: groupMembers,
        computedSplits: finalSplits,
        subtotalIdr: subtotalIdr,
        taxIdr: taxIdr,
        serviceIdr: serviceIdr,
        discountIdr: effectiveDiscountIdr,
        grandTotalIdr: grandTotalIdr,
        ocrIsolateBadge: ocrIsolateBadge,
        scannedReceiptBytes: _scannedReceiptBytes,
      ),
    );
  }

  /// Membangun daftar peserta untuk disimpan; mempertahankan status `paid`/`pending`
  /// saat mode edit bila nominal peserta tidak bertambah.
  List<BillParticipantModel> buildParticipantsForSubmit({
    required BillLoaded current,
    required String billId,
    required String creatorUid,
    required DateTime now,
    required bool isEdit,
  }) {
    return current.computedSplits
        .where((s) => s.totalDueIdr > 0)
        .map((split) {
          final isCreator = split.user.uid == creatorUid;
          final existing =
              isEdit ? _existingParticipantsByUid[split.user.uid] : null;

          PaymentStatus status;
          DateTime? claimedAt;
          DateTime? verifiedAt;
          // Pembayaran sebagian (fitur Utang & Piutang) tetap terbawa saat edit,
          // dibatasi maksimal sebesar total bagian yang baru.
          final double carriedPaid = existing == null
              ? 0
              : math.min(existing.paidAmountIdr, split.totalDueIdr);

          if (isCreator) {
            status = PaymentStatus.paid;
            claimedAt = existing?.claimedAt ?? now;
            verifiedAt = existing?.verifiedAt ?? now;
          } else if (existing != null &&
              (existing.paymentStatus == PaymentStatus.paid ||
                  existing.paymentStatus == PaymentStatus.pending) &&
              split.totalDueIdr <= existing.totalDueIdr + 0.5) {
            // Nominal tidak bertambah -> pertahankan status Lunas / Menunggu Verifikasi!
            status = existing.paymentStatus;
            claimedAt = existing.claimedAt;
            verifiedAt = existing.verifiedAt;
          } else if (carriedPaid > 0 && carriedPaid >= split.totalDueIdr - 0.5) {
            // Cicilan yang sudah diterima ternyata menutup seluruh bagian baru.
            status = PaymentStatus.paid;
            claimedAt = existing?.claimedAt;
            verifiedAt = existing?.verifiedAt ?? now;
          } else {
            status = PaymentStatus.unpaid;
            claimedAt = null;
            verifiedAt = null;
          }

          return BillParticipantModel(
            participantId: 'part_${billId}_${split.user.uid}',
            billId: billId,
            debtorUid: split.user.uid,
            itemsSubtotalIdr: split.itemsSubtotalIdr,
            taxShareIdr: split.taxShareIdr,
            serviceShareIdr: split.serviceShareIdr,
            discountShareIdr: split.discountShareIdr,
            totalDueIdr: split.totalDueIdr,
            paymentStatus: status,
            claimedAt: claimedAt,
            verifiedAt: verifiedAt,
            paidAmountIdr:
                status == PaymentStatus.paid ? split.totalDueIdr : carriedPaid,
          );
        })
        .toList();
  }

  /// Simpan Tagihan ke Database (BILLS, BILL_ITEMS, ITEM_ASSIGNMENTS, BILL_PARTICIPANTS)
  /// dan picu Push Notification "Tagihan Baru" (UFD-3b, BR-05, FR-06)
  Future<BillModel?> submitBill({
    required String groupId,
    required String creatorUid,
    String? existingBillId,
  }) async {
    final current = state is BillLoaded ? state as BillLoaded : null;
    if (current == null || !current.allItemsAssigned) return null;

    if (current.grandTotalIdr <= 0) {
      emit(
        BillError(
          errorMessage:
              'Total tagihan harus lebih besar dari Rp 0. Periksa kembali nominal diskon atau item pesanan.',
          previousLoadedState: current,
        ),
      );
      emit(current);
      return null;
    }

    final bool isEdit = existingBillId != null;
    final String billId =
        existingBillId ?? 'bill_${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();

    final participants = buildParticipantsForSubmit(
      current: current,
      billId: billId,
      creatorUid: creatorUid,
      now: now,
      isEdit: isEdit,
    );

    if (participants.isEmpty) {
      emit(
        BillError(
          errorMessage: 'Tidak ada peserta dengan nominal tagihan di atas Rp 0.',
          previousLoadedState: current,
        ),
      );
      emit(current);
      return null;
    }

    final billModel = BillModel(
      billId: billId,
      groupId: groupId,
      creatorUid: creatorUid,
      title: current.title.trim().isEmpty
          ? 'Tagihan Patungan'
          : current.title.trim(),
      currencyCode: current.currencyCode,
      exchangeRate: current.exchangeRate,
      rateDate: current.rateDate,
      subtotalIdr: current.subtotalIdr,
      taxAmountIdr: current.taxIdr,
      serviceAmountIdr: current.serviceIdr,
      discountAmountIdr: current.discountIdr,
      grandTotalIdr: current.grandTotalIdr,
      receiptUrl:
          current.ocrIsolateBadge != null ? 'ocr_scanned_receipt.jpg' : '',
      status: BillStatus.open,
      createdAt: isEdit ? (_existingCreatedAt ?? now) : now,
    );

    final List<BillItemModel> itemModels = current.items
        .map(
          (draft) => BillItemModel(
            itemId: draft.id,
            billId: billId,
            itemName: draft.name,
            qty: draft.qty,
            unitPrice: draft.unitPriceOrigin,
            priceIdr: draft.totalIdr(current.exchangeRate),
          ),
        )
        .toList();

    final Map<String, List<ItemAssignmentModel>> assignmentsByItem = {
      for (final draft in current.items)
        draft.id: draft.assignedMemberUids.map((uid) {
          final share = (draft.totalIdr(current.exchangeRate) /
                  draft.assignedMemberUids.length)
              .roundToDouble();
          return ItemAssignmentModel(
            assignmentId: 'asg_${draft.id}_$uid',
            itemId: draft.id,
            debtorUid: uid,
            shareIdr: share,
          );
        }).toList(),
    };

    return _settlementRepository.saveNewOrUpdatedBill(
      bill: billModel,
      items: itemModels,
      assignmentsByItem: assignmentsByItem,
      participants: participants,
      isEdit: isEdit,
    );
  }
}
