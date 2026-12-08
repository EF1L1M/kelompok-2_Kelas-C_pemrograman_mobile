import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_split_bill/core/exceptions/auth_exception.dart';
import 'package:smart_split_bill/core/extensions/format_extensions.dart';
import 'package:smart_split_bill/core/services/notification_service.dart';
import 'package:smart_split_bill/core/theme/app_theme.dart';
import 'package:smart_split_bill/core/utils/form_validator_mixin.dart';
import 'package:smart_split_bill/core/widgets/app_components.dart';
import 'package:smart_split_bill/features/settings/cubit/app_settings_cubit.dart';
import 'package:smart_split_bill/features/settings/presentation/legal_document_screen.dart';
import 'package:smart_split_bill/features/settlement/presentation/code_showcase_screen.dart';
import 'package:smart_split_bill/features/settlement/presentation/notification_center_screen.dart';
import 'package:smart_split_bill/features/split_bill/cubit/bill_split_cubit.dart';
import 'package:smart_split_bill/features/split_bill/cubit/bill_state.dart';
import 'package:smart_split_bill/models/erd_models.dart';
import 'package:smart_split_bill/repositories/bill_settlement_repository.dart';
import 'package:smart_split_bill/repositories/open_source_api_repository.dart';

class _TestValidator with FormValidatorMixin {}

