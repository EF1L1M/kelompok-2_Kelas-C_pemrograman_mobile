import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/exceptions/auth_exception.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../../repositories/debt_ledger_repository.dart';
import '../../../repositories/group_repository.dart';
import '../../auth/cubit/auth_cubit.dart';
import '../cubit/settlement_cubit.dart';

class BillDetailScreen extends StatefulWidget {
  final String groupId;
  final String billId;

  const BillDetailScreen({
    super.key,
    required this.groupId,
    required this.billId,
  });

  @override
  State<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends State<BillDetailScreen> {
  late final SettlementCubit _settlementCubit;
  bool _isGroupAdmin = false;

  @override
  void initState() {
    super.initState();
    _settlementCubit = SettlementCubit(
      context.read<BillSettlementRepository>(),
      debtLedgerRepository: context.read<DebtLedgerRepository>(),
    )..watchBill(
        groupId: widget.groupId,
        billId: widget.billId,
      );
    _loadGroupRole();
  }

  Future<void> _loadGroupRole() async {
    final uid = context.read<AuthCubit>().currentUser?.uid;
    if (uid == null) return;
    final role = await context
        .read<GroupRepository>()
        .getUserRoleInGroup(widget.groupId, uid);
    if (mounted) {
      setState(() => _isGroupAdmin = role == GroupRole.admin);
    }
  }

  @override
  void dispose() {
    _settlementCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final currentUser = context.watch<AuthCubit>().currentUser;
    if (currentUser == null) {
      return Scaffold(
        backgroundColor: c.canvas,
        body: const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: SkeletonCardList(count: 3, cardHeight: 110),
          ),
        ),
      );
    }

