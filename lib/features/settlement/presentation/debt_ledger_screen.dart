import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/exceptions/auth_exception.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/debt_ledger_repository.dart';
import '../../../repositories/group_repository.dart';
import '../../auth/cubit/auth_cubit.dart';

// ============================================================================
// LAYAR UTANG & PIUTANG (Andika Fauzan Sunarko, D121241091)
// - Tab "Utangku": total utang ke tiap penalang, rincian tagihan, bayar lunas
//   atau sebagian, riwayat pembayaran.
// - Tab "Piutangku": total piutang dari tiap anggota, konfirmasi / tolak
//   pembayaran masuk, kirim pengingat.
// ============================================================================

const List<String> _paymentMethods = [
  'Transfer Bank',
  'QRIS',
  'GoPay / OVO / DANA',
  'Tunai',
];

class _TabCountBadge extends StatelessWidget {
  final int count;
  final Color backgroundColor;
  final Color foregroundColor;

  const _TabCountBadge({
    required this.count,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: foregroundColor,
        ),
      ),
    );
  }
}

class DebtLedgerScreen extends StatefulWidget {
  final String groupId;

  const DebtLedgerScreen({super.key, required this.groupId});

  @override
  State<DebtLedgerScreen> createState() => _DebtLedgerScreenState();
}

class _DebtLedgerScreenState extends State<DebtLedgerScreen> {
  String? _boundUid;
  String? _boundGroupId;
  Stream<GroupDebtLedger>? _ledgerStream;
  Stream<GroupModel?>? _groupStream;
  final Set<String> _busyPaymentIds = {};
  final Set<String> _busyReminderUids = {};

