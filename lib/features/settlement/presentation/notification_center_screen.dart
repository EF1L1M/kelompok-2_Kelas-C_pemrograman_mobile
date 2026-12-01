import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/patungin_patterns.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../auth/cubit/auth_cubit.dart';

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  String? _boundUid;
  Stream<List<AppNotification>>? _notifStream;

  void _ensureStream(String uid) {
    if (_boundUid != uid || _notifStream == null) {
      _boundUid = uid;
      _notifStream = context
          .read<BillSettlementRepository>()
          .watchUserNotifications(uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthCubit>().currentUser;
    if (currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    _ensureStream(currentUser.uid);
    final repo = context.read<BillSettlementRepository>();

    return StreamBuilder<List<AppNotification>>(
      stream: _notifStream,
      builder: (context, snapshot) {
        final list = snapshot.data ?? const [];
        final hasUnread = list.any((n) => !n.isRead);

        return Scaffold(
          backgroundColor: AppTheme.warmCream,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/home'),
            ),
            title: const Text('Notifikasi'),
            actions: [
              if (hasUnread)
                TextButton.icon(
                  onPressed: () async {
                    await repo.markAllNotificationsAsRead(currentUser.uid);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Semua notifikasi ditandai sudah dibaca.'),
                          backgroundColor: AppTheme.primaryEmerald,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.done_all_rounded, size: 18),
                  label: const Text('Baca Semua'),
                ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: _buildBody(context, snapshot, list, repo),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncSnapshot<List<AppNotification>> snapshot,
    List<AppNotification> list,
    BillSettlementRepository repo,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.hasError) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OrganicPebbleBadge(
                size: 80,
                color: AppTheme.apricotWash,
                child: Icon(
                  Icons.cloud_off_rounded,
                  size: 36,
                  color: AppTheme.statusRejected,
                ),
              ),
              SizedBox(height: 14),
              Text(
                'Gagal memuat notifikasi',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: AppTheme.darkSlate,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Periksa koneksi internetmu lalu coba lagi sebentar ya.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: AppTheme.mutedInk),
              ),
            ],
          ),
        ),
      );
    }

    if (list.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OrganicPebbleBadge(
                size: 88,
                color: AppTheme.warmSand,
                variant: 1,
                child: Icon(
                  Icons.notifications_none_rounded,
                  size: 42,
                  color: AppTheme.mutedInk,
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Belum Ada Notifikasi',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: AppTheme.darkSlate,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Info tagihan baru, pengingat ramah dari teman, dan konfirmasi lunas bakal muncul di halaman ini.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.mutedInk,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final notif = list[index];
        final iconData = _iconForType(notif.type);
        final iconColor = _colorForType(notif.type);
        final isLast = index == list.length - 1;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 44,
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        OrganicPebbleBadge(
                          size: 40,
                          color: iconColor.withValues(alpha: 0.14),
                          variant: index,
                          child: Icon(
                            iconData,
                            color: iconColor,
                            size: 20,
                          ),
                        ),
                        if (!notif.isRead)
                          Positioned(
                            top: -2,
                            right: -2,
                            child: Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                color: AppTheme.terracotta,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.warmCream,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 1.8,
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          color: AppTheme.softBorder,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: InkWell(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(6),
                      topRight: Radius.circular(22),
                      bottomLeft: Radius.circular(22),
                      bottomRight: Radius.circular(22),
                    ),
                    onTap: () async {
                      await repo.markNotificationAsRead(notif.notifId);
                      if (!context.mounted || notif.groupId.isEmpty) return;
                      if (notif.billId.isNotEmpty) {
                        context.push(
                          '/groups/${notif.groupId}/bills/${notif.billId}',
                        );
                      } else {
                        // Notifikasi pembayaran utang -> halaman Utang & Piutang
                        context.push('/groups/${notif.groupId}/debts');
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                      decoration: BoxDecoration(
                        color: notif.isRead
                            ? AppTheme.paperWhite
                            : AppTheme.sageWash.withValues(alpha: 0.65),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(6),
                          topRight: Radius.circular(22),
                          bottomLeft: Radius.circular(22),
                          bottomRight: Radius.circular(22),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  notif.type.label,
                                  style: TextStyle(
                                    fontWeight: notif.isRead
                                        ? FontWeight.w700
                                        : FontWeight.w900,
                                    fontSize: 13.5,
                                    color: AppTheme.darkSlate,
                                  ),
                                ),
                              ),
                              Text(
                                notif.createdAt.toRelativeTime(),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.mutedInk,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            notif.message,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF39423C),
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _iconForType(NotifType type) => switch (type) {
        NotifType.newBill => Icons.receipt_long_rounded,
        NotifType.pending => Icons.hourglass_top_rounded,
        NotifType.reminder => Icons.notifications_active_rounded,
        NotifType.verified => Icons.verified_rounded,
        NotifType.rejected => Icons.cancel_rounded,
        NotifType.debtPaymentClaim => Icons.payments_rounded,
        NotifType.debtPaymentConfirmed => Icons.task_alt_rounded,
        NotifType.debtPaymentRejected => Icons.money_off_rounded,
      };

  Color _colorForType(NotifType type) => switch (type) {
        NotifType.newBill => const Color(0xFF1F638C),
        NotifType.pending => AppTheme.honeyAmber,
        NotifType.reminder => const Color(0xFF5B3FA8),
        NotifType.verified => AppTheme.statusPaid,
        NotifType.rejected => AppTheme.statusRejected,
        NotifType.debtPaymentClaim => AppTheme.honeyAmber,
        NotifType.debtPaymentConfirmed => AppTheme.statusPaid,
        NotifType.debtPaymentRejected => AppTheme.statusRejected,
      };
}