void main() {
  final now = DateTime(2026, 11, 20, 19, 30);
  final members = [
    AppUser(
      uid: 'u_andi',
      fullName: 'Andi Pratama',
      email: 'andi@example.com',
      photoUrl: '',
      createdAt: now,
    ),
    AppUser(
      uid: 'u_budi',
      fullName: 'Budi Santoso',
      email: 'budi@example.com',
      photoUrl: '',
      createdAt: now,
    ),
    AppUser(
      uid: 'u_citra',
      fullName: 'Citra Lestari',
      email: 'citra@example.com',
      photoUrl: '',
      createdAt: now,
    ),
  ];

  group('BagiTigaKan Business Rules, Edge Cases & Auth Mapping Tests', () {
    test('Extension CurrencyFormatter memformat angka ke Rupiah (Rp 25.000)',
        () {
      expect(25000.toRupiah(), 'Rp 25.000');
      expect(1250500.toRupiah(), 'Rp 1.250.500');
    });

    test(
      'Draft baru mulai bersih (tanpa item fiktif) & BR-01..BR-03 menjamin selisih pembulatan Rp 0',
      () {
        final cubit = BillSplitCubit(
          apiRepository: OpenSourceApiRepository(),
          settlementRepository: BillSettlementRepository(),
        );

        cubit.initializeDraft(members: members);
        final initialLoaded = cubit.state as BillLoaded;
        expect(initialLoaded.items, isEmpty);
        expect(initialLoaded.allItemsAssigned, isFalse);

        // Tambahkan 2 menu dengan harga tidak habis dibagi 3 agar uji pembulatan Rp 0
        cubit.addDraftItem(name: 'Pizza Sharing', qty: 1, unitPriceOrigin: 100000);
        cubit.addDraftItem(name: 'Es Teh', qty: 2, unitPriceOrigin: 12500);
        cubit.updateHeaderAndCharges(
          title: 'Nongkrong Malam',
          taxOrigin: 12500,
          serviceOrigin: 6250,
          discountOrigin: 5000,
        );

        final loaded = cubit.state as BillLoaded;
        expect(loaded.allItemsAssigned, isTrue);
        expect(loaded.roundingDifferenceIdr, 0.0);
        expect(loaded.sumOfParticipantTotalsIdr, loaded.grandTotalIdr);
      },
    );

    test(
      'Diskon melebihi subtotal / input negatif tidak pernah menghasilkan nominal negatif',
      () {
        final cubit = BillSplitCubit(
          apiRepository: OpenSourceApiRepository(),
          settlementRepository: BillSettlementRepository(),
        );

        cubit.initializeDraft(members: members);
        cubit.addDraftItem(name: 'Kopi', qty: 1, unitPriceOrigin: 30000);
        cubit.updateHeaderAndCharges(
          taxOrigin: -5000,
          serviceOrigin: -2000,
          discountOrigin: 999999,
        );

        final loaded = cubit.state as BillLoaded;
        expect(loaded.taxIdr, 0.0);
        expect(loaded.serviceIdr, 0.0);
        expect(loaded.grandTotalIdr, 0.0);
        for (final split in loaded.computedSplits) {
          expect(split.totalDueIdr, greaterThanOrEqualTo(0.0));
        }
      },
    );

    test(
      'Item yang belum dipilih anggotanya tidak membebani peserta terbesar saat pratinjau',
      () {
        final cubit = BillSplitCubit(
          apiRepository: OpenSourceApiRepository(),
          settlementRepository: BillSettlementRepository(),
        );

        cubit.initializeDraft(members: members);
        cubit.addDraftItem(name: 'Nasi Goreng', qty: 1, unitPriceOrigin: 30000);
        cubit.addDraftItem(name: 'Steak Mahal', qty: 1, unitPriceOrigin: 300000);

        final loadedWithBoth = cubit.state as BillLoaded;
        final steakId = loadedWithBoth.items.last.id;

        // Hilangkan semua anggota dari Steak Mahal
        for (final m in members) {
          cubit.toggleMemberOnItem(itemId: steakId, memberUid: m.uid);
        }

        final afterUnassign = cubit.state as BillLoaded;
        expect(afterUnassign.allItemsAssigned, isFalse);
        // Total yang dibebankan ke peserta hanya Rp 30.000 (Nasi Goreng), bukan Rp 330.000!
        expect(afterUnassign.sumOfParticipantTotalsIdr, 30000.0);
      },
    );

    test(
      'Mode Edit mempertahankan status LUNAS peserta jika nominal bagiannya tidak bertambah',
      () {
        final cubit = BillSplitCubit(
          apiRepository: OpenSourceApiRepository(),
          settlementRepository: BillSettlementRepository(),
        );

        final existingBill = BillModel(
          billId: 'b_edit_1',
          groupId: 'g1',
          creatorUid: 'u_andi',
          title: 'Makan Siang',
          currencyCode: 'IDR',
          exchangeRate: 1.0,
          rateDate: now,
          subtotalIdr: 90000,
          taxAmountIdr: 0,
          serviceAmountIdr: 0,
          discountAmountIdr: 0,
          grandTotalIdr: 90000,
          status: BillStatus.open,
          createdAt: now,
        );

        const item = BillItemModel(
          itemId: 'i1',
          billId: 'b_edit_1',
          itemName: 'Paket Ayam',
          qty: 3,
          unitPrice: 30000,
          priceIdr: 90000,
        );

        final rich = RichBillDetail(
          bill: existingBill,
          creator: members[0],
          items: const [item],
          assignmentsByItem: {
            'i1': members
                .map(
                  (m) => ItemAssignmentModel(
                    assignmentId: 'a_${m.uid}',
                    itemId: 'i1',
                    debtorUid: m.uid,
                    shareIdr: 30000,
                  ),
                )
                .toList(),
          },
          participants: [
            ParticipantWithProfile(
              participant: BillParticipantModel(
                participantId: 'p_andi',
                billId: 'b_edit_1',
                debtorUid: 'u_andi',
                itemsSubtotalIdr: 30000,
                taxShareIdr: 0,
                serviceShareIdr: 0,
                discountShareIdr: 0,
                totalDueIdr: 30000,
                paymentStatus: PaymentStatus.paid,
                claimedAt: now,
                verifiedAt: now,
              ),
              user: members[0],
              assignedItems: const [],
            ),
            ParticipantWithProfile(
              participant: BillParticipantModel(
                participantId: 'p_budi',
                billId: 'b_edit_1',
                debtorUid: 'u_budi',
                itemsSubtotalIdr: 30000,
                taxShareIdr: 0,
                serviceShareIdr: 0,
                discountShareIdr: 0,
                totalDueIdr: 30000,
                paymentStatus: PaymentStatus.paid,
                claimedAt: now,
                verifiedAt: now,
              ),
              user: members[1],
              assignedItems: const [],
            ),
            ParticipantWithProfile(
              participant: const BillParticipantModel(
                participantId: 'p_citra',
                billId: 'b_edit_1',
                debtorUid: 'u_citra',
                itemsSubtotalIdr: 30000,
                taxShareIdr: 0,
                serviceShareIdr: 0,
                discountShareIdr: 0,
                totalDueIdr: 30000,
                paymentStatus: PaymentStatus.unpaid,
              ),
              user: members[2],
              assignedItems: const [],
            ),
          ],
        );

        cubit.initializeDraft(members: members, existingBill: rich);
        // Edit judul saja (nominal tetap Rp 30.000)
        cubit.updateHeaderAndCharges(title: 'Makan Siang Bareng');

        final loaded = cubit.state as BillLoaded;
        final builtParts = cubit.buildParticipantsForSubmit(
          current: loaded,
          billId: 'b_edit_1',
          creatorUid: 'u_andi',
          now: DateTime.now(),
          isEdit: true,
        );

        final budiPart = builtParts.firstWhere((p) => p.debtorUid == 'u_budi');
        final citraPart =
            builtParts.firstWhere((p) => p.debtorUid == 'u_citra');
        expect(budiPart.paymentStatus, PaymentStatus.paid);
        expect(citraPart.paymentStatus, PaymentStatus.unpaid);
      },
    );

    test(
      'Higher-Order Balance & Actionable Bills: hitung utang & piutang lintas grup',
      () {
        final repo = BillSettlementRepository();
        final group = GroupModel(
          groupId: 'g1',
          groupName: 'Grup Kos',
          inviteCode: 'KOS123',
          adminUid: 'u1',
          memberUids: const ['u1', 'u2'],
          createdAt: now,
        );

        final bill = BillModel(
          billId: 'b1',
          groupId: 'g1',
          creatorUid: 'u1',
          title: 'Makan Malam',
          currencyCode: 'IDR',
          exchangeRate: 1.0,
          rateDate: now,
          subtotalIdr: 100000,
          taxAmountIdr: 0,
          serviceAmountIdr: 0,
          discountAmountIdr: 0,
          grandTotalIdr: 100000,
          status: BillStatus.open,
          participantSummaries: const {
            'u1': BillParticipantSummary(
              debtorUid: 'u1',
              totalDueIdr: 50000,
              paymentStatus: PaymentStatus.paid,
            ),
            'u2': BillParticipantSummary(
              debtorUid: 'u2',
              totalDueIdr: 50000,
              paymentStatus: PaymentStatus.unpaid,
            ),
          },
          createdAt: now,
        );

        final creatorBal = repo.calculateUserBalanceFromBills(
          userUid: 'u1',
          bills: [bill],
        );
        expect(creatorBal.totalOwedToYouIdr, 50000);
        expect(creatorBal.totalYouOweIdr, 0);

        final debtorBal = repo.calculateUserBalanceFromBills(
          userUid: 'u2',
          bills: [bill],
        );
        expect(debtorBal.totalYouOweIdr, 50000);
        expect(debtorBal.totalOwedToYouIdr, 0);

        final actionable = repo.buildActionableBills(
          userUid: 'u2',
          groups: [group],
          bills: [bill],
        );
        expect(actionable.length, 1);
        expect(actionable.first.amountIdr, 50000);
      },
    );

    test('Firebase Auth error codes terpetakan ke pesan Bahasa Indonesia', () {
      expect(
        AppAuthException.fromFirebaseCode('email-already-in-use').message,
        contains('sudah terdaftar'),
      );
      expect(
        AppAuthException.fromFirebaseCode('invalid-credential').message,
        contains('salah'),
      );
      expect(
        AppAuthException.fromFirebaseCode('permission-denied').code,
        'permission-denied',
      );
    });

    test('FormValidatorMixin memvalidasi email, kata sandi kuat, dan nama lengkap',
        () {
      final validator = _TestValidator();
      expect(validator.validateEmail(''), isNotNull);
      expect(validator.validateEmail('bukan-email'), isNotNull);
      expect(validator.validateEmail('fake@mailinator.com'), isNotNull);
      expect(validator.validateEmail('mahasiswa@unhas.ac.id'), isNull);

      expect(validator.validatePassword('12345'), isNotNull);
      expect(validator.validatePassword('aman1234'), isNull);

      // Kebijakan sandi kuat saat registrasi
      expect(validator.validateStrongPassword('12345678'), isNotNull);
      expect(validator.validateStrongPassword('Password'), isNotNull);
      expect(validator.validateStrongPassword('lemah1234'), isNotNull);
      expect(validator.validateStrongPassword('Password123'), isNotNull);
      expect(validator.validateStrongPassword('BagiTiga2026'), isNull);

      final report = validator.evaluatePasswordStrength('BagiTiga2026!');
      expect(report.meetsPolicy, isTrue);
      expect(report.score, 4);

      expect(validator.validateFullName('A'), isNotNull);
      expect(validator.validateFullName('12345'), isNotNull);
      expect(validator.validateFullName('Tsaqif Ausaf'), isNull);

      expect(
        AppAuthException.fromFirebaseCode('email-not-verified').message,
        contains('belum terverifikasi'),
      );
      expect(
        AppAuthException.fromFirebaseCode('popup-closed-by-user').message,
        contains('dibatalkan'),
      );
    });

    test('Multi-currency manual rate tetap menjamin selisih pembulatan Rp 0',
        () {
      final cubit = BillSplitCubit(
        apiRepository: OpenSourceApiRepository(),
        settlementRepository: BillSettlementRepository(),
      );

      cubit.initializeDraft(members: members);
      cubit.updateManualExchangeRate(16250.0);
      cubit.addDraftItem(name: 'SaaS Shared Seat', qty: 1, unitPriceOrigin: 10);
      cubit.updateHeaderAndCharges(
        title: 'Patungan Cursor USD',
        taxOrigin: 1.0,
        discountOrigin: 0.5,
      );

      final loaded = cubit.state as BillLoaded;
      expect(loaded.exchangeRate, 16250.0);
      expect(loaded.roundingDifferenceIdr, 0.0);
      expect(loaded.sumOfParticipantTotalsIdr, loaded.grandTotalIdr);
    });

    test('buildShareableBillSummary menghasilkan teks rincian siap salin ke chat',
        () {
      final repo = BillSettlementRepository();
      final bill = BillModel(
        billId: 'b_share',
        groupId: 'g1',
        creatorUid: 'u_andi',
        title: 'Nongkrong Kopi',
        currencyCode: 'IDR',
        exchangeRate: 1.0,
        rateDate: now,
        subtotalIdr: 60000,
        taxAmountIdr: 0,
        serviceAmountIdr: 0,
        discountAmountIdr: 0,
        grandTotalIdr: 60000,
        status: BillStatus.open,
        createdAt: now,
      );

      final rich = RichBillDetail(
        bill: bill,
        creator: members[0],
        items: const [],
        assignmentsByItem: const {},
        participants: [
          ParticipantWithProfile(
            participant: const BillParticipantModel(
              participantId: 'p1',
              billId: 'b_share',
              debtorUid: 'u_andi',
              itemsSubtotalIdr: 30000,
              taxShareIdr: 0,
              serviceShareIdr: 0,
              discountShareIdr: 0,
              totalDueIdr: 30000,
              paymentStatus: PaymentStatus.paid,
            ),
            user: members[0],
            assignedItems: const [],
          ),
          ParticipantWithProfile(
            participant: const BillParticipantModel(
              participantId: 'p2',
              billId: 'b_share',
              debtorUid: 'u_budi',
              itemsSubtotalIdr: 30000,
              taxShareIdr: 0,
              serviceShareIdr: 0,
              discountShareIdr: 0,
              totalDueIdr: 30000,
              paymentStatus: PaymentStatus.unpaid,
            ),
            user: members[1],
            assignedItems: const [],
          ),
        ],
      );

      final summary = repo.buildShareableBillSummary(rich);
      expect(summary, contains('BagiTigaKan — Nongkrong Kopi'));
      expect(summary, contains('Andi Pratama'));
      expect(summary, contains('Budi Santoso: Rp 30.000 (Belum Bayar)'));
      expect(summary, contains('https://bagitigakan.web.app'));

      // Uji status pembayaran parsial pada ringkasan siap salin
      final richPartial = RichBillDetail(
        bill: bill,
        creator: members[0],
        items: const [],
        assignmentsByItem: const {},
        participants: [
          rich.participants.first,
          ParticipantWithProfile(
            participant: const BillParticipantModel(
              participantId: 'p2',
              billId: 'b_share',
              debtorUid: 'u_budi',
              itemsSubtotalIdr: 30000,
              taxShareIdr: 0,
              serviceShareIdr: 0,
              discountShareIdr: 0,
              totalDueIdr: 30000,
              paidAmountIdr: 10000,
              paymentStatus: PaymentStatus.unpaid,
            ),
            user: members[1],
            assignedItems: const [],
          ),
        ],
      );
      final partialSummary = repo.buildShareableBillSummary(richPartial);
      expect(
        partialSummary,
        contains('Budi Santoso: Rp 30.000 (Sudah bayar Rp 10.000, sisa Rp 20.000)'),
      );
    });

    testWidgets(
      'Widget test: CodeShowcaseScreen & identitas BagiTigaKan render tanpa error',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CodeShowcaseScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bukti Kode & 6 Syarat Minimum'), findsOneWidget);
        expect(find.byType(BagiTigaKanLogo), findsOneWidget);
        expect(find.textContaining('Anggota 1'), findsOneWidget);
      },
    );

    test(
      'Serialisasi AppUser.paymentInfo & BillParticipantModel.paymentMethod tersimpan utuh',
      () {
        final user = AppUser(
          uid: 'u_rek',
          fullName: 'Andi Pratama',
          email: 'andi@gmail.com',
          photoUrl: '',
          paymentInfo: 'BCA 1234567890 a.n. Andi',
          createdAt: now,
        );
        final roundTripUser = AppUser.fromMap(user.toMap(), docId: user.uid);
        expect(roundTripUser.paymentInfo, 'BCA 1234567890 a.n. Andi');
        expect(
          roundTripUser.copyWith(paymentInfo: 'GoPay 08123456789').paymentInfo,
          'GoPay 08123456789',
        );

        const part = BillParticipantModel(
          participantId: 'p_qris',
          billId: 'b1',
          debtorUid: 'u_budi',
          itemsSubtotalIdr: 45000,
          taxShareIdr: 4500,
          serviceShareIdr: 0,
          discountShareIdr: 0,
          totalDueIdr: 49500,
          paymentStatus: PaymentStatus.pending,
          paymentMethod: 'QRIS',
        );
        final roundTripPart = BillParticipantModel.fromMap(part.toMap());
        expect(roundTripPart.paymentMethod, 'QRIS');
        expect(roundTripPart.paymentStatus, PaymentStatus.pending);
      },
    );

    test(
      'buildActionableBills menyinkronkan pembayaran pending dari Utang Bareng',
      () {
        final repo = BillSettlementRepository();
        final group = GroupModel(
          groupId: 'g_sync',
          groupName: 'Grup Nongkrong',
          inviteCode: 'NGK123',
          adminUid: 'u1',
          memberUids: const ['u1', 'u2'],
          createdAt: now,
        );
        final bill = BillModel(
          billId: 'b_sync',
          groupId: 'g_sync',
          creatorUid: 'u1',
          title: 'Kopi Sore',
          currencyCode: 'IDR',
          exchangeRate: 1.0,
          rateDate: now,
          subtotalIdr: 80000,
          taxAmountIdr: 0,
          serviceAmountIdr: 0,
          discountAmountIdr: 0,
          grandTotalIdr: 80000,
          status: BillStatus.open,
          participantSummaries: const {
            'u1': BillParticipantSummary(
              debtorUid: 'u1',
              totalDueIdr: 40000,
              paidAmountIdr: 40000,
              paymentStatus: PaymentStatus.paid,
            ),
            'u2': BillParticipantSummary(
              debtorUid: 'u2',
              totalDueIdr: 40000,
              paymentStatus: PaymentStatus.unpaid,
            ),
          },
          createdAt: now,
        );
        final pendingPay = DebtPaymentModel(
          paymentId: 'pay_1',
          groupId: 'g_sync',
          payerUid: 'u2',
          payeeUid: 'u1',
          amountIdr: 40000,
          method: 'QRIS',
          note: '',
          status: DebtPaymentStatus.pending,
          createdAt: now,
        );

        final creatorItems = repo.buildActionableBills(
          userUid: 'u1',
          groups: [group],
          bills: [bill],
          pendingPayments: [pendingPay],
        );
        expect(creatorItems.length, 1);
        expect(creatorItems.first.pendingVerificationCount, 1);

        final debtorItems = repo.buildActionableBills(
          userUid: 'u2',
          groups: [group],
          bills: [bill],
          pendingPayments: [pendingPay],
        );
        expect(debtorItems.length, 1);
        expect(debtorItems.first.myStatus, PaymentStatus.pending);
      },
    );

    test(
      'AppAuthException.friendlyMessage tidak pernah membocorkan teks teknis mentah',
      () {
        expect(
          AppAuthException.friendlyMessage(
            Exception('Internal stack trace failure'),
            fallback: 'Gagal memproses data.',
          ),
          'Gagal memproses data.',
        );
        expect(
          AppAuthException.friendlyMessage(
            AppAuthException.fromFirebaseCode('requires-recent-login'),
          ),
          contains('masuk ulang'),
        );
        expect(
          AppAuthException.friendlyMessage(
            Exception('SocketException: Failed host lookup'),
          ),
          contains('koneksi internetmu'),
        );
      },
    );
  });

  group('Pengaturan, Mode Gelap & Dokumen Legal', () {
    test(
      'AppSettingsCubit menyimpan & memuat ulang tema, mata uang, AI OCR, banner, dan haptic',
      () async {
        SharedPreferences.setMockInitialValues({});
        final cubit = AppSettingsCubit();
        await cubit.load();

        expect(cubit.state.themeMode, ThemeMode.system);
        expect(cubit.state.defaultCurrency, 'IDR');
        expect(cubit.state.enableAiReceiptScan, isTrue);
        expect(cubit.state.enableInAppBanner, isTrue);
        expect(cubit.state.enableHaptics, isTrue);

        await cubit.setThemeMode(ThemeMode.dark);
        await cubit.setDefaultCurrency('USD');
        await cubit.setEnableAiReceiptScan(false);
        await cubit.setEnableInAppBanner(false);
        await cubit.setEnableHaptics(false);

        expect(AppHaptics.enabled, isFalse);
        expect(NotificationService.instance.bannersEnabled, isFalse);

        // Pastikan tersimpan ke SharedPreferences saat aplikasi dibuka ulang
        final reloaded = AppSettingsCubit();
        await reloaded.load();
        expect(reloaded.state.themeMode, ThemeMode.dark);
        expect(reloaded.state.defaultCurrency, 'USD');
        expect(reloaded.state.enableAiReceiptScan, isFalse);
        expect(reloaded.state.enableInAppBanner, isFalse);
        expect(reloaded.state.enableHaptics, isFalse);

        // Kembalikan state global agar tidak memengaruhi test lain
        await reloaded.setEnableInAppBanner(true);
        await reloaded.setEnableHaptics(true);
        await cubit.close();
        await reloaded.close();
      },
    );

    test('AppTheme lightTheme & darkTheme menyediakan AppPalette berbeda', () {
      final lightPalette = AppTheme.lightTheme.extension<AppPalette>();
      final darkPalette = AppTheme.darkTheme.extension<AppPalette>();
      expect(lightPalette, isNotNull);
      expect(darkPalette, isNotNull);
      expect(lightPalette!.canvas, isNot(darkPalette!.canvas));
      expect(lightPalette.surface, isNot(darkPalette.surface));
      expect(lightPalette.ink, isNot(darkPalette.ink));
    });

    testWidgets(
      'LegalDocumentScreen menampilkan Kebijakan Privasi & Syarat Ketentuan di Mode Gelap',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.dark,
            home: const LegalDocumentScreen(type: LegalDocumentType.privacy),
          ),
        );
        expect(find.text('Kebijakan Privasi'), findsWidgets);
        await tester.scrollUntilVisible(
          find.textContaining('dukungan@bagitigakan.app'),
          300,
        );
        expect(find.textContaining('dukungan@bagitigakan.app'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey('terms_app'),
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.dark,
            home: const LegalDocumentScreen(type: LegalDocumentType.terms),
          ),
        );
        expect(find.text('Syarat & Ketentuan'), findsWidgets);
        await tester.scrollUntilVisible(
          find.textContaining('Bukan Lembaga Keuangan'),
          200,
        );
        expect(find.textContaining('Bukan Lembaga Keuangan'), findsOneWidget);
      },
    );
  });

  group('Upgrade UI/UX (v0.10.0)', () {
    test(
      'BillSplitCubit.selectAllMembersForAllItems & restoreDraftItem menjaga selisih Rp 0',
      () async {
        final cubit = BillSplitCubit(
          apiRepository: OpenSourceApiRepository(),
          settlementRepository: BillSettlementRepository(),
        );
        cubit.initializeDraft(members: members);
        cubit.updateHeaderAndCharges(title: 'Makan Siang Tim');
        cubit.addDraftItem(name: 'Nasi Goreng', qty: 1, unitPriceOrigin: 30000);
        cubit.addDraftItem(name: 'Es Teh', qty: 2, unitPriceOrigin: 8000);

        var loaded = cubit.state as BillLoaded;
        final firstItem = loaded.items.first;

        // Kosongkan penanggung pada item pertama lalu uji unassignedItemCount
        for (final m in members) {
          cubit.toggleMemberOnItem(itemId: firstItem.id, memberUid: m.uid);
        }
        loaded = cubit.state as BillLoaded;
        expect(loaded.unassignedItemCount, 1);
        expect(loaded.allItemsSplitEqually, isFalse);

        // Bagi Rata Semua -> semua item memilih seluruh anggota & selisih Rp 0
        cubit.selectAllMembersForAllItems();
        loaded = cubit.state as BillLoaded;
        expect(loaded.unassignedItemCount, 0);
        expect(loaded.allItemsSplitEqually, isTrue);
        expect(loaded.roundingDifferenceIdr, 0);

        // Hapus item pertama lalu pulihkan (Undo) pada indeks semula
        final removed = loaded.items.first;
        cubit.removeDraftItem(removed.id);
        expect((cubit.state as BillLoaded).items.length, 1);

        cubit.restoreDraftItem(removed, atIndex: 0);
        loaded = cubit.state as BillLoaded;
        expect(loaded.items.length, 2);
        expect(loaded.items.first.id, removed.id);
        expect(loaded.roundingDifferenceIdr, 0);
        await cubit.close();
      },
    );

    test(
      'NotificationCenterScreen.groupByDateSection mengelompokkan Hari Ini, Kemarin, Sebelumnya',
      () {
        final refNow = DateTime(2026, 12, 8, 19, 0);
        final list = [
          AppNotification(
            notifId: 'n1',
            receiverUid: 'u1',
            senderUid: 'u2',
            groupId: 'g1',
            billId: 'b1',
            type: NotifType.newBill,
            message: 'Hari ini',
            isRead: false,
            createdAt: DateTime(2026, 12, 8, 10, 30),
          ),
          AppNotification(
            notifId: 'n2',
            receiverUid: 'u1',
            senderUid: 'u2',
            groupId: 'g1',
            billId: 'b2',
            type: NotifType.verified,
            message: 'Kemarin',
            isRead: true,
            createdAt: DateTime(2026, 12, 7, 14, 0),
          ),
          AppNotification(
            notifId: 'n3',
            receiverUid: 'u1',
            senderUid: 'u2',
            groupId: 'g1',
            billId: 'b3',
            type: NotifType.reminder,
            message: 'Minggu lalu',
            isRead: true,
            createdAt: DateTime(2026, 12, 1, 9, 0),
          ),
        ];

        final sections = NotificationCenterScreen.groupByDateSection(
          list,
          now: refNow,
        );
        expect(sections.map((s) => s.label).toList(), [
          'Hari Ini',
          'Kemarin',
          'Sebelumnya',
        ]);
        expect(sections[0].items.single.notifId, 'n1');
        expect(sections[1].items.single.notifId, 'n2');
        expect(sections[2].items.single.notifId, 'n3');
      },
    );

    testWidgets(
      'AvatarStack, CircularProgressRing & AppFeedback render mulus di Mode Gelap',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.dark,
            scrollBehavior: const AppScrollBehavior(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    const AvatarStack(
                      maxVisible: 3,
                      items: [
                        AvatarStackItem(initials: 'AP', photoUrl: ''),
                        AvatarStackItem(initials: 'BS', photoUrl: ''),
                        AvatarStackItem(initials: 'CL', photoUrl: ''),
                        AvatarStackItem(initials: 'DR', photoUrl: ''),
                        AvatarStackItem(initials: 'EF', photoUrl: ''),
                      ],
                    ),
                    const CircularProgressRing(
                      progress: 0.75,
                      centerText: '3/4',
                    ),
                    ElevatedButton(
                      onPressed: () => AppFeedback.showSnackBar(
                        context,
                        'Item dihapus.',
                        actionLabel: 'Urungkan',
                        onAction: () {},
                      ),
                      child: const Text('Trigger'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('+2'), findsOneWidget);
        expect(find.text('3/4'), findsOneWidget);

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        expect(find.text('Item dihapus.'), findsOneWidget);
        expect(find.text('Urungkan'), findsOneWidget);
      },
    );
  });
}