    return BlocProvider.value(
      value: _settlementCubit,
      child: BlocConsumer<SettlementCubit, SettlementViewState>(
        listener: (context, state) {
          if (state.actionMessage != null) {
            AppFeedback.showSnackBar(
              context,
              state.actionMessage!,
              isError: state.isError,
            );
          }
        },
        builder: (context, state) {
          final detail = state.detail;
          if (state.isLoading) {
            return Scaffold(
              backgroundColor: c.canvas,
              appBar: AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go('/groups/${widget.groupId}'),
                ),
                title: const Text('Rincian Tagihan'),
              ),
              body: const Padding(
                padding: EdgeInsets.all(18),
                child: SkeletonCardList(count: 3, cardHeight: 120),
              ),
            );
          }

          if (detail == null) {
            return Scaffold(
              backgroundColor: c.canvas,
              appBar: AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go('/groups/${widget.groupId}'),
                ),
                title: const Text('Rincian Tagihan'),
              ),
              body: Center(
                child: EmptyStateView(
                  icon: Icons.receipt_long_outlined,
                  title: 'Tagihan tidak ditemukan',
                  subtitle:
                      'Tagihan ini mungkin sudah dihapus atau kamu tidak lagi punya akses.',
                  action: ElevatedButton(
                    onPressed: () => context.go('/groups/${widget.groupId}'),
                    child: const Text('Kembali ke Grup'),
                  ),
                ),
              ),
            );
          }

          final bill = detail.bill;
          final bool isBillCreator = bill.creatorUid == currentUser.uid;
          final bool isGroupAdmin = _isGroupAdmin;

          final ParticipantWithProfile? myParticipant = detail.participants
              .where((p) => p.user.uid == currentUser.uid)
              .firstOrNull;

          final isDesktop = ResponsiveLayout.isDesktop(context);
          final hPad = ResponsiveLayout.horizontalPadding(context);

          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(
              backgroundColor: isDesktop ? c.surface : c.canvas,
              bottom: isDesktop
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: Divider(height: 1, color: c.border),
                    )
                  : null,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.go('/groups/${widget.groupId}'),
              ),
              title: const Text('Rincian Tagihan'),
              actions: [
                IconButton(
                  tooltip: 'Salin Ringkasan Tagihan',
                  icon: const Icon(Icons.ios_share_rounded, size: 21),
                  onPressed: () {
                    AppHaptics.selection();
                    final summary = context
                        .read<BillSettlementRepository>()
                        .buildShareableBillSummary(detail);
                    Clipboard.setData(ClipboardData(text: summary));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text(
                          'Ringkasan tagihan disalin — siap ditempel ke WhatsApp/chat.',
                        ),
                        backgroundColor: c.primaryButton,
                      ),
                    );
                  },
                ),
                if (isBillCreator)
                  IconButton(
                    tooltip: 'Edit Tagihan',
                    icon: const Icon(Icons.edit_outlined, size: 21),
                    onPressed: () => context.push(
                      '/groups/${widget.groupId}/create-bill?editBillId=${bill.billId}',
                    ),
                  ),
                if (isBillCreator || isGroupAdmin)
                  IconButton(
                    tooltip: 'Hapus Tagihan',
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 21,
                      color: c.statusRejected,
                    ),
                    onPressed: () => _confirmDeleteBill(
                      context,
                      bill: bill,
                      requesterUid: currentUser.uid,
                    ),
                  ),
              ],
            ),
            body: isDesktop
                ? Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 22, hPad, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Kolom Kiri: Ringkasan Tagihan + Panel Aksi
                        SizedBox(
                          width: 396,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.only(bottom: 40),
                            child: Column(
                              children: [
                                _buildReceiptSummaryCard(detail),
                                const SizedBox(height: 16),
                                if (isBillCreator)
                                  _buildCreatorVerificationPanel(
                                    context,
                                    detail: detail,
                                    creatorUid: currentUser.uid,
                                    pendingPayments: state.pendingPayments,
                                  )
                                else if (myParticipant != null)
                                  _buildDebtorActionPanel(
                                    context,
                                    detail: detail,
                                    myParticipant: myParticipant,
                                    pendingPayments: state.pendingPayments,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 28),
                        // Kolom Kanan: Daftar Patungan & Daftar Item
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.only(bottom: 44),
                            children: [
                              _buildParticipantsLedger(
                                context,
                                detail: detail,
                                isBillCreator: isBillCreator,
                                currentUid: currentUser.uid,
                                pendingPayments: state.pendingPayments,
                              ),
                              const SizedBox(height: 22),
                              _buildItemsCard(detail),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 44),
                    children: [
                      _buildReceiptSummaryCard(detail),
                      const SizedBox(height: 16),
                      if (isBillCreator)
                        _buildCreatorVerificationPanel(
                          context,
                          detail: detail,
                          creatorUid: currentUser.uid,
                          pendingPayments: state.pendingPayments,
                        )
                      else if (myParticipant != null)
                        _buildDebtorActionPanel(
                          context,
                          detail: detail,
                          myParticipant: myParticipant,
                          pendingPayments: state.pendingPayments,
                        ),
                      const SizedBox(height: 22),
                      _buildParticipantsLedger(
                        context,
                        detail: detail,
                        isBillCreator: isBillCreator,
                        currentUid: currentUser.uid,
                        pendingPayments: state.pendingPayments,
                      ),
                      const SizedBox(height: 22),
                      _buildItemsCard(detail),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _buildReceiptSummaryCard(RichBillDetail detail) {
    final c = context.colors;
    final bill = detail.bill;
    final isSettled = bill.status == BillStatus.settled;
    final totalParticipants = detail.participants.length;
    final paidParticipants = detail.paidCount;
    final progress =
        totalParticipants > 0 ? paidParticipants / totalParticipants : 1.0;

    return AppSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusTag(
                      label: isSettled ? 'Semua Lunas' : 'Belum Lunas',
                      backgroundColor: isSettled ? c.sageWash : c.butterWash,
                      foregroundColor: isSettled ? c.statusPaid : c.honeyAmber,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      bill.title,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.45,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Yang Bayar Dulu: ${detail.creator.fullName} · ${bill.createdAt.toIndoDate()}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  CircularProgressRing(
                    progress: progress,
                    size: 54,
                    color: isSettled ? c.statusPaid : c.primary,
                    centerText: '$paidParticipants/$totalParticipants',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Lunas',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: c.mutedInk,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (bill.currencyCode != 'IDR') ...[
            const SizedBox(height: 12),
            StatusTag(
              icon: Icons.currency_exchange_rounded,
              label:
                  '1 ${bill.currencyCode} = ${bill.exchangeRate.toRupiah()} (${bill.rateDate.toIndoDate()})',
              backgroundColor: c.surfaceSubtle,
              foregroundColor: c.ink,
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: DashedDivider(),
          ),
          _SummaryRow(
            label: 'Subtotal Item',
            value: bill.subtotalIdr.toRupiah(),
          ),
          if (bill.taxAmountIdr > 0)
            _SummaryRow(
              label: 'Pajak (PB1 / PPN)',
              value: '+ ${bill.taxAmountIdr.toRupiah()}',
            ),
          if (bill.serviceAmountIdr > 0)
            _SummaryRow(
              label: 'Biaya Layanan',
              value: '+ ${bill.serviceAmountIdr.toRupiah()}',
            ),
          if (bill.discountAmountIdr > 0)
            _SummaryRow(
              label: 'Diskon / Promo',
              value: '- ${bill.discountAmountIdr.toRupiah()}',
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: DashedDivider(),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Tagihan',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: c.ink,
                ),
              ),
              Text(
                bill.grandTotalIdr.toRupiah(),
                style: AppTypography.money(
                  fontSize: 20,
                  color: c.ink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDebtorActionPanel(
    BuildContext context, {
    required RichBillDetail detail,
    required ParticipantWithProfile myParticipant,
    required List<DebtPaymentModel> pendingPayments,
  }) {
    final c = context.colors;
    final part = myParticipant.participant;
    final double pendingToCreator = pendingPayments
        .where(
          (p) =>
              p.payerUid == myParticipant.user.uid &&
              p.payeeUid == detail.bill.creatorUid &&
              p.status == DebtPaymentStatus.pending,
        )
        .fold<double>(0.0, (acc, p) => acc + p.amountIdr);
    final bool hasPendingLedgerPayment =
        part.paymentStatus != PaymentStatus.paid && pendingToCreator > 0.5;
    final bool pendingCoversBill =
        hasPendingLedgerPayment && pendingToCreator >= part.outstandingIdr - 0.5;
    final PaymentStatus status =
        hasPendingLedgerPayment ? PaymentStatus.pending : part.paymentStatus;

    return AppSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Bagian Kamu',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  color: c.mutedInk,
                ),
              ),
              _StatusTagForPayment(status: status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            part.totalDueIdr.toRupiah(),
            style: AppTypography.money(
              fontSize: 26,
              color: status == PaymentStatus.paid ? c.statusPaid : c.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatParticipantBreakdown(part),
            style: TextStyle(fontSize: 12, color: c.mutedInk),
          ),
          if (detail.creator.paymentInfo.trim().isNotEmpty &&
              status != PaymentStatus.paid) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.canvas,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tujuan Transfer (${detail.creator.fullName})',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.mutedInk,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          detail.creator.paymentInfo,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Salin rekening',
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: c.primary,
                    ),
                    onPressed: () {
                      AppHaptics.selection();
                      Clipboard.setData(
                        ClipboardData(text: detail.creator.paymentInfo),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Info rekening/e-wallet disalin.'),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
          if (part.paidAmountIdr > 0 && status != PaymentStatus.paid) ...[
            const SizedBox(height: 12),
            Text(
              'Sudah dibayar ${part.paidAmountIdr.toRupiah()} · Sisa ${part.outstandingIdr.toRupiah()}',
              style: AppTypography.money(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: c.honeyAmber,
              ),
            ),
          ],
          const SizedBox(height: 16),
          switch (status) {
            PaymentStatus.unpaid || PaymentStatus.rejected => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (status == PaymentStatus.rejected) ...[
                    Text(
                      'Konfirmasi sebelumnya ditolak ${detail.creator.fullName}. Silakan kirim ulang lewat Utang Bareng.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: c.statusRejected,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  ElevatedButton.icon(
                    onPressed: () => _showQuickPaySheet(
                      context,
                      detail: detail,
                      myParticipant: myParticipant,
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: Text(
                      'Bayar Tagihan Ini (${part.outstandingIdr.toRupiah()})',
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () =>
                        context.push('/groups/${widget.groupId}/debts'),
                    child: const Text(
                      'Bayar gabungan / lihat riwayat di Utang Bareng',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            PaymentStatus.pending => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.butterWash,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          color: c.honeyAmber,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            hasPendingLedgerPayment
                                ? 'Pembayaran ${pendingToCreator.toRupiah()} menunggu dicek ${detail.creator.fullName}.'
                                : 'Menunggu ${detail.creator.fullName} mengecek transfermu.',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasPendingLedgerPayment) ...[
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () =>
                          context.push('/groups/${widget.groupId}/debts'),
                      child: Text(
                        pendingCoversBill
                            ? 'Lihat Status di Utang Bareng'
                            : 'Bayar Sisa di Utang Bareng',
                      ),
                    ),
                  ],
                ],
              ),
            PaymentStatus.paid => Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.sageWash,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: c.statusPaid,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Lunas — dikonfirmasi oleh ${detail.creator.fullName}.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.statusPaid,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          },
        ],
      ),
    );
  }

  Widget _buildCreatorVerificationPanel(
    BuildContext context, {
    required RichBillDetail detail,
    required String creatorUid,
    required List<DebtPaymentModel> pendingPayments,
  }) {
    final c = context.colors;
    final pendingClaims = detail.participants
        .where((p) => p.participant.paymentStatus == PaymentStatus.pending)
        .toList();
    final Map<String, String> nameByUid = {
      for (final p in detail.participants) p.user.uid: p.user.fullName,
    };
    final pendingLedger = pendingPayments
        .where(
          (p) =>
              p.payeeUid == creatorUid &&
              p.status == DebtPaymentStatus.pending,
        )
        .toList();
    final int totalPending = pendingClaims.length + pendingLedger.length;

    return AppSurfaceCard(
      padding: const EdgeInsets.all(16),
      borderColor: totalPending > 0 ? c.honeyAmber : c.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: totalPending > 0 ? c.butterWash : c.sageWash,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  totalPending > 0
                      ? Icons.mark_chat_unread_outlined
                      : Icons.verified_user_outlined,
                  size: 18,
                  color: totalPending > 0 ? c.honeyAmber : c.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      totalPending == 0
                          ? 'Kamu Yang Bayar Dulu'
                          : '$totalPending Transfer Menunggu Dicek',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: c.ink,
                      ),
                    ),
                    Text(
                      totalPending == 0
                          ? 'Kirim pengingat atau tandai lunas langsung pada daftar peserta di bawah.'
                          : 'Periksa transfer masuk lalu terima atau tolak.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (pendingLedger.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...pendingLedger.map((payment) {
              final payerName = nameByUid[payment.payerUid] ?? 'Anggota';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            payerName,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: c.ink,
                            ),
                          ),
                          Text(
                            payment.amountIdr.toRupiah(),
                            style: AppTypography.money(
                              fontSize: 14,
                              color: c.primary,
                            ),
                          ),
                          if (payment.method.isNotEmpty ||
                              payment.note.isNotEmpty)
                            Text(
                              [
                                if (payment.method.isNotEmpty)
                                  'Via ${payment.method}',
                                if (payment.note.isNotEmpty) payment.note,
                              ].join(' · '),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.mutedInk,
                              ),
                            ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.statusRejected,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () {
                        AppHaptics.light();
                        _settlementCubit.resolveDebtPayment(
                          groupId: widget.groupId,
                          paymentId: payment.paymentId,
                          requesterUid: creatorUid,
                          approve: false,
                        );
                      },
                      child: const Text('Tolak'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: () {
                        AppHaptics.medium();
                        _settlementCubit.resolveDebtPayment(
                          groupId: widget.groupId,
                          paymentId: payment.paymentId,
                          requesterUid: creatorUid,
                          approve: true,
                        );
                      },
                      child: const Text('Terima'),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (pendingClaims.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...pendingClaims.map((claim) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            claim.user.fullName,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: c.ink,
                            ),
                          ),
                          Text(
                            claim.participant.totalDueIdr.toRupiah(),
                            style: AppTypography.money(
                              fontSize: 14,
                              color: c.primary,
                            ),
                          ),
                          if (claim.participant.paymentMethod.isNotEmpty)
                            Text(
                              'Via ${claim.participant.paymentMethod}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.mutedInk,
                              ),
                            ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.statusRejected,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () {
                        AppHaptics.light();
                        _settlementCubit.verifyOrReject(
                          groupId: widget.groupId,
                          billId: detail.bill.billId,
                          requesterUid: creatorUid,
                          debtorUid: claim.user.uid,
                          isApproved: false,
                        );
                      },
                      child: const Text('Tolak'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: () {
                        AppHaptics.medium();
                        _settlementCubit.verifyOrReject(
                          groupId: widget.groupId,
                          billId: detail.bill.billId,
                          requesterUid: creatorUid,
                          debtorUid: claim.user.uid,
                          isApproved: true,
                        );
                      },
                      child: const Text('Tandai Lunas'),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildParticipantsLedger(
    BuildContext context, {
    required RichBillDetail detail,
    required bool isBillCreator,
    required String currentUid,
    required List<DebtPaymentModel> pendingPayments,
  }) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Daftar Patungan',
          trailing: Text(
            '${detail.paidCount}/${detail.participants.length} lunas',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              color: c.primary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        AppSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: List.generate(detail.participants.length, (index) {
              final item = detail.participants[index];
              final part = item.participant;
              final double pendingLedgerAmt = pendingPayments
                  .where(
                    (p) =>
                        p.payerUid == item.user.uid &&
                        p.payeeUid == detail.bill.creatorUid &&
                        p.status == DebtPaymentStatus.pending,
                  )
                  .fold<double>(0.0, (acc, p) => acc + p.amountIdr);
              final bool hasPendingLedger =
                  part.paymentStatus != PaymentStatus.paid &&
                      pendingLedgerAmt > 0.5;
              final PaymentStatus status = hasPendingLedger
                  ? PaymentStatus.pending
                  : part.paymentStatus;
              final isCreatorRow = item.user.uid == detail.bill.creatorUid;
              final isLast = index == detail.participants.length - 1;

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            UserAvatar(
                              initials: item.user.initials,
                              photoUrl: item.user.photoUrl,
                              radius: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${item.user.fullName}${isCreatorRow ? " · Yang Bayar Dulu" : ""}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: c.ink,
                                    ),
                                  ),
                                  Text(
                                    part.totalDueIdr.toRupiah(),
                                    style: AppTypography.money(
                                      fontSize: 14,
                                      color: c.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _StatusTagForPayment(status: status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.only(left: 46),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (item.assignedItems.isNotEmpty)
                                Text(
                                  item.assignedItems
                                      .map((e) => e.item.itemName)
                                      .join(' · '),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: c.ink,
                                  ),
                                ),
                              const SizedBox(height: 2),
                              Text(
                                'Subtotal ${part.itemsSubtotalIdr.toRupiah()} · Pajak ${part.taxShareIdr.toRupiah()} · Layanan ${part.serviceShareIdr.toRupiah()} · Diskon ${part.discountShareIdr.toRupiah()}${part.paymentMethod.isNotEmpty ? " · ${part.paymentMethod}" : ""}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: c.mutedInk,
                                ),
                              ),
                              if (isBillCreator && !isCreatorRow) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if (status == PaymentStatus.unpaid ||
                                        status == PaymentStatus.rejected) ...[
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 36),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                        ),
                                        onPressed: () {
                                          AppHaptics.light();
                                          _settlementCubit.sendReminderNudge(
                                            groupId: widget.groupId,
                                            billId: detail.bill.billId,
                                            requesterUid: currentUid,
                                            targetDebtorUid: item.user.uid,
                                          );
                                        },
                                        child: const Text(
                                          'Ingatkan',
                                          style: TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          minimumSize: const Size(0, 36),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                        ),
                                        onPressed: () {
                                          AppHaptics.medium();
                                          _settlementCubit.verifyOrReject(
                                            groupId: widget.groupId,
                                            billId: detail.bill.billId,
                                            requesterUid: currentUid,
                                            debtorUid: item.user.uid,
                                            isApproved: true,
                                          );
                                        },
                                        child: const Text(
                                          'Tandai Lunas',
                                          style: TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                    ],
                                    if (part.paymentStatus ==
                                        PaymentStatus.pending) ...[
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: c.statusRejected,
                                          minimumSize: const Size(0, 36),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                        ),
                                        onPressed: () {
                                          AppHaptics.light();
                                          _settlementCubit.verifyOrReject(
                                            groupId: widget.groupId,
                                            billId: detail.bill.billId,
                                            requesterUid: currentUid,
                                            debtorUid: item.user.uid,
                                            isApproved: false,
                                          );
                                        },
                                        child: const Text('Tolak'),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          minimumSize: const Size(0, 36),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                        ),
                                        onPressed: () {
                                          AppHaptics.medium();
                                          _settlementCubit.verifyOrReject(
                                            groupId: widget.groupId,
                                            billId: detail.bill.billId,
                                            requesterUid: currentUid,
                                            debtorUid: item.user.uid,
                                            isApproved: true,
                                          );
                                        },
                                        child: const Text('Tandai Lunas'),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isLast) const Divider(),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildItemsCard(RichBillDetail detail) {
    final c = context.colors;
    final bill = detail.bill;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'Daftar Item (${detail.items.length})'),
        const SizedBox(height: 10),
        AppSurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: List.generate(detail.items.length, (i) {
              final item = detail.items[i];
              final assignees =
                  detail.assignmentsByItem[item.itemId] ?? const [];
              final isLast = i == detail.items.length - 1;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item.qty}× ${item.itemName}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: c.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Dibagi ${assignees.length} orang · @ ${item.unitPrice.toCurrency(bill.currencyCode)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          item.priceIdr.toRupiah(),
                          style: AppTypography.money(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isLast) const Divider(),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  String _formatParticipantBreakdown(BillParticipantModel part) {
    final parts = <String>['Item ${part.itemsSubtotalIdr.toRupiah()}'];
    if (part.taxShareIdr > 0) {
      parts.add('+Pajak ${part.taxShareIdr.toRupiah()}');
    }
    if (part.serviceShareIdr > 0) {
      parts.add('+Layanan ${part.serviceShareIdr.toRupiah()}');
    }
    if (part.discountShareIdr > 0) {
      parts.add('-Diskon ${part.discountShareIdr.toRupiah()}');
    }
    return parts.join(' · ');
  }

  Future<void> _showQuickPaySheet(
    BuildContext context, {
    required RichBillDetail detail,
    required ParticipantWithProfile myParticipant,
  }) async {
    const methods = [
      'Transfer Bank',
      'QRIS',
      'GoPay / OVO / DANA',
      'Tunai',
    ];
    final debtRepo = context.read<DebtLedgerRepository>();
    final part = myParticipant.participant;
    final defaultAmount = part.outstandingIdr.roundToDouble();
    final amountCtrl =
        TextEditingController(text: defaultAmount.toStringAsFixed(0));
    final noteCtrl = TextEditingController(text: detail.bill.title);
    String selectedMethod = methods.first;
    String? errorText;
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final sc = sheetCtx.colors;
          final parsed =
              double.tryParse(amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ??
                  0;

          Future<void> submit() async {
            if (parsed <= 0) {
              setSheet(() => errorText = 'Masukkan nominal lebih dari Rp 0.');
              return;
            }
            setSheet(() {
              submitting = true;
              errorText = null;
            });
            try {
              await debtRepo.submitPayment(
                groupId: widget.groupId,
                payerUid: myParticipant.user.uid,
                payeeUid: detail.bill.creatorUid,
                amountIdr: parsed,
                method: selectedMethod,
                note: noteCtrl.text.trim(),
              );
              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
              if (context.mounted) {
                AppHaptics.medium();
                AppFeedback.showSnackBar(
                  context,
                  'Pembayaran ${parsed.toRupiah()} terkirim. Menunggu dicek ${detail.creator.fullName}.',
                );
              }
            } catch (e) {
              setSheet(() {
                submitting = false;
                errorText = AppAuthException.friendlyMessage(
                  e,
                  fallback:
                      'Gagal mengirim konfirmasi pembayaran. Coba lagi sebentar ya.',
                );
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              22 + MediaQuery.of(sheetCtx).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sc.border,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Bayar ke ${detail.creator.fullName}',
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                      color: sc.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sisa bagianmu di "${detail.bill.title}" sebesar ${part.outstandingIdr.toRupiah()}.',
                    style: TextStyle(fontSize: 12.5, color: sc.mutedInk),
                  ),
                  if (detail.creator.paymentInfo.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: sc.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: sc.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Rekening / E-Wallet Tujuan',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: sc.mutedInk,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  detail.creator.paymentInfo,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: sc.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Salin rekening',
                            icon: Icon(
                              Icons.copy_rounded,
                              size: 18,
                              color: sc.primary,
                            ),
                            onPressed: () {
                              AppHaptics.selection();
                              Clipboard.setData(
                                ClipboardData(text: detail.creator.paymentInfo),
                              );
                              AppFeedback.showSnackBar(
                                context,
                                'Info rekening/e-wallet disalin.',
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Nominal dibayar (Rp)',
                      prefixText: 'Rp ',
                      errorText: errorText,
                    ),
                    onChanged: (_) => setSheet(() => errorText = null),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: Text('Lunas (${defaultAmount.toRupiah()})'),
                        onPressed: () => setSheet(() {
                          amountCtrl.text = defaultAmount.toStringAsFixed(0);
                          errorText = null;
                        }),
                      ),
                      if (defaultAmount >= 2000)
                        ActionChip(
                          label: const Text('50%'),
                          onPressed: () => setSheet(() {
                            amountCtrl.text = (defaultAmount / 2)
                                .roundToDouble()
                                .toStringAsFixed(0);
                            errorText = null;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Metode Pembayaran',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: sc.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: methods
                        .map(
                          (m) => ChoiceChip(
                            label: Text(m, style: const TextStyle(fontSize: 12)),
                            selected: selectedMethod == m,
                            selectedColor: sc.sageWash,
                            onSelected: (_) =>
                                setSheet(() => selectedMethod = m),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      hintText: 'mis. sudah transfer via QRIS',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: submitting ? null : submit,
                      child: submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text('Kirim Konfirmasi ${parsed.toRupiah()}'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _confirmDeleteBill(
    BuildContext context, {
    required BillModel bill,
    required String requesterUid,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Tagihan?'),
        content: Text(
          'Tagihan "${bill.title}" beserta seluruh rincian patungannya akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ctx.colors.statusRejected,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _handleDeleteBill(
                context,
                billId: bill.billId,
                requesterUid: requesterUid,
              );
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleDeleteBill(
    BuildContext context, {
    required String billId,
    required String requesterUid,
  }) async {
    try {
      await context.read<BillSettlementRepository>().deleteBill(
            groupId: widget.groupId,
            billId: billId,
            requesterUid: requesterUid,
          );
      if (context.mounted) {
        AppFeedback.showSnackBar(
          context,
          'Tagihan dihapus.',
          isNeutral: true,
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/groups/${widget.groupId}');
        }
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.showSnackBar(
          context,
          AppAuthException.friendlyMessage(
            e,
            fallback: 'Gagal menghapus tagihan. Coba lagi sebentar ya.',
          ),
          isError: true,
        );
      }
    }
  }
}

class _StatusTagForPayment extends StatelessWidget {
  final PaymentStatus status;
  const _StatusTagForPayment({required this.status});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color bg, Color fg) = switch (status) {
      PaymentStatus.unpaid => (c.apricotWash, c.statusUnpaid),
      PaymentStatus.pending => (c.butterWash, c.honeyAmber),
      PaymentStatus.paid => (c.sageWash, c.statusPaid),
      PaymentStatus.rejected => (c.apricotWash, c.statusRejected),
    };
    return StatusTag(
      label: status.shortLabel,
      backgroundColor: bg,
      foregroundColor: fg,
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 13.5, color: c.mutedInk),
          ),
          Text(
            value,
            style: AppTypography.money(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
        ],
      ),
    );
  }
}
