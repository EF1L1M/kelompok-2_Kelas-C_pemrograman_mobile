import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/exceptions/auth_exception.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../../repositories/debt_ledger_repository.dart';

class SettlementViewState {
  final RichBillDetail? detail;
  final List<DebtPaymentModel> pendingPayments;
  final bool isLoading;
  final String? actionMessage;
  final bool isError;

  const SettlementViewState({
    this.detail,
    this.pendingPayments = const [],
    this.isLoading = true,
    this.actionMessage,
    this.isError = false,
  });

  SettlementViewState copyWith({
    RichBillDetail? detail,
    List<DebtPaymentModel>? pendingPayments,
    bool? isLoading,
    String? actionMessage,
    bool? isError,
  }) =>
      SettlementViewState(
        detail: detail ?? this.detail,
        pendingPayments: pendingPayments ?? this.pendingPayments,
        isLoading: isLoading ?? this.isLoading,
        actionMessage: actionMessage,
        isError: isError ?? false,
      );
}

class SettlementCubit extends Cubit<SettlementViewState> {
  final BillSettlementRepository _repository;
  final DebtLedgerRepository _debtLedgerRepository;
  StreamSubscription<RichBillDetail?>? _billSub;
  StreamSubscription<List<DebtPaymentModel>>? _pendingSub;

  SettlementCubit(
    this._repository, {
    DebtLedgerRepository? debtLedgerRepository,
  })  : _debtLedgerRepository = debtLedgerRepository ?? DebtLedgerRepository(),
        super(const SettlementViewState());

  void watchBill({
    required String groupId,
    required String billId,
  }) {
    _billSub?.cancel();
    _pendingSub?.cancel();
    emit(state.copyWith(isLoading: true));
    _billSub = _repository
        .watchRichBillDetail(groupId: groupId, billId: billId)
        .listen(
      (detail) {
        emit(
          SettlementViewState(
            detail: detail,
            pendingPayments: state.pendingPayments,
            isLoading: false,
          ),
        );
      },
      onError: (Object e) {
        emit(
          state.copyWith(
            isLoading: false,
            actionMessage: AppAuthException.friendlyMessage(
              e,
              fallback: 'Gagal memuat rincian tagihan. Coba lagi sebentar ya.',
            ),
            isError: true,
          ),
        );
      },
    );

    _pendingSub =
        _debtLedgerRepository.watchGroupPendingPayments(groupId).listen(
      (payments) {
        emit(state.copyWith(pendingPayments: payments));
      },
      onError: (_) {},
    );
  }

  /// Pembuat tagihan memverifikasi (lunas) atau menolak klaim pembayaran langsung
  Future<void> verifyOrReject({
    required String groupId,
    required String billId,
    required String requesterUid,
    required String debtorUid,
    required bool isApproved,
  }) async {
    try {
      await _repository.verifyOrRejectClaim(
        groupId: groupId,
        billId: billId,
        requesterUid: requesterUid,
        debtorUid: debtorUid,
        isApproved: isApproved,
      );
      emit(
        state.copyWith(
          actionMessage: isApproved
              ? 'Sip, pembayaran sudah ditandai lunas!'
              : 'Pembayaran ditolak. Temanmu sudah diberi tahu lewat notifikasi.',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          actionMessage: AppAuthException.friendlyMessage(
            e,
            fallback: 'Gagal memproses status pembayaran. Coba lagi ya.',
          ),
          isError: true,
        ),
      );
    }
  }

  /// Yang Bayar Dulu menerima atau menolak pembayaran Utang Bareng yang masuk
  Future<void> resolveDebtPayment({
    required String groupId,
    required String paymentId,
    required String requesterUid,
    required bool approve,
  }) async {
    try {
      await _debtLedgerRepository.resolvePayment(
        groupId: groupId,
        paymentId: paymentId,
        requesterUid: requesterUid,
        approve: approve,
      );
      emit(
        state.copyWith(
          actionMessage: approve
              ? 'Pembayaran diterima dan otomatis dialokasikan!'
              : 'Pembayaran ditolak. Temanmu sudah diberi tahu.',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          actionMessage: AppAuthException.friendlyMessage(
            e,
            fallback: 'Gagal memproses pembayaran. Coba lagi sebentar ya.',
          ),
          isError: true,
        ),
      );
    }
  }

  /// Pembuat tagihan mengirim pengingat pembayaran ke peserta
  Future<void> sendReminderNudge({
    required String groupId,
    required String billId,
    required String requesterUid,
    required String targetDebtorUid,
  }) async {
    try {
      await _repository.sendPaymentReminderNudge(
        groupId: groupId,
        billId: billId,
        requesterUid: requesterUid,
        targetDebtorUid: targetDebtorUid,
      );
      emit(
        state.copyWith(
          actionMessage: 'Pengingat ramah sudah dikirim ke temanmu!',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          actionMessage: AppAuthException.friendlyMessage(
            e,
            fallback: 'Gagal mengirim pengingat. Coba lagi sebentar ya.',
          ),
          isError: true,
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _billSub?.cancel();
    _pendingSub?.cancel();
    return super.close();
  }
}
