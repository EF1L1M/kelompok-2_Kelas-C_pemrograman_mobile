import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../auth/cubit/auth_cubit.dart';

class NotificationDateSection {
  final String label;
  final List<AppNotification> items;

  const NotificationDateSection({
    required this.label,
    required this.items,
  });
}

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  /// Mengelompokkan notifikasi berdasarkan tanggal lokal:
  /// "Hari Ini", "Kemarin", dan "Sebelumnya".
  static List<NotificationDateSection> groupByDateSection(
    List<AppNotification> items, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final todayStart = DateTime(ref.year, ref.month, ref.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));

    final today = <AppNotification>[];
    final yesterday = <AppNotification>[];
    final earlier = <AppNotification>[];

    for (final notif in items) {
      final dt = notif.createdAt;
      if (!dt.isBefore(todayStart)) {
        today.add(notif);
      } else if (!dt.isBefore(yesterdayStart)) {
        yesterday.add(notif);
      } else {
        earlier.add(notif);
      }
    }

    return [
      if (today.isNotEmpty)
        NotificationDateSection(label: 'Hari Ini', items: today),
      if (yesterday.isNotEmpty)
        NotificationDateSection(label: 'Kemarin', items: yesterday),
      if (earlier.isNotEmpty)
        NotificationDateSection(label: 'Sebelumnya', items: earlier),
    ];
  }

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  String? _boundUid;
  Stream<List<AppNotification>>? _notifStream;
  bool _unreadOnly = false;

  void _ensureStream(String uid) {
    if (_boundUid != uid || _notifStream == null) {
      _boundUid = uid;
      _notifStream = context
          .read<BillSettlementRepository>()
          .watchUserNotifications(uid);
    }
  }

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
    final c = context.colors;
    final currentUser = context.watch<AuthCubit>().currentUser;
    if (currentUser == null) {
      return Scaffold(
        backgroundColor: c.canvas,
        body: const SafeArea(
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
        final unreadCount = list.where((n) => !n.isRead).length;
        final hasUnread = unreadCount > 0;
        final filtered = _unreadOnly
            ? list.where((n) => !n.isRead).toList()
            : list;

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
                      AppFeedback.showSnackBar(
                        context,
                        'Semua notifikasi ditandai sudah dibaca.',
                      );
                    }
                  },
                  child: const Text('Tandai Dibaca'),
                ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: isDesktop ? hPad : 0),
                child: _buildBody(
                  context,
                  snapshot: snapshot,
                  allItems: list,
                  filteredItems: filtered,
                  unreadCount: unreadCount,
                  repo: repo,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required AsyncSnapshot<List<AppNotification>> snapshot,
    required List<AppNotification> allItems,
    required List<AppNotification> filteredItems,
    required int unreadCount,
    required BillSettlementRepository repo,
  }) {
    final c = context.colors;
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

    if (allItems.isEmpty) {
      return const Center(
        child: EmptyStateView(
          icon: Icons.notifications_none_rounded,
          title: 'Belum ada notifikasi',
          subtitle:
              'Info tagihan baru, pengingat pembayaran, dan status lunas akan muncul di sini.',
        ),
      );
    }

    final sections =
        NotificationCenterScreen.groupByDateSection(filteredItems);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
          child: Row(
            children: [
              _buildFilterPill(
                context,
                label: 'Semua (${allItems.length})',
                selected: !_unreadOnly,
                onTap: () => setState(() => _unreadOnly = false),
              ),
              const SizedBox(width: 8),
              _buildFilterPill(
                context,
                label: 'Belum Dibaca ($unreadCount)',
                selected: _unreadOnly,
                onTap: () => setState(() => _unreadOnly = true),
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredItems.isEmpty
              ? Center(
                  child: EmptyStateView(
                    icon: Icons.mark_email_read_outlined,
                    title: 'Semua sudah dibaca',
                    subtitle: 'Tidak ada notifikasi yang belum dibaca saat ini.',
                    action: OutlinedButton(
                      onPressed: () => setState(() => _unreadOnly = false),
                      child: const Text('Lihat Semua Notifikasi'),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 36),
                  children: [
                    for (int s = 0; s < sections.length; s++) ...[
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          2,
                          s == 0 ? 4 : 18,
                          2,
                          8,
                        ),
                        child: Text(
                          sections[s].label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                            color: c.mutedInk,
                          ),
                        ),
                      ),
                      for (final notif in sections[s].items) ...[
                        _buildNotificationCard(context, notif, repo),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildFilterPill(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? c.ink : c.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? c.ink : c.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? c.canvas : c.mutedInk,
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    AppNotification notif,
    BillSettlementRepository repo,
  ) {
    final c = context.colors;
    final iconData = _iconForType(notif.type);
    final iconColor = _colorForType(c, notif.type);

    return AppSurfaceCard(
      padding: const EdgeInsets.all(14),
      color: notif.isRead ? c.surface : c.sageWash.withValues(alpha: 0.45),
      borderColor:
          notif.isRead ? c.border : c.primary.withValues(alpha: 0.35),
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
              color: iconColor.withValues(alpha: 0.14),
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
                        decoration: BoxDecoration(
                          color: c.primary,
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
                          color: c.ink,
                        ),
                      ),
                    ),
                    Text(
                      notif.createdAt.toRelativeTime(),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: c.subtleInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  notif.message,
                  style: TextStyle(
                    fontSize: 13,
                    color: c.mutedInk,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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

  Color _colorForType(AppPalette c, NotifType type) => switch (type) {
        NotifType.newBill => c.ink,
        NotifType.pending => c.honeyAmber,
        NotifType.reminder => c.honeyAmber,
        NotifType.verified => c.statusPaid,
        NotifType.rejected => c.statusRejected,
        NotifType.debtPaymentClaim => c.honeyAmber,
        NotifType.debtPaymentConfirmed => c.statusPaid,
        NotifType.debtPaymentRejected => c.statusRejected,
      };
}