  void _ensureStreams(String uid) {
    if (_boundUid != uid ||
        _boundGroupId != widget.groupId ||
        _ledgerStream == null ||
        _groupStream == null) {
      _boundUid = uid;
      _boundGroupId = widget.groupId;
      _ledgerStream = context
          .read<DebtLedgerRepository>()
          .watchGroupLedger(groupId: widget.groupId, userUid: uid);
      _groupStream = context.read<GroupRepository>().watchGroup(widget.groupId);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    AppFeedback.showSnackBar(context, message, isError: isError);
  }

  String _errorText(Object e) => AppAuthException.friendlyMessage(
        e,
        fallback: 'Gagal memproses pembayaran. Coba lagi sebentar ya.',
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final uid = context.watch<AuthCubit>().currentUser?.uid;
    if (uid == null) {
      return Scaffold(
        backgroundColor: c.canvas,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    _ensureStreams(uid);

    final isDesktop = ResponsiveLayout.isDesktop(context);
    final hPad = ResponsiveLayout.horizontalPadding(context);

    return StreamBuilder<GroupDebtLedger>(
      stream: _ledgerStream,
      builder: (context, snap) {
        final ledger = snap.data;
        final int iOweCount = ledger?.iOwe.length ?? 0;
        final int owedToMeCount = ledger?.owedToMe.length ?? 0;
        final int pendingConfirm = ledger?.pendingConfirmationCount ?? 0;

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(
              backgroundColor: isDesktop ? c.surface : c.canvas,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.go('/groups/${widget.groupId}'),
              ),
              title: StreamBuilder<GroupModel?>(
                stream: _groupStream,
                builder: (context, groupSnap) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Utang Bareng',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                    if (groupSnap.data != null)
                      Text(
                        groupSnap.data!.groupName,
                        style: TextStyle(
                          fontSize: 12,
                          color: c.mutedInk,
                        ),
                      ),
                  ],
                ),
              ),
              bottom: isDesktop
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: Divider(height: 1, color: c.border),
                    )
                  : TabBar(
                      tabs: [
                        Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Harus Dibayar'),
                              if (iOweCount > 0) ...[
                                const SizedBox(width: 6),
                                _TabCountBadge(
                                  count: iOweCount,
                                  backgroundColor: c.apricotWash,
                                  foregroundColor: c.terracotta,
                                ),
                              ],
                            ],
                          ),
                        ),
                        Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Harus Diterima'),
                              if (pendingConfirm > 0) ...[
                                const SizedBox(width: 6),
                                _TabCountBadge(
                                  count: pendingConfirm,
                                  backgroundColor: c.butterWash,
                                  foregroundColor: c.honeyAmber,
                                ),
                              ] else if (owedToMeCount > 0) ...[
                                const SizedBox(width: 6),
                                _TabCountBadge(
                                  count: owedToMeCount,
                                  backgroundColor: c.sageWash,
                                  foregroundColor: c.statusPaid,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            body: Builder(
              builder: (context) {
                if (snap.hasError) {
                  return const Center(
                    child: EmptyStateView(
                      icon: Icons.cloud_off_outlined,
                      title: 'Gagal memuat data utang',
                      subtitle:
                          'Periksa koneksi internetmu lalu coba lagi sebentar ya.',
                    ),
                  );
                }
                if (ledger == null) {
                  return const Padding(
                    padding: EdgeInsets.all(18),
                    child: SkeletonCardList(count: 3, cardHeight: 110),
                  );
                }

                if (isDesktop) {
                  return Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 18, hPad, 0),
                    child: Column(
                      children: [
                        _SummaryHeader(ledger: ledger),
                        const SizedBox(height: 14),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SectionHeader(
                                      title:
                                          'Harus Dibayar (${ledger.iOwe.length})',
                                    ),
                                    const SizedBox(height: 8),
                                    Expanded(child: _buildIOweTab(ledger)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SectionHeader(
                                      title:
                                          'Harus Diterima (${ledger.owedToMe.length})',
                                    ),
                                    const SizedBox(height: 8),
                                    Expanded(
                                      child: _buildOwedToMeTab(ledger, uid),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Column(
                  children: [
                    _SummaryHeader(ledger: ledger),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildIOweTab(ledger),
                          _buildOwedToMeTab(ledger, uid),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // TAB UTANGKU
  // ---------------------------------------------------------------------------
  Widget _buildIOweTab(GroupDebtLedger ledger) {
    if (ledger.iOwe.isEmpty) {
      return const _CenteredMessage(
        icon: Icons.celebration_rounded,
        text: 'Kamu tidak punya utang di grup ini.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: ledger.iOwe.map(_buildDebtCard).toList(),
    );
  }

  Widget _buildDebtCard(DebtPair pair) {
    final c = context.colors;
    final creditor = pair.creditor;
    return _PairCard(
      title: 'Ke ${creditor.fullName}',
      outstandingIdr: pair.outstandingIdr,
      outstandingColor: c.terracotta,
      subtitle:
          'Total tagihan ${pair.totalBilledIdr.toRupiah()} · Sudah dibayar ${pair.paidIdr.toRupiah()}',
      children: [
        if (pair.pendingIdr > 0)
          _InfoStrip(
            color: c.butterWash,
            icon: Icons.schedule_rounded,
            iconColor: c.honeyAmber,
            text:
                '${pair.pendingIdr.toRupiah()} menunggu dicek ${creditor.fullName}.',
          ),
        if (creditor.paymentInfo.trim().isNotEmpty && !pair.isSettled)
          _TransferInfo(
            ownerName: creditor.fullName,
            info: creditor.paymentInfo,
            onCopy: () {
              AppHaptics.selection();
              Clipboard.setData(ClipboardData(text: creditor.paymentInfo));
              _showSnack('Info rekening/e-wallet disalin.');
            },
          ),
        _BillLinesExpansion(groupId: widget.groupId, lines: pair.lines),
        if (pair.payments.isNotEmpty)
          _PaymentHistoryExpansion(payments: pair.payments),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: pair.payableNowIdr > 0.5
                ? () => _showPaySheet(pair)
                : null,
            icon: const Icon(Icons.payments_outlined, size: 18),
            label: Text(
              pair.isSettled
                  ? 'Sudah Lunas'
                  : pair.payableNowIdr > 0.5
                      ? 'Bayar (Lunas / Sebagian)'
                      : 'Menunggu Dicek',
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showPaySheet(DebtPair pair) async {
    final repo = context.read<DebtLedgerRepository>();
    final payerUid = context.read<AuthCubit>().currentUser?.uid;
    if (payerUid == null) return;

    final maxAmount = pair.payableNowIdr.roundToDouble();
    final amountCtrl =
        TextEditingController(text: maxAmount.toStringAsFixed(0));
    final noteCtrl = TextEditingController();
    String method = _paymentMethods.first;
    String? errorText;
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final parsed =
              double.tryParse(amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ??
                  0;
          final remainingAfter =
              (pair.outstandingIdr - pair.pendingIdr - parsed)
                  .clamp(0, double.infinity)
                  .toDouble();

          Future<void> submit() async {
            if (parsed <= 0) {
              setSheet(() => errorText = 'Masukkan nominal lebih dari Rp 0.');
              return;
            }
            if (parsed > maxAmount + 0.5) {
              setSheet(
                () => errorText =
                    'Maksimal ${maxAmount.toRupiah()} (sisa utang yang bisa dibayar).',
              );
              return;
            }
            setSheet(() {
              submitting = true;
              errorText = null;
            });
            try {
              await repo.submitPayment(
                groupId: widget.groupId,
                payerUid: payerUid,
                payeeUid: pair.creditorUid,
                amountIdr: parsed,
                method: method,
                note: noteCtrl.text,
              );
              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
              _showSnack(
                'Pembayaran ${parsed.toRupiah()} terkirim. Menunggu konfirmasi ${pair.creditor.fullName}.',
              );
            } catch (e) {
              setSheet(() {
                submitting = false;
                errorText = _errorText(e);
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              18,
              22,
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
                        color: sheetCtx.colors.border,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Bayar ke ${pair.creditor.fullName}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Total utangmu ${pair.outstandingIdr.toRupiah()}. '
                    'Boleh dibayar lunas atau sebagian dulu.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: sheetCtx.colors.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Nominal dibayar (Rp)',
                      prefixText: 'Rp ',
                      errorText: errorText,
                      helperText: 'Sisa setelah dikonfirmasi: '
                          '${remainingAfter.toRupiah()}',
                    ),
                    onChanged: (_) => setSheet(() => errorText = null),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: Text('Lunasi semua (${maxAmount.toRupiah()})'),
                        onPressed: () => setSheet(() {
                          amountCtrl.text = maxAmount.toStringAsFixed(0);
                          errorText = null;
                        }),
                      ),
                      if (maxAmount >= 2000)
                        ActionChip(
                          label: const Text('50%'),
                          onPressed: () => setSheet(() {
                            amountCtrl.text =
                                (maxAmount / 2).roundToDouble().toStringAsFixed(0);
                            errorText = null;
                          }),
                        ),
                      if (maxAmount >= 20000)
                        ActionChip(
                          label: const Text('25%'),
                          onPressed: () => setSheet(() {
                            amountCtrl.text =
                                (maxAmount * 0.25).roundToDouble().toStringAsFixed(0);
                            errorText = null;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Metode Pembayaran',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _paymentMethods
                        .map(
                          (m) => ChoiceChip(
                            label: Text(m, style: const TextStyle(fontSize: 12)),
                            selected: method == m,
                            selectedColor: sheetCtx.colors.sageWash,
                            onSelected: (_) => setSheet(() => method = m),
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
                      hintText: 'mis. transfer BCA a.n. Andika',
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
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text('Kirim Pembayaran ${parsed.toRupiah()}'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    // Controller tidak di-dispose langsung: animasi penutupan bottom sheet
    // masih memakainya beberapa ratus milidetik setelah Future selesai.
  }

  // ---------------------------------------------------------------------------
  // TAB PIUTANGKU
  // ---------------------------------------------------------------------------
  Widget _buildOwedToMeTab(GroupDebtLedger ledger, String myUid) {
    if (ledger.owedToMe.isEmpty) {
      return const _CenteredMessage(
        icon: Icons.handshake_rounded,
        text: 'Belum ada anggota yang berutang kepadamu di grup ini.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children:
          ledger.owedToMe.map((pair) => _buildReceivableCard(pair, myUid)).toList(),
    );
  }

  Widget _buildReceivableCard(DebtPair pair, String myUid) {
    final c = context.colors;
    final debtor = pair.debtor;
    return _PairCard(
      title: 'Dari ${debtor.fullName}',
      outstandingIdr: pair.outstandingIdr,
      outstandingColor: c.statusPaid,
      subtitle:
          'Total tagihan ${pair.totalBilledIdr.toRupiah()} · Sudah diterima ${pair.paidIdr.toRupiah()}',
      children: [
        ...pair.pendingPayments.map((p) => _buildPendingPaymentTile(p, myUid)),
        _BillLinesExpansion(groupId: widget.groupId, lines: pair.lines),
        if (pair.payments.isNotEmpty)
          _PaymentHistoryExpansion(payments: pair.payments),
        if (!pair.isSettled) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: _busyReminderUids.contains(pair.debtorUid)
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.notifications_active_rounded),
              label: Text(
                _busyReminderUids.contains(pair.debtorUid)
                    ? 'Mengirim Pengingat...'
                    : 'Ingatkan Total Utang',
              ),
              onPressed: _busyReminderUids.contains(pair.debtorUid)
                  ? null
                  : () async {
                      setState(() => _busyReminderUids.add(pair.debtorUid));
                      try {
                        await context
                            .read<DebtLedgerRepository>()
                            .sendDebtReminder(
                              groupId: widget.groupId,
                              creditorUid: myUid,
                              debtorUid: pair.debtorUid,
                              outstandingIdr: pair.outstandingIdr,
                            );
                        _showSnack(
                          'Pengingat ramah terkirim ke ${debtor.fullName}.',
                        );
                      } catch (e) {
                        _showSnack(_errorText(e), isError: true);
                      } finally {
                        if (mounted) {
                          setState(
                            () => _busyReminderUids.remove(pair.debtorUid),
                          );
                        }
                      }
                    },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPendingPaymentTile(DebtPaymentModel payment, String myUid) {
    final busy = _busyPaymentIds.contains(payment.paymentId);

    Future<void> resolve(bool approve) async {
      setState(() => _busyPaymentIds.add(payment.paymentId));
      try {
        await context.read<DebtLedgerRepository>().resolvePayment(
              groupId: widget.groupId,
              paymentId: payment.paymentId,
              requesterUid: myUid,
              approve: approve,
            );
        _showSnack(
          approve
              ? 'Pembayaran ${payment.amountIdr.toRupiah()} diterima.'
              : 'Pembayaran ditolak.',
        );
      } catch (e) {
        _showSnack(_errorText(e), isError: true);
      } finally {
        if (mounted) {
          setState(() => _busyPaymentIds.remove(payment.paymentId));
        }
      }
    }

    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.butterWash,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pembayaran masuk ${payment.amountIdr.toRupiah()}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            [
              if (payment.method.isNotEmpty) payment.method,
              payment.createdAt.toIndoDateTime(),
              if (payment.note.isNotEmpty) '"${payment.note}"',
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: c.mutedInk),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => resolve(false),
                  child: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: busy ? null : () => resolve(true),
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Terima'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// WIDGET PENDUKUNG
// =============================================================================

class _SummaryHeader extends StatelessWidget {
  final GroupDebtLedger ledger;
  const _SummaryHeader({required this.ledger});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget stat(String label, double value, Color color) => Expanded(
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: c.mutedInk,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value.toRupiah(),
                style: AppTypography.money(
                  fontSize: 18,
                  color: value > 0 ? color : c.ink,
                ),
              ),
            ],
          ),
        );

    return Padding(
      padding: ResponsiveLayout.isDesktop(context)
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: AppSurfaceCard(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Row(
              children: [
                stat('Harus Dibayar', ledger.totalIOweIdr, c.terracotta),
                Container(width: 1, height: 34, color: c.border),
                stat(
                  'Harus Diterima',
                  ledger.totalOwedToMeIdr,
                  c.statusPaid,
                ),
              ],
            ),
            if (ledger.pendingConfirmationCount > 0) ...[
              const SizedBox(height: 10),
              StatusTag(
                label:
                    '${ledger.pendingConfirmationCount} pembayaran menunggu dicek',
                backgroundColor: c.butterWash,
                foregroundColor: c.honeyAmber,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PairCard extends StatelessWidget {
  final String title;
  final double outstandingIdr;
  final Color outstandingColor;
  final String subtitle;
  final List<Widget> children;

  const _PairCard({
    required this.title,
    required this.outstandingIdr,
    required this.outstandingColor,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final settled = outstandingIdr <= 0.5;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppSurfaceCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: c.ink,
                    ),
                  ),
                ),
                if (settled)
                  StatusTag(
                    label: 'Lunas',
                    backgroundColor: c.sageWash,
                    foregroundColor: c.statusPaid,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              settled ? 'Rp 0' : outstandingIdr.toRupiah(),
              style: AppTypography.money(
                fontSize: 25,
                letterSpacing: -0.6,
                color: settled ? c.statusPaid : outstandingColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: c.mutedInk),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _InfoStrip extends StatelessWidget {
  final Color color;
  final IconData icon;
  final Color iconColor;
  final String text;

  const _InfoStrip({
    required this.color,
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.colors.ink,
                ),
              ),
            ),
          ],
        ),
      );
}

class _TransferInfo extends StatelessWidget {
  final String ownerName;
  final String info;
  final VoidCallback onCopy;

  const _TransferInfo({
    required this.ownerName,
    required this.info,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                  'Tujuan Transfer ($ownerName)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.mutedInk,
                  ),
                ),
                Text(
                  info,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onCopy, child: const Text('Salin')),
        ],
      ),
    );
  }
}

class _BillLinesExpansion extends StatelessWidget {
  final String groupId;
  final List<DebtBillLine> lines;

  const _BillLinesExpansion({required this.groupId, required this.lines});

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(
        'Rincian tagihan (${lines.length})',
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: c.ink,
        ),
      ),
      children: lines.reversed.map((line) {
        final String statusText;
        final Color statusColor;
        if (line.outstandingIdr <= 0.5) {
          statusText = 'Lunas';
          statusColor = c.statusPaid;
        } else if (line.isPartiallyPaid) {
          statusText = 'Sisa ${line.outstandingIdr.toRupiah()}';
          statusColor = c.honeyAmber;
        } else {
          statusText = 'Belum dibayar';
          statusColor = c.statusUnpaid;
        }
        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            line.bill.title,
            style: TextStyle(fontWeight: FontWeight.w600, color: c.ink),
          ),
          subtitle: Text(
            '${line.bill.createdAt.toIndoDate()} · Bagian ${line.totalDueIdr.toRupiah()}',
            style: TextStyle(color: c.mutedInk),
          ),
          trailing: Text(
            statusText,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
          onTap: () =>
              context.push('/groups/$groupId/bills/${line.bill.billId}'),
        );
      }).toList(),
    );
  }
}

class _PaymentHistoryExpansion extends StatelessWidget {
  final List<DebtPaymentModel> payments;

  const _PaymentHistoryExpansion({required this.payments});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(
        'Riwayat pembayaran (${payments.length})',
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: c.ink,
        ),
      ),
      children: payments.map((p) {
        final Color color = switch (p.status) {
          DebtPaymentStatus.pending => c.honeyAmber,
          DebtPaymentStatus.confirmed => c.statusPaid,
          DebtPaymentStatus.rejected => c.statusRejected,
        };
        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            p.amountIdr.toRupiah(),
            style: AppTypography.money(fontSize: 13.5, color: c.ink),
          ),
          subtitle: Text(
            [
              p.createdAt.toIndoDateTime(),
              if (p.method.isNotEmpty) p.method,
            ].join(' · '),
            style: TextStyle(color: c.mutedInk),
          ),
          trailing: Text(
            p.status.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  final IconData icon;
  final String text;

  const _CenteredMessage({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: c.mutedInk),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.mutedInk),
            ),
          ],
        ),
      ),
    );
  }
}
