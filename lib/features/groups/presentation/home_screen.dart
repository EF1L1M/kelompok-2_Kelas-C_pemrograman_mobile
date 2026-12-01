import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/firebase/firebase_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validator_mixin.dart';
import '../../../core/widgets/app_components.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../auth/cubit/auth_cubit.dart';
import '../../auth/cubit/auth_state.dart';
import '../cubit/group_cubit.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with FormValidatorMixin {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthCubit>().state;
    final currentUser =
        authState is AuthAuthenticated ? authState.user : null;

    if (currentUser == null) {
      return const Scaffold(
        backgroundColor: AppTheme.warmCream,
        body: SafeArea(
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.feedbackMessage!),
              backgroundColor: state.isErrorFeedback
                  ? AppTheme.statusRejected
                  : AppTheme.primaryEmerald,
            ),
          );
        }
      },
      builder: (context, groupState) {
        final actionableBills = groupState.actionableBills;
        final filteredGroups = groupState.groups.where((g) {
          if (_searchQuery.trim().isEmpty) return true;
          final q = _searchQuery.trim().toLowerCase();
          return g.groupName.toLowerCase().contains(q) ||
              g.description.toLowerCase().contains(q) ||
              g.inviteCode.toLowerCase().contains(q);
        }).toList();

        final isDesktop = ResponsiveLayout.isDesktop(context);
        final hPad = ResponsiveLayout.horizontalPadding(context);

        return Scaffold(
          backgroundColor: AppTheme.warmCream,
          body: SafeArea(
            child: isDesktop
                ? _buildDesktopBody(
                    context,
                    currentUser: currentUser,
                    groupState: groupState,
                    actionableBills: actionableBills,
                    filteredGroups: filteredGroups,
                    hPad: hPad,
                  )
                : CustomScrollView(
                    slivers: [
                      // 1. Header Ramping & Tenang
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

                      // 2. Kartu Ringkasan Saldo (Editorial & Tabular)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _buildBalanceCard(groupState.overallBalance),
                        ),
                      ),

                      // 3. Aksi Cepat (Buat Grup & Gabung Kode)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                          child: _buildQuickActionsRow(context),
                        ),
                      ),

                      // 4. Perlu Perhatian (Horizontal Strip Rapi)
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
                                    backgroundColor: AppTheme.warmSand,
                                    foregroundColor: AppTheme.darkSlate,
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

                      // 5. Header & Pencarian Daftar Grup
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                          child: _buildGroupListHeader(groupState),
                        ),
                      ),

                      // 6. Daftar Grup
                      if (filteredGroups.isEmpty)
                        SliverToBoxAdapter(
                          child: _buildEmptyGroupsView(groupState),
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
    required double hPad,
  }) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final int gridCols = screenWidth >= 1420 ? 3 : 2;

    return Column(
      children: [
        // Top bar penuh dengan border bawah halus
        Container(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
          decoration: const BoxDecoration(
            color: AppTheme.paperWhite,
            border: Border(bottom: BorderSide(color: AppTheme.softBorder)),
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
              const SizedBox(width: 10),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _showProfileSheet(context, currentUser),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.warmCream,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.softBorder),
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
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.darkSlate,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: AppTheme.mutedInk,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Konten utama 2 kolom penuh
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kolom kiri (Saldo, Aksi Cepat, Perlu Perhatian)
                SizedBox(
                  width: 356,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildBalanceCard(groupState.overallBalance),
                        const SizedBox(height: 12),
                        _buildQuickActionsRow(context),
                        if (actionableBills.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          SectionHeader(
                            title: 'Perlu Perhatian',
                            trailing: StatusTag(
                              label: '${actionableBills.length} tagihan',
                              backgroundColor: AppTheme.warmSand,
                              foregroundColor: AppTheme.darkSlate,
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
                // Kolom kanan (Daftar Grup Multi-Kolom)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildGroupListHeader(groupState, compactDesktop: true),
                      const SizedBox(height: 14),
                      Expanded(
                        child: filteredGroups.isEmpty
                            ? Center(child: _buildEmptyGroupsView(groupState))
                            : GridView.builder(
                                padding: const EdgeInsets.only(bottom: 32),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: gridCols,
                                  crossAxisSpacing: 14,
                                  mainAxisSpacing: 14,
                                  mainAxisExtent: 136,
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
    GroupDashboardState groupState, {
    bool compactDesktop = false,
  }) {
    final searchField = TextField(
      controller: _searchCtrl,
      onChanged: (val) => setState(() => _searchQuery = val),
      decoration: InputDecoration(
        hintText: 'Cari nama grup atau kode...',
        isDense: true,
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: AppTheme.mutedInk,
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
      return Row(
        children: [
          Text(
            'Grup Patungan (${groupState.groups.length})',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.35,
              color: AppTheme.darkSlate,
            ),
          ),
          const Spacer(),
          if (groupState.groups.length > 1)
            SizedBox(width: 280, child: searchField),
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
        ],
      ],
    );
  }

  Widget _buildEmptyGroupsView(GroupDashboardState groupState) {
    return EmptyStateView(
      icon: Icons.groups_outlined,
      title: groupState.groups.isEmpty
          ? 'Belum ada grup patungan'
          : 'Grup tidak ditemukan',
      subtitle: groupState.groups.isEmpty
          ? 'Buat grup baru untuk nongkrong, kos, atau liburan — atau gabung memakai kode undangan temanmu.'
          : 'Tidak ada grup yang cocok dengan "$_searchQuery".',
    );
  }

  Widget _buildNotificationIconButton(BuildContext context, int unreadCount) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifikasi',
          style: IconButton.styleFrom(
            backgroundColor: AppTheme.paperWhite,
            foregroundColor: AppTheme.darkSlate,
            side: const BorderSide(color: AppTheme.softBorder),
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
                color: AppTheme.terracotta,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.warmCream, width: 1.5),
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
    final firstName = activeUser.fullName.trim().split(RegExp(r'\s+')).first;

    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _showProfileSheet(context, activeUser),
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
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: AppTheme.darkSlate,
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
        Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              tooltip: 'Notifikasi',
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.paperWhite,
                foregroundColor: AppTheme.darkSlate,
                side: const BorderSide(color: AppTheme.softBorder),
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
                    color: AppTheme.terracotta,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.warmCream, width: 1.5),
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
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Profil & Akun',
          style: IconButton.styleFrom(
            backgroundColor: AppTheme.paperWhite,
            foregroundColor: AppTheme.darkSlate,
            side: const BorderSide(color: AppTheme.softBorder),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => _showProfileSheet(context, activeUser),
          icon: const Icon(Icons.tune_rounded, size: 20),
        ),
      ],
    );
  }

  Widget _buildBalanceCard(UserBalanceSummary balance) {
    final net = balance.netBalanceIdr;
    final isPositive = net > 0;
    final isNegative = net < 0;

    final String statusLabel = isPositive
        ? 'Harus Diterima'
        : (isNegative ? 'Harus Dibayar' : 'Semua Lunas');
    final Color statusBg = isPositive
        ? AppTheme.sageWash
        : (isNegative ? AppTheme.apricotWash : AppTheme.warmSand);
    final Color statusFg = isPositive
        ? AppTheme.primaryEmerald
        : (isNegative ? AppTheme.terracotta : AppTheme.mutedInk);

    return AppSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Ringkasan Saldo',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.mutedInk,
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
              color: isNegative ? AppTheme.terracotta : AppTheme.darkSlate,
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
                    const Text(
                      'Harus Dibayar',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      balance.totalYouOweIdr.toRupiah(),
                      style: AppTypography.money(
                        fontSize: 15.5,
                        color: balance.totalYouOweIdr > 0
                            ? AppTheme.terracotta
                            : AppTheme.darkSlate,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 34,
                color: AppTheme.softBorder,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Harus Diterima',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      balance.totalOwedToYouIdr.toRupiah(),
                      style: AppTypography.money(
                        fontSize: 15.5,
                        color: balance.totalOwedToYouIdr > 0
                            ? AppTheme.primaryEmerald
                            : AppTheme.darkSlate,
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
    final bill = item.bill;
    final bool hasPendingToVerify =
        item.isCreator && item.pendingVerificationCount > 0;
    final Color accent = item.isCreator
        ? (hasPendingToVerify ? AppTheme.honeyAmber : AppTheme.primaryEmerald)
        : (item.myStatus == PaymentStatus.pending
            ? AppTheme.honeyAmber
            : AppTheme.terracotta);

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
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      bill.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: AppTheme.darkSlate,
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
                            color: AppTheme.darkSlate,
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
                  color: AppTheme.warmSand,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Text(
                  mono,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.darkSlate,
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
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: AppTheme.darkSlate,
                            ),
                          ),
                        ),
                        if (isAdmin) ...[
                          const SizedBox(width: 6),
                          const StatusTag(
                            label: 'Admin',
                            backgroundColor: AppTheme.warmSand,
                            foregroundColor: AppTheme.mutedInk,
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
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppTheme.subtleInk,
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
                      const Icon(
                        Icons.copy_rounded,
                        size: 13,
                        color: AppTheme.mutedInk,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        group.inviteCode,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                          color: AppTheme.mutedInk,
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
                  backgroundColor: AppTheme.butterWash,
                  foregroundColor: AppTheme.honeyAmber,
                ),
                const SizedBox(width: 6),
              ],
              if (groupBalance.totalYouOweIdr > 0)
                Text(
                  'Bayar ${groupBalance.totalYouOweIdr.toRupiah()}',
                  style: AppTypography.money(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.terracotta,
                  ),
                )
              else if (groupBalance.totalOwedToYouIdr > 0)
                Text(
                  'Terima ${groupBalance.totalOwedToYouIdr.toRupiah()}',
                  style: AppTypography.money(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryEmerald,
                  ),
                )
              else
                const Text(
                  'Semua Lunas',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryEmerald,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showProfileSheet(BuildContext context, AppUser activeUser) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.softBorder,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                UserAvatar(
                  initials: activeUser.initials,
                  photoUrl: activeUser.photoUrl,
                  radius: 26,
                  fontSize: 18,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeUser.fullName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activeUser.email,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppSurfaceCard(
              color: AppTheme.warmCream,
              padding: const EdgeInsets.all(14),
              radius: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Info Tujuan Transfer (Rekening / E-Wallet)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.darkSlate,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    activeUser.paymentInfo.isNotEmpty
                        ? activeUser.paymentInfo
                        : 'Belum diatur. Tambahkan rekening atau e-wallet agar teman langsung tahu tujuan transfer.',
                    style: TextStyle(
                      fontSize: 13,
                      color: activeUser.paymentInfo.isNotEmpty
                          ? AppTheme.darkSlate
                          : AppTheme.mutedInk,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (FirebaseAppConfig.useEmulator) ...[
              const SizedBox(height: 8),
              Text(
                'Mode Emulator Lokal (${FirebaseAppConfig.emulatorHost})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.primaryEmerald,
                ),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _showEditProfileDialog(context, activeUser);
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit Profil & Info Rekening'),
            ),
            if (kDebugMode) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.push('/code-showcase');
                },
                icon: const Icon(Icons.code_rounded, size: 18),
                label: const Text('Bukti Kode & Arsitektur'),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.statusRejected,
                side: const BorderSide(color: AppTheme.softBorder),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await context.read<AuthCubit>().signOut();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Keluar dari Akun'),
            ),
            const SizedBox(height: 6),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.mutedInk,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _showDeleteAccountDialog(context, activeUser);
              },
              child: const Text(
                'Hapus Akun Permanen',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context, AppUser activeUser) {
    bool isDeleting = false;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Hapus Akun Permanen?'),
          content: Text(
            'Akun ${activeUser.email} dan profilmu akan dihapus permanen dan tidak bisa dikembalikan.\n\n'
            'Pastikan seluruh tagihan sudah selesai dan grup yang kamu kelola telah dihapus.',
          ),
          actions: [
            TextButton(
              onPressed: isDeleting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.statusRejected,
              ),
              onPressed: isDeleting
                  ? null
                  : () async {
                      setDialogState(() => isDeleting = true);
                      final err =
                          await context.read<AuthCubit>().deleteAccount();
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!context.mounted) return;
                      if (err != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(err),
                            backgroundColor: AppTheme.statusRejected,
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Akunmu sudah dihapus permanen.'),
                            backgroundColor: AppTheme.primaryEmerald,
                          ),
                        );
                        context.go('/login');
                      }
                    },
              child: Text(isDeleting ? 'Menghapus...' : 'Hapus Akun'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context, AppUser activeUser) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: activeUser.fullName);
    final paymentCtrl = TextEditingController(text: activeUser.paymentInfo);

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profil & Info Rekening'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                validator: validateFullName,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: paymentCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Rekening / E-Wallet (Opsional)',
                  hintText: 'Contoh: BCA 1234567890 a.n. Andi',
                ),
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
              if (!(formKey.currentState?.validate() ?? false)) return;
              final newName = nameCtrl.text.trim();
              final newPayment = paymentCtrl.text.trim();
              Navigator.pop(ctx);
              AppHaptics.light();
              final err = await context.read<AuthCubit>().updateProfile(
                    fullName: newName,
                    paymentInfo: newPayment,
                  );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    err ?? 'Profil & info tujuan transfer tersimpan.',
                  ),
                  backgroundColor: err != null
                      ? AppTheme.statusRejected
                      : AppTheme.primaryEmerald,
                ),
              );
            },
            child: const Text('Simpan'),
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
              const Text(
                'Kode undangan 6 karakter disiapkan otomatis agar temanmu bisa bergabung.',
                style: TextStyle(fontSize: 12, color: AppTheme.mutedInk),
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
              const Text(
                'Masukkan kode undangan 6 karakter dari teman atau Admin Grup.',
                style: TextStyle(fontSize: 12, color: AppTheme.mutedInk),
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
