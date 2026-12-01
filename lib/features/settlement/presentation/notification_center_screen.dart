import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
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
      return const Scaffold(
        backgroundColor: AppTheme.warmCream,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: SkeletonCardList(count: 4, cardHeight: 74),
          ),
        ),
      );
    }

    _ensureStream(currentUser.uid);
    final repo = context.read<BillSettlementRepository>();

    return StreamBuilder<List<AppNotification>>(
      stream: _notifStream,
      builder: (context, snapshot) {
        final list = snapshot.data ?? const [];
        final hasUnread = list.any((n) => !n.isRead);

        final isDesktop = ResponsiveLayout.isDesktop(context);
        final hPad = ResponsiveLayout.horizontalPadding(context);

        return Scaffold(
          backgroundColor: AppTheme.warmCream,
          appBar: AppBar(
            backgroundColor:
                isDesktop ? AppTheme.paperWhite : AppTheme.warmCream,
            bottom: isDesktop
                ? const PreferredSize(
                    preferredSize: Size.fromHeight(1),
                    child: Divider(height: 1),
                  )
                : null,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/home'),
            ),
            title: const Text('Notifikasi'),
            actions: [
              if (hasUnread)
                TextButton(
                  onPressed: () async {
                    AppHaptics.selection();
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
                  child: const Text('Tandai Dibaca'),
                ),
            ],
          ),
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: isDesktop ? hPad : 0),
            child: _buildBody(context, snapshot, list, repo),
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
      return const Padding(
        padding: EdgeInsets.all(18),
        child: SkeletonCardList(count: 5, cardHeight: 74),
      );
    }

    if (snapshot.hasError) {
      return const Center(
        child: EmptyStateView(
          icon: Icons.cloud_off_outlined,
          title: 'Gagal memuat notifikasi',
          subtitle: 'Periksa koneksi internetmu lalu coba lagi sebentar ya.',
        ),
      );
    }

    if (list.isEmpty) {
      return const Center(
        child: EmptyStateView(
          icon: Icons.notifications_none_rounded,
          title: 'Belum ada notifikasi',
          subtitle:
              'Info tagihan baru, pengingat pembayaran, dan status lunas akan muncul di sini.',
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 36),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final notif = list[index];
        final iconData = _iconForType(notif.type);
        final iconColor = _colorForType(notif.type);

        return AppSurfaceCard(
          padding: const EdgeInsets.all(14),
          color: notif.isRead ? AppTheme.paperWhite : const Color(0xFFFDFCF9),
          borderColor: notif.isRead
              ? AppTheme.softBorder
              : AppTheme.primaryEmerald.withValues(alpha: 0.35),
          onTap: () async {
            AppHaptics.selection();
            await repo.markNotificationAsRead(notif.notifId);
            if (!context.mounted || notif.groupId.isEmpty) return;
            if (notif.billId.isNotEmpty) {
              context.push('/groups/${notif.groupId}/bills/${notif.billId}');
            } else {
              context.push('/groups/${notif.groupId}/debts');
            }
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(iconData, color: iconColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!notif.isRead) ...[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppTheme.primaryEmerald,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            notif.type.label,
                            style: TextStyle(
                              fontWeight: notif.isRead
                                  ? FontWeight.w600
                                  : FontWeight.w700,
                              fontSize: 13.5,
                              color: AppTheme.darkSlate,
                            ),
                          ),
                        ),
                        Text(
                          notif.createdAt.toRelativeTime(),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.subtleInk,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notif.message,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.mutedInk,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _iconForType(NotifType type) => switch (type) {
        NotifType.newBill => Icons.receipt_long_outlined,
        NotifType.pending => Icons.schedule_rounded,
        NotifType.reminder => Icons.notifications_outlined,
        NotifType.verified => Icons.check_circle_outline_rounded,
        NotifType.rejected => Icons.error_outline_rounded,
        NotifType.debtPaymentClaim => Icons.payments_outlined,
        NotifType.debtPaymentConfirmed => Icons.task_alt_rounded,
        NotifType.debtPaymentRejected => Icons.error_outline_rounded,
      };

  Color _colorForType(NotifType type) => switch (type) {
        NotifType.newBill => AppTheme.darkSlate,
        NotifType.pending => AppTheme.honeyAmber,
        NotifType.reminder => AppTheme.honeyAmber,
        NotifType.verified => AppTheme.statusPaid,
        NotifType.rejected => AppTheme.statusRejected,
        NotifType.debtPaymentClaim => AppTheme.honeyAmber,
        NotifType.debtPaymentConfirmed => AppTheme.statusPaid,
        NotifType.debtPaymentRejected => AppTheme.statusRejected,
      };
}
