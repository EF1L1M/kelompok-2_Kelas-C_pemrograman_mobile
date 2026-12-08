import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validator_mixin.dart';
import '../../../core/widgets/app_components.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../auth/cubit/auth_cubit.dart';
import '../../auth/cubit/auth_state.dart';
import '../../settings/presentation/theme_toggle_button.dart';
import '../cubit/group_cubit.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with FormValidatorMixin {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _groupFilter = 'all'; // all | attention | admin
  bool _dismissedPaymentNudge = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final authState = context.watch<AuthCubit>().state;
    final currentUser =
        authState is AuthAuthenticated ? authState.user : null;

    if (currentUser == null) {
      return Scaffold(
        backgroundColor: c.canvas,
        body: const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: SkeletonCardList(count: 4, cardHeight: 92),
          ),
        ),
      );
    }

    return BlocConsumer<GroupCubit, GroupDashboardState>(
      listener: (context, state) {
        if (state.feedbackMessage != null) {
          AppFeedback.showSnackBar(
            context,
            state.feedbackMessage!,
            isError: state.isErrorFeedback,
          );
        }
      },
      builder: (context, groupState) {
        final actionableBills = groupState.actionableBills;
        final filteredGroups = groupState.groups.where((g) {
          if (_groupFilter == 'admin' && g.adminUid != currentUser.uid) {
            return false;
          }
          if (_groupFilter == 'attention') {
            final bal = groupState.balanceForGroup(g.groupId);
            final pending = groupState.pendingIncomingCountForGroup(
              g.groupId,
              currentUser.uid,
            );
            if (bal.netBalanceIdr.abs() < 1 && pending == 0) return false;
          }
          if (_searchQuery.trim().isEmpty) return true;
          final q = _searchQuery.trim().toLowerCase();
          return g.groupName.toLowerCase().contains(q) ||
              g.description.toLowerCase().contains(q) ||
              g.inviteCode.toLowerCase().contains(q);
        }).toList();

        final showPaymentNudge =
            currentUser.paymentInfo.trim().isEmpty && !_dismissedPaymentNudge;

        final isDesktop = ResponsiveLayout.isDesktop(context);
        final hPad = ResponsiveLayout.horizontalPadding(context);

        return Scaffold(
          backgroundColor: c.canvas,
          body: SafeArea(
            child: isDesktop
                ? _buildDesktopBody(
                    context,
                    currentUser: currentUser,
                    groupState: groupState,
                    actionableBills: actionableBills,
                    filteredGroups: filteredGroups,
                    showPaymentNudge: showPaymentNudge,
                    hPad: hPad,
                  )
                : CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                          child: _buildTopHeader(
                            context,
                            currentUser,
                            groupState.unreadNotifCount,
                          ),
                        ),
                      ),
                      if (showPaymentNudge)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                            child: _buildPaymentInfoNudge(context),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _buildBalanceCard(
                            context,
                            groupState.overallBalance,
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                          child: _buildQuickActionsRow(context),
                        ),
                      ),
                      if (actionableBills.isNotEmpty)
                        SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 22, 20, 10),
                                child: SectionHeader(
                                  title: 'Perlu Perhatian',
                                  trailing: StatusTag(
                                    label: '${actionableBills.length} tagihan',
                                    backgroundColor: c.surfaceSubtle,
                                    foregroundColor: c.ink,
                                  ),
                                ),
                              ),
                              SizedBox(
                                height: 112,
                                child: ListView.separated(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  scrollDirection: Axis.horizontal,
                                  itemCount: actionableBills.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 10),
                                  itemBuilder: (context, idx) => SizedBox(
                                    width: 244,
                                    child: _buildActionableCard(
                                      context,
                                      actionableBills[idx],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                          child: _buildGroupListHeader(
                            context,
                            groupState,
                            currentUser: currentUser,
                          ),
                        ),
                      ),
                      if (filteredGroups.isEmpty)
                        SliverToBoxAdapter(
                          child: _buildEmptyGroupsView(context, groupState),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 2, 20, 40),
                          sliver: SliverList.separated(
                            itemCount: filteredGroups.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final group = filteredGroups[index];
                              return _buildGroupRowCard(
                                context,
                                group: group,
                                currentUser: currentUser,
                                groupBalance:
                                    groupState.balanceForGroup(group.groupId),
                                pendingCount: groupState
                                    .pendingIncomingCountForGroup(
                                  group.groupId,
                                  currentUser.uid,
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  /// Layout penuh Windows / Desktop: Top bar penuh + Sidebar kiri (Saldo &
  /// Perlu Perhatian) + Area utama kanan (Grid 2-3 kolom Grup Patungan).
  Widget _buildDesktopBody(
    BuildContext context, {
    required AppUser currentUser,
    required GroupDashboardState groupState,
    required List<ActionableBillItem> actionableBills,
    required List<GroupModel> filteredGroups,
    required bool showPaymentNudge,
    required double hPad,
  }) {
    final c = context.colors;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final int gridCols = screenWidth >= 1420 ? 3 : 2;
    final double cardExtent = 144 * ResponsiveLayout.cardTextScale(context);

    return Column(
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: BorderSide(color: c.border)),
          ),
          child: Row(
            children: [
              const BagiTigaKanLogo(size: 32),
              const SizedBox(width: 10),
              const BagiTigaKanWordmark(fontSize: 19),
              const Spacer(),
              _buildNotificationIconButton(
                context,
                groupState.unreadNotifCount,
              ),
              const SizedBox(width: 8),
              const ThemeQuickToggleButton(useCanvasBackground: true),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: c.canvas,
                  foregroundColor: c.ink,
                  side: BorderSide(color: c.border),
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                onPressed: () => context.push('/settings'),
                icon: const Icon(Icons.settings_rounded, size: 18),
                label: const Text('Pengaturan'),
              ),
              const SizedBox(width: 10),
              PopupMenuButton<String>(
                tooltip: 'Menu Akun',
                offset: const Offset(0, 48),
                onSelected: (value) async {
                  if (value == 'settings') {
                    context.push('/settings');
                  } else if (value == 'onboarding') {
                    context.push('/onboarding');
                  } else if (value == 'logout') {
                    await context.read<AuthCubit>().signOut();
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'settings',
                    child: ListTile(
                      leading: const Icon(Icons.person_outline_rounded, size: 20),
                      title: const Text('Profil & Rekening'),
                      subtitle: Text(
                        currentUser.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'onboarding',
                    child: ListTile(
                      leading: Icon(Icons.menu_book_outlined, size: 20),
                      title: Text('Panduan Awal'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'logout',
                    child: ListTile(
                      leading: Icon(
                        Icons.logout_rounded,
                        size: 20,
                        color: c.statusRejected,
                      ),
                      title: Text(
                        'Keluar',
                        style: TextStyle(color: c.statusRejected),
                      ),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      UserAvatar(
                        initials: currentUser.initials,
                        photoUrl: currentUser.photoUrl,
                        radius: 15,
                        fontSize: 11,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        currentUser.fullName,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: c.mutedInk,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 356,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showPaymentNudge) ...[
                          _buildPaymentInfoNudge(context),
                          const SizedBox(height: 12),
                        ],
                        _buildBalanceCard(context, groupState.overallBalance),
                        const SizedBox(height: 12),
                        _buildQuickActionsRow(context),
                        if (actionableBills.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          SectionHeader(
                            title: 'Perlu Perhatian',
                            trailing: StatusTag(
                              label: '${actionableBills.length} tagihan',
                              backgroundColor: c.surfaceSubtle,
                              foregroundColor: c.ink,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...actionableBills.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: SizedBox(
                                height: 106,
                                child: _buildActionableCard(context, item),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 28),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildGroupListHeader(
                        context,
                        groupState,
                        currentUser: currentUser,
                        compactDesktop: true,
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: filteredGroups.isEmpty
                            ? Center(
                                child: _buildEmptyGroupsView(
                                  context,
                                  groupState,
                                ),
                              )
                            : GridView.builder(
                                padding: const EdgeInsets.only(bottom: 32),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: gridCols,
                                  crossAxisSpacing: 14,
                                  mainAxisSpacing: 14,
                                  mainAxisExtent: cardExtent,
                                ),
                                itemCount: filteredGroups.length,
                                itemBuilder: (context, index) {
                                  final group = filteredGroups[index];
                                  return _buildGroupRowCard(
                                    context,
                                    group: group,
                                    currentUser: currentUser,
                                    groupBalance: groupState
                                        .balanceForGroup(group.groupId),
                                    pendingCount: groupState
                                        .pendingIncomingCountForGroup(
                                      group.groupId,
                                      currentUser.uid,
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentInfoNudge(BuildContext context) {
    final c = context.colors;
    return AppSurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      color: c.sageWash,
      borderColor: c.primary.withValues(alpha: 0.35),
      onTap: () => context.push('/settings'),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_outlined,
            size: 18,
            color: c.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Isi info rekening/e-wallet di Pengaturan agar teman mudah transfer saat kamu bayar dulu.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: c.ink,
                height: 1.35,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Tutup sementara',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(Icons.close_rounded, size: 17, color: c.mutedInk),
            onPressed: () => setState(() => _dismissedPaymentNudge = true),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () {
              AppHaptics.selection();
              _showCreateGroupDialog(context);
            },
            icon: const Icon(Icons.add_rounded, size: 19),
            label: const Text('Buat Grup'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              AppHaptics.selection();
              _showJoinGroupDialog(context);
            },
            icon: const Icon(Icons.key_outlined, size: 18),
            label: const Text('Gabung Kode'),
          ),
        ),
      ],
    );
  }

  Widget _buildGroupListHeader(
    BuildContext context,
    GroupDashboardState groupState, {
    required AppUser currentUser,
    bool compactDesktop = false,
  }) {
    final c = context.colors;
    final int attentionCount = groupState.groups.where((g) {
      final bal = groupState.balanceForGroup(g.groupId);
      final pending = groupState.pendingIncomingCountForGroup(
        g.groupId,
        currentUser.uid,
      );
      return bal.netBalanceIdr.abs() >= 1 || pending > 0;
    }).length;
    final int adminCount = groupState.groups
        .where((g) => g.adminUid == currentUser.uid)
        .length;

    final Widget filterRow = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildGroupFilterChip(
            context,
            label: 'Semua (${groupState.groups.length})',
            selected: _groupFilter == 'all',
            onTap: () => setState(() => _groupFilter = 'all'),
          ),
          const SizedBox(width: 8),
          _buildGroupFilterChip(
            context,
            label: 'Perlu Aksi ($attentionCount)',
            selected: _groupFilter == 'attention',
            onTap: () => setState(() => _groupFilter = 'attention'),
          ),
          const SizedBox(width: 8),
          _buildGroupFilterChip(
            context,
            label: 'Admin ($adminCount)',
            selected: _groupFilter == 'admin',
            onTap: () => setState(() => _groupFilter = 'admin'),
          ),
        ],
      ),
    );

    final searchField = TextField(
      controller: _searchCtrl,
      onChanged: (val) => setState(() => _searchQuery = val),
      decoration: InputDecoration(
        hintText: 'Cari nama grup atau kode...',
        isDense: true,
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: c.mutedInk,
        ),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
      ),
    );

    if (compactDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Grup Patungan (${groupState.groups.length})',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.35,
                  color: c.ink,
                ),
              ),
              const Spacer(),
              if (groupState.groups.length > 1)
                SizedBox(width: 280, child: searchField),
            ],
          ),
          if (groupState.groups.length > 1) ...[
            const SizedBox(height: 10),
            filterRow,
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Grup Patungan (${groupState.groups.length})',
        ),
        if (groupState.groups.length > 1) ...[
          const SizedBox(height: 10),
          searchField,
          const SizedBox(height: 10),
          filterRow,
        ],
      ],
    );
  }

  Widget _buildGroupFilterChip(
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
        const Spacer(),
        _buildNotificationIconButton(context, unreadCount),
        const SizedBox(width: 6),
        const ThemeQuickToggleButton(),
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'Pengaturan',
          style: IconButton.styleFrom(
            backgroundColor: c.surface,
            foregroundColor: c.ink,
            side: BorderSide(color: c.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => context.push('/settings'),
          icon: const Icon(Icons.settings_rounded, size: 20),
        ),
      ],
    );
  }

  Widget _buildBalanceCard(BuildContext context, UserBalanceSummary balance) {
    final c = context.colors;
    final net = balance.netBalanceIdr;
    final isPositive = net > 0;
    final isNegative = net < 0;

    final String statusLabel = isPositive
        ? 'Harus Diterima'
        : (isNegative ? 'Harus Dibayar' : 'Semua Lunas');
    final Color statusBg = isPositive
        ? c.sageWash
        : (isNegative ? c.apricotWash : c.surfaceSubtle);
    final Color statusFg = isPositive
        ? c.statusPaid
        : (isNegative ? c.terracotta : c.mutedInk);

    return AppSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Ringkasan Saldo',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: c.mutedInk,
                ),
              ),
              StatusTag(
                label: statusLabel,
                backgroundColor: statusBg,
                foregroundColor: statusFg,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${isPositive ? "+" : ""}${net.toRupiah()}',
            style: AppTypography.money(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.9,
              color: isNegative ? c.terracotta : c.ink,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Harus Dibayar',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      balance.totalYouOweIdr.toRupiah(),
                      style: AppTypography.money(
                        fontSize: 15.5,
                        color:
                            balance.totalYouOweIdr > 0 ? c.terracotta : c.ink,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 34,
                color: c.border,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Harus Diterima',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      balance.totalOwedToYouIdr.toRupiah(),
                      style: AppTypography.money(
                        fontSize: 15.5,
                        color: balance.totalOwedToYouIdr > 0
                            ? c.statusPaid
                            : c.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyGroupsView(
    BuildContext context,
    GroupDashboardState groupState,
  ) {
    final bool hasNoGroups = groupState.groups.isEmpty;
    return EmptyStateView(
      icon: Icons.groups_outlined,
      title: hasNoGroups
          ? 'Belum ada grup patungan'
          : _searchQuery.trim().isNotEmpty
              ? 'Grup tidak ditemukan'
              : 'Tidak ada grup di filter ini',
      subtitle: hasNoGroups
          ? 'Buat grup baru untuk nongkrong, kos, atau liburan — atau gabung memakai kode undangan temanmu.'
          : _searchQuery.trim().isNotEmpty
              ? 'Tidak ada grup yang cocok dengan "${_searchQuery.trim()}".'
              : 'Coba pilih filter "Semua" untuk melihat seluruh grupmu.',
      action: hasNoGroups
          ? ElevatedButton.icon(
              onPressed: () {
                AppHaptics.selection();
                _showCreateGroupDialog(context);
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Buat Grup Pertama'),
            )
          : OutlinedButton(
              onPressed: () {
                _searchCtrl.clear();
                setState(() {
                  _searchQuery = '';
                  _groupFilter = 'all';
                });
              },
              child: const Text('Reset Filter'),
            ),
    );
  }

  Widget _buildNotificationIconButton(BuildContext context, int unreadCount) {
    final c = context.colors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifikasi',
          style: IconButton.styleFrom(
            backgroundColor: c.surface,
            foregroundColor: c.ink,
            side: BorderSide(color: c.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => context.push('/notifications'),
          icon: const Icon(Icons.notifications_none_rounded, size: 21),
        ),
        if (unreadCount > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 5.5,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: c.terracotta,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.canvas, width: 1.5),
              ),
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTopHeader(
    BuildContext context,
    AppUser activeUser,
    int unreadCount,
  ) {
    final c = context.colors;
    final firstName = activeUser.fullName.trim().split(RegExp(r'\s+')).first;

    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.push('/settings'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            child: Row(
              children: [
                UserAvatar(
                  initials: activeUser.initials,
                  photoUrl: activeUser.photoUrl,
                  radius: 19,
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      firstName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: c.ink,
                      ),
                    ),
                    const BagiTigaKanWordmark(fontSize: 12),
                  ],
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        _buildNotificationIconButton(context, unreadCount),
        const SizedBox(width: 6),
        const ThemeQuickToggleButton(),
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'Pengaturan',
          style: IconButton.styleFrom(
            backgroundColor: c.surface,
            foregroundColor: c.ink,
            side: BorderSide(color: c.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => context.push('/settings'),
          icon: const Icon(Icons.settings_rounded, size: 20),
        ),
      ],
    );
  }

  Widget _buildBalanceCard(BuildContext context, UserBalanceSummary balance) {
    final c = context.colors;
    final net = balance.netBalanceIdr;
    final isPositive = net > 0;
    final isNegative = net < 0;

    final String statusLabel = isPositive
        ? 'Harus Diterima'
        : (isNegative ? 'Harus Dibayar' : 'Semua Lunas');
    final Color statusBg = isPositive
        ? c.sageWash
        : (isNegative ? c.apricotWash : c.surfaceSubtle);
    final Color statusFg = isPositive
        ? c.statusPaid
        : (isNegative ? c.terracotta : c.mutedInk);

    return AppSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Ringkasan Saldo',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: c.mutedInk,
                ),
              ),
              StatusTag(
                label: statusLabel,
                backgroundColor: statusBg,
                foregroundColor: statusFg,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${isPositive ? "+" : ""}${net.toRupiah()}',
            style: AppTypography.money(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.9,
              color: isNegative ? c.terracotta : c.ink,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Harus Dibayar',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      balance.totalYouOweIdr.toRupiah(),
                      style: AppTypography.money(
                        fontSize: 15.5,
                        color:
                            balance.totalYouOweIdr > 0 ? c.terracotta : c.ink,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 34,
                color: c.border,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Harus Diterima',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      balance.totalOwedToYouIdr.toRupiah(),
                      style: AppTypography.money(
                        fontSize: 15.5,
                        color: balance.totalOwedToYouIdr > 0
                            ? c.statusPaid
                            : c.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionableCard(
    BuildContext context,
    ActionableBillItem item,
  ) {
    final c = context.colors;
    final bill = item.bill;
    final bool hasPendingToVerify =
        item.isCreator && item.pendingVerificationCount > 0;
    final Color accent = item.isCreator
        ? (hasPendingToVerify ? c.honeyAmber : c.primary)
        : (item.myStatus == PaymentStatus.pending
            ? c.honeyAmber
            : c.terracotta);

    final String statusText = item.isCreator
        ? (hasPendingToVerify
            ? '${item.pendingVerificationCount} perlu dicek'
            : 'Menunggu teman')
        : item.myStatus.shortLabel;

    return AppSurfaceCard(
      padding: EdgeInsets.zero,
      radius: 14,
      onTap: () =>
          context.push('/groups/${bill.groupId}/bills/${bill.billId}'),
      child: Row(
        children: [
          Container(
            width: 4,
            height: double.infinity,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(14),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.groupName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: c.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    bill.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                      color: c.ink,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          statusText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        item.amountIdr.toRupiah(),
                        style: AppTypography.money(
                          fontSize: 14.5,
                          color: c.ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupRowCard(
    BuildContext context, {
    required GroupModel group,
    required AppUser currentUser,
    required UserBalanceSummary groupBalance,
    required int pendingCount,
  }) {
    final c = context.colors;
    final isAdmin = group.adminUid == currentUser.uid;
    final memberCount =
        group.memberUids.isNotEmpty ? group.memberUids.length : 1;
    final String mono = group.groupName.trim().isNotEmpty
        ? group.groupName.trim()[0].toUpperCase()
        : 'G';

    return AppSurfaceCard(
      padding: const EdgeInsets.all(15),
      onTap: () => context.push('/groups/${group.groupId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: c.surfaceSubtle,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Text(
                  mono,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            group.groupName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: c.ink,
                            ),
                          ),
                        ),
                        if (isAdmin) ...[
                          const SizedBox(width: 6),
                          StatusTag(
                            label: 'Admin',
                            backgroundColor: c.surfaceSubtle,
                            foregroundColor: c.mutedInk,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      group.description.isEmpty
                          ? '$memberCount anggota'
                          : '${group.description} · $memberCount anggota',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: c.subtleInk,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 10),
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  AppHaptics.selection();
                  Clipboard.setData(ClipboardData(text: group.inviteCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Kode undangan ${group.inviteCode} disalin.',
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.copy_rounded,
                        size: 13,
                        color: c.mutedInk,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        group.inviteCode,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                          color: c.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              if (pendingCount > 0) ...[
                StatusTag(
                  label: '$pendingCount perlu dicek',
                  backgroundColor: c.butterWash,
                  foregroundColor: c.honeyAmber,
                ),
                const SizedBox(width: 6),
              ],
              if (groupBalance.totalYouOweIdr > 0)
                Text(
                  'Bayar ${groupBalance.totalYouOweIdr.toRupiah()}',
                  style: AppTypography.money(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.terracotta,
                  ),
                )
              else if (groupBalance.totalOwedToYouIdr > 0)
                Text(
                  'Terima ${groupBalance.totalOwedToYouIdr.toRupiah()}',
                  style: AppTypography.money(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.statusPaid,
                  ),
                )
              else
                Text(
                  'Semua Lunas',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.statusPaid,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showCreateGroupDialog(BuildContext context) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buat Grup Patungan'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                validator: (v) {
                  if (v == null || v.trim().length < 3) {
                    return 'Nama grup minimal 3 karakter.';
                  }
                  return null;
                },
                decoration: const InputDecoration(
                  labelText: 'Nama Grup',
                  hintText: 'Contoh: Liburan Bali',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan Singkat (Opsional)',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Kode undangan 6 karakter disiapkan otomatis agar temanmu bisa bergabung.',
                style: TextStyle(fontSize: 12, color: ctx.colors.mutedInk),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx);
                AppHaptics.light();
                final created = await context.read<GroupCubit>().createGroup(
                      groupName: nameCtrl.text,
                      description: descCtrl.text,
                    );
                if (created != null && context.mounted) {
                  context.push('/groups/${created.groupId}');
                }
              }
            },
            child: const Text('Buat Grup'),
          ),
        ],
      ),
    );
  }

  void _showJoinGroupDialog(BuildContext context) {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gabung via Kode Undangan'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: codeCtrl,
                textCapitalization: TextCapitalization.characters,
                validator: validateInviteCode,
                decoration: const InputDecoration(
                  labelText: 'Kode Undangan (6 Karakter)',
                  hintText: 'Contoh: BALI26',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Masukkan kode undangan 6 karakter dari teman atau Admin Grup.',
                style: TextStyle(fontSize: 12, color: ctx.colors.mutedInk),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx);
                AppHaptics.light();
                final joined = await context
                    .read<GroupCubit>()
                    .joinGroupByCode(codeCtrl.text);
                if (joined != null && context.mounted) {
                  context.push('/groups/${joined.groupId}');
                }
              }
            },
            child: const Text('Gabung'),
          ),
        ],
      ),
    );
  }
}
