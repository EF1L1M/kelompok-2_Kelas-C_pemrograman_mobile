import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/exceptions/auth_exception.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validator_mixin.dart';
import '../../../core/widgets/app_components.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../../repositories/group_repository.dart';
import '../../auth/cubit/auth_cubit.dart';
import '../cubit/group_cubit.dart';

class GroupDetailScreen extends StatefulWidget {
  final String groupId;

  const GroupDetailScreen({
    super.key,
    required this.groupId,
  });

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen>
    with FormValidatorMixin {
  String _statusFilter = 'all'; // all | open | settled
  final TextEditingController _billSearchCtrl = TextEditingController();
  String _billSearchQuery = '';

  late Stream<GroupModel?> _groupStream;
  late Stream<List<GroupMemberProfile>> _membersStream;
  late Stream<List<BillModel>> _billsStream;

  @override
  void initState() {
    super.initState();
    _initStreams();
  }

  @override
  void dispose() {
    _billSearchCtrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant GroupDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupId != widget.groupId) {
      _initStreams();
    }
  }

  void _initStreams() {
    final groupRepo = context.read<GroupRepository>();
    final settlementRepo = context.read<BillSettlementRepository>();
    _groupStream = groupRepo.watchGroup(widget.groupId);
    _membersStream = groupRepo.watchGroupMembersWithProfiles(widget.groupId);
    _billsStream = settlementRepo.watchGroupBills(widget.groupId);
  }

  void _safeGoBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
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
            child: SkeletonCardList(count: 4),
          ),
        ),
      );
    }

    final settlementRepo = context.read<BillSettlementRepository>();

    return StreamBuilder<GroupModel?>(
      stream: _groupStream,
      builder: (context, groupSnap) {
        if (groupSnap.hasError) {
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => _safeGoBack(context),
              ),
              title: const Text('Akses Grup Ditolak'),
            ),
            body: Center(
              child: EmptyStateView(
                icon: Icons.lock_outline_rounded,
                title: 'Tidak dapat mengakses grup',
                subtitle:
                    'Kamu belum terdaftar di grup ini atau grup tidak lagi tersedia.',
                action: ElevatedButton(
                  onPressed: () => context.go('/home'),
                  child: const Text('Kembali ke Beranda'),
                ),
              ),
            ),
          );
        }

        if (groupSnap.connectionState == ConnectionState.waiting &&
            !groupSnap.hasData) {
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => _safeGoBack(context),
              ),
            ),
            body: const Padding(
              padding: EdgeInsets.all(20),
              child: SkeletonCardList(count: 4, cardHeight: 90),
            ),
          );
        }

        final group = groupSnap.data;
        if (group == null) {
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => _safeGoBack(context),
              ),
              title: const Text('Grup Tidak Ditemukan'),
            ),
            body: Center(
              child: EmptyStateView(
                icon: Icons.groups_outlined,
                title: 'Grup tidak ditemukan',
                subtitle: 'Grup ini mungkin sudah dihapus oleh Admin Grup.',
                action: ElevatedButton(
                  onPressed: () => context.go('/home'),
                  child: const Text('Kembali ke Beranda'),
                ),
              ),
            ),
          );
        }

        return StreamBuilder<List<GroupMemberProfile>>(
          stream: _membersStream,
          builder: (context, membersSnap) {
            final members = membersSnap.data ?? const [];
            final myProfile =
                members.where((m) => m.user.uid == currentUser.uid).firstOrNull;
            final bool isAdmin =
                myProfile?.membership.role == GroupRole.admin ||
                    group.adminUid == currentUser.uid;

            final bool isDesktop = ResponsiveLayout.isDesktop(context);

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
                  onPressed: () => _safeGoBack(context),
                ),
                title: Text(
                  group.groupName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: c.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () {
                      AppHaptics.selection();
                      Clipboard.setData(ClipboardData(text: group.inviteCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Kode ${group.inviteCode} disalin.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: Text(
                      group.inviteCode,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Opsi Grup',
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: (value) {
                      if (value == 'share_link') {
                        AppHaptics.selection();
                        final link =
                            'https://bagitigakan.web.app/join/${group.inviteCode}';
                        Clipboard.setData(ClipboardData(text: link));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Tautan undangan disalin: $link'),
                            backgroundColor: c.primaryButton,
                          ),
                        );
                      } else if (value == 'edit') {
                        _showEditGroupDialog(context, group, currentUser.uid);
                      } else if (value == 'delete') {
                        _showDeleteGroupConfirmation(
                          context,
                          group,
                          currentUser.uid,
                        );
                      } else if (value == 'leave') {
                        _showLeaveGroupConfirmation(
                          context,
                          group,
                          currentUser.uid,
                        );
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'share_link',
                        child: ListTile(
                          leading: Icon(Icons.link_rounded, size: 20),
                          title: Text('Salin Tautan Undangan'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                        ),
                      ),
                      if (isAdmin) ...[
                        const PopupMenuItem(
                          value: 'edit',
                          child: ListTile(
                            leading: Icon(Icons.edit_outlined, size: 20),
                            title: Text('Edit Info Grup'),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: c.statusRejected,
                            ),
                            title: Text(
                              'Hapus Grup',
                              style: TextStyle(color: c.statusRejected),
                            ),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                          ),
                        ),
                      ] else
                        PopupMenuItem(
                          value: 'leave',
                          child: ListTile(
                            leading: Icon(
                              Icons.logout_rounded,
                              size: 20,
                              color: c.statusRejected,
                            ),
                            title: Text(
                              'Keluar dari Grup',
                              style: TextStyle(color: c.statusRejected),
                            ),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              floatingActionButton: isDesktop
                  ? null
                  : FloatingActionButton.extended(
                      onPressed: () {
                        AppHaptics.selection();
                        context.push('/groups/${widget.groupId}/create-bill');
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Catat Tagihan'),
                    ),
              body: StreamBuilder<List<BillModel>>(
                stream: _billsStream,
                builder: (context, snapshot) {
                  final allBills = snapshot.data ?? const [];
                  final String query = _billSearchQuery.trim().toLowerCase();
                  final filteredBills = allBills.where((b) {
                    if (_statusFilter == 'open' &&
                        b.status != BillStatus.open) {
                      return false;
                    }
                    if (_statusFilter == 'settled' &&
                        b.status != BillStatus.settled) {
                      return false;
                    }
                    if (query.isNotEmpty) {
                      final matchesTitle =
                          b.title.toLowerCase().contains(query);
                      final matchesCurrency =
                          b.currencyCode.toLowerCase().contains(query);
                      if (!matchesTitle && !matchesCurrency) return false;
                    }
                    return true;
                  }).toList();

                  final now = DateTime.now();
                  final double myMonthlySpendingIdr = allBills
                      .where(
                        (b) =>
                            b.createdAt.year == now.year &&
                            b.createdAt.month == now.month,
                      )
                      .fold<double>(
                        0.0,
                        (acc, b) =>
                            acc +
                            (b.participantSummaries[currentUser.uid]
                                    ?.totalDueIdr ??
                                0.0),
                      );
                  final int pendingIncomingCount = context
                      .watch<GroupCubit>()
                      .state
                      .pendingIncomingCountForGroup(
                        widget.groupId,
                        currentUser.uid,
                      );

                  final groupBalance =
                      settlementRepo.calculateUserBalanceFromBills(
                    userUid: currentUser.uid,
                    bills: allBills,
                    groupIdFilter: widget.groupId,
                  );
                  final totalGroupSpendingIdr = allBills.fold<double>(
                    0.0,
                    (acc, b) => acc + b.grandTotalIdr,
                  );

                  final summaryCard = AppSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (group.description.isNotEmpty) ...[
                          Text(
                            group.description,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: c.mutedInk,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _showMembersBottomSheet(
                            context,
                            group: group,
                            members: members,
                            isAdmin: isAdmin,
                            currentUid: currentUser.uid,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                if (members.isNotEmpty) ...[
                                  AvatarStack(
                                    radius: 13,
                                    maxVisible: 4,
                                    items: members
                                        .map(
                                          (m) => AvatarStackItem(
                                            initials: m.user.initials,
                                            photoUrl: m.user.photoUrl,
                                            tooltip: m.user.fullName,
                                          ),
                                        )
                                        .toList(),
                                  ),
                                  const SizedBox(width: 10),
                                ] else ...[
                                  Icon(
                                    Icons.people_outline_rounded,
                                    size: 18,
                                    color: c.primary,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    '${members.length} anggota · Kelola',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: c.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusTag(
                                  label: isAdmin ? 'Admin Grup' : 'Anggota',
                                  backgroundColor: c.surfaceSubtle,
                                  foregroundColor: c.mutedInk,
                                ),
                                const Spacer(),
                                StatusTag(
                                  label: isAdmin ? 'Admin Grup' : 'Anggota',
                                  backgroundColor: c.surfaceSubtle,
                                  foregroundColor: c.mutedInk,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: _StatColumn(
                                label: 'Total Grup',
                                value: totalGroupSpendingIdr.toRupiah(),
                                valueColor: c.ink,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 30,
                              color: c.border,
                            ),
                            Expanded(
                              child: _StatColumn(
                                label: 'Harus Dibayar',
                                value: groupBalance.totalYouOweIdr.toRupiah(),
                                valueColor: groupBalance.totalYouOweIdr > 0
                                    ? c.terracotta
                                    : c.ink,
                                align: CrossAxisAlignment.center,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 30,
                              color: c.border,
                            ),
                            Expanded(
                              child: _StatColumn(
                                label: 'Harus Diterima',
                                value:
                                    groupBalance.totalOwedToYouIdr.toRupiah(),
                                valueColor: groupBalance.totalOwedToYouIdr > 0
                                    ? c.statusPaid
                                    : c.ink,
                                align: CrossAxisAlignment.end,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );

                  final debtShortcutCard = AppSurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    borderColor:
                        pendingIncomingCount > 0 ? c.honeyAmber : c.border,
                    onTap: () =>
                        context.push('/groups/${widget.groupId}/debts'),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: c.sageWash,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 20,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Utang Bareng',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                      color: c.ink,
                                    ),
                                  ),
                                  if (pendingIncomingCount > 0) ...[
                                    const SizedBox(width: 8),
                                    StatusTag(
                                      label: '$pendingIncomingCount perlu dicek',
                                      backgroundColor: c.butterWash,
                                      foregroundColor: c.honeyAmber,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Harus Dibayar ${groupBalance.totalYouOweIdr.toRupiah()} · '
                                'Harus Diterima ${groupBalance.totalOwedToYouIdr.toRupiah()}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: c.subtleInk,
                        ),
                      ],
                    ),
                  );

                  final filterChipsRow = SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChipTab(
                          label: 'Semua (${allBills.length})',
                          selected: _statusFilter == 'all',
                          onTap: () {
                            AppHaptics.selection();
                            setState(() => _statusFilter = 'all');
                          },
                        ),
                        const SizedBox(width: 8),
                        _FilterChipTab(
                          label:
                              'Belum Lunas (${allBills.where((b) => b.status == BillStatus.open).length})',
                          selected: _statusFilter == 'open',
                          onTap: () {
                            AppHaptics.selection();
                            setState(() => _statusFilter = 'open');
                          },
                        ),
                        const SizedBox(width: 8),
                        _FilterChipTab(
                          label:
                              'Lunas (${allBills.where((b) => b.status == BillStatus.settled).length})',
                          selected: _statusFilter == 'settled',
                          onTap: () {
                            AppHaptics.selection();
                            setState(() => _statusFilter = 'settled');
                          },
                        ),
                      ],
                    ),
                  );

                  final searchField = TextField(
                    controller: _billSearchCtrl,
                    onChanged: (val) => setState(() => _billSearchQuery = val),
                    decoration: InputDecoration(
                      hintText: 'Cari judul tagihan...',
                      isDense: true,
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: c.mutedInk,
                      ),
                      suffixIcon: _billSearchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _billSearchCtrl.clear();
                                setState(() => _billSearchQuery = '');
                              },
                            )
                          : null,
                    ),
                  );

                  if (isDesktop) {
                    final hPad = ResponsiveLayout.horizontalPadding(context);
                    final int gridCols =
                        MediaQuery.sizeOf(context).width >= 1320 ? 2 : 1;

                    return Padding(
                      padding: EdgeInsets.fromLTRB(hPad, 22, hPad, 0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Sidebar Kiri: Info Grup, Utang Bareng & CTA Catat Tagihan
                          SizedBox(
                            width: 356,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.only(bottom: 32),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      AppHaptics.selection();
                                      context.push(
                                        '/groups/${widget.groupId}/create-bill',
                                      );
                                    },
                                    icon: const Icon(Icons.add_rounded),
                                    label: const Text('Catat Tagihan Baru'),
                                  ),
                                  const SizedBox(height: 14),
                                  summaryCard,
                                  const SizedBox(height: 12),
                                  debtShortcutCard,
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 28),
                          // Area Utama Kanan: Daftar Tagihan Full Width
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Daftar Tagihan (${filteredBills.length})',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.35,
                                        color: c.ink,
                                      ),
                                    ),
                                    if (myMonthlySpendingIdr > 0) ...[
                                      const SizedBox(width: 10),
                                      StatusTag(
                                        label:
                                            'Bulan ini: ${myMonthlySpendingIdr.toRupiah()}',
                                        backgroundColor: c.sageWash,
                                        foregroundColor: c.primary,
                                      ),
                                    ],
                                    const Spacer(),
                                    if (allBills.isNotEmpty)
                                      SizedBox(width: 260, child: searchField),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                filterChipsRow,
                                const SizedBox(height: 14),
                                Expanded(
                                  child: snapshot.connectionState ==
                                              ConnectionState.waiting &&
                                          !snapshot.hasData
                                      ? const SkeletonCardList(
                                          count: 4,
                                          cardHeight: 92,
                                        )
                                      : filteredBills.isEmpty
                                          ? Center(
                                              child: EmptyStateView(
                                                icon: Icons
                                                    .receipt_long_outlined,
                                                title: allBills.isEmpty
                                                    ? 'Belum ada tagihan dicatat'
                                                    : _billSearchQuery
                                                            .trim()
                                                            .isNotEmpty
                                                        ? 'Tagihan "${_billSearchQuery.trim()}" tidak ditemukan'
                                                        : 'Tidak ada tagihan di filter ini',
                                                subtitle: allBills.isEmpty
                                                    ? 'Klik "Catat Tagihan Baru" di panel kiri setelah makan atau belanja bareng.'
                                                    : 'Coba pilih filter lain atau ubah kata kunci pencarian.',
                                                action: allBills.isEmpty
                                                    ? ElevatedButton.icon(
                                                        onPressed: () {
                                                          AppHaptics.selection();
                                                          context.push(
                                                            '/groups/${widget.groupId}/create-bill',
                                                          );
                                                        },
                                                        icon: const Icon(
                                                          Icons.add_rounded,
                                                          size: 18,
                                                        ),
                                                        label: const Text(
                                                          'Catat Tagihan Pertama',
                                                        ),
                                                      )
                                                    : OutlinedButton(
                                                        onPressed: () {
                                                          _billSearchCtrl.clear();
                                                          setState(() {
                                                            _billSearchQuery = '';
                                                            _statusFilter = 'all';
                                                          });
                                                        },
                                                        child: const Text(
                                                          'Reset Filter',
                                                        ),
                                                      ),
                                              ),
                                            )
                                          : gridCols == 2
                                              ? GridView.builder(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    bottom: 36,
                                                  ),
                                                  gridDelegate:
                                                      SliverGridDelegateWithFixedCrossAxisCount(
                                                    crossAxisCount: 2,
                                                    crossAxisSpacing: 14,
                                                    mainAxisSpacing: 14,
                                                    mainAxisExtent: 114 *
                                                        ResponsiveLayout
                                                            .cardTextScale(
                                                          context,
                                                        ),
                                                  ),
                                                  itemCount:
                                                      filteredBills.length,
                                                  itemBuilder:
                                                      (context, index) {
                                                    final bill =
                                                        filteredBills[index];
                                                    return _BillLedgerRow(
                                                      bill: bill,
                                                      isCreator:
                                                          bill.creatorUid ==
                                                              currentUser.uid,
                                                      onTap: () => context.push(
                                                        '/groups/${widget.groupId}/bills/${bill.billId}',
                                                      ),
                                                    );
                                                  },
                                                )
                                              : ListView.separated(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    bottom: 36,
                                                  ),
                                                  itemCount:
                                                      filteredBills.length,
                                                  separatorBuilder: (_, __) =>
                                                      const SizedBox(
                                                    height: 10,
                                                  ),
                                                  itemBuilder:
                                                      (context, index) {
                                                    final bill =
                                                        filteredBills[index];
                                                    return _BillLedgerRow(
                                                      bill: bill,
                                                      isCreator:
                                                          bill.creatorUid ==
                                                              currentUser.uid,
                                                      onTap: () => context.push(
                                                        '/groups/${widget.groupId}/bills/${bill.billId}',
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
                    );
                  }

                  // Layout Android / Mobile asli (single-column + FAB)
                  return CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                          child: summaryCard,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                          child: debtShortcutCard,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SectionHeader(
                                title:
                                    'Daftar Tagihan (${filteredBills.length})',
                                trailing: myMonthlySpendingIdr > 0
                                    ? StatusTag(
                                        label:
                                            'Bulan ini: ${myMonthlySpendingIdr.toRupiah()}',
                                        backgroundColor: c.sageWash,
                                        foregroundColor: c.primary,
                                      )
                                    : null,
                              ),
                              if (allBills.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                searchField,
                              ],
                              const SizedBox(height: 10),
                              filterChipsRow,
                            ],
                          ),
                        ),
                      ),
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(18, 4, 18, 80),
                            child: SkeletonCardList(count: 3, cardHeight: 82),
                          ),
                        )
                      else if (filteredBills.isEmpty)
                        SliverToBoxAdapter(
                          child: EmptyStateView(
                            icon: Icons.receipt_long_outlined,
                            title: allBills.isEmpty
                                ? 'Belum ada tagihan dicatat'
                                : _billSearchQuery.trim().isNotEmpty
                                    ? 'Tagihan "${_billSearchQuery.trim()}" tidak ditemukan'
                                    : 'Tidak ada tagihan di filter ini',
                            subtitle: allBills.isEmpty
                                ? 'Tekan "Catat Tagihan" di kanan bawah setelah makan atau belanja bareng.'
                                : 'Coba pilih filter lain atau ubah kata kunci pencarian.',
                            action: allBills.isEmpty
                                ? ElevatedButton.icon(
                                    onPressed: () {
                                      AppHaptics.selection();
                                      context.push(
                                        '/groups/${widget.groupId}/create-bill',
                                      );
                                    },
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    label: const Text('Catat Tagihan Pertama'),
                                  )
                                : OutlinedButton(
                                    onPressed: () {
                                      _billSearchCtrl.clear();
                                      setState(() {
                                        _billSearchQuery = '';
                                        _statusFilter = 'all';
                                      });
                                    },
                                    child: const Text('Reset Filter'),
                                  ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(18, 2, 18, 96),
                          sliver: SliverList.separated(
                            itemCount: filteredBills.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final bill = filteredBills[index];
                              return _BillLedgerRow(
                                bill: bill,
                                isCreator: bill.creatorUid == currentUser.uid,
                                onTap: () => context.push(
                                  '/groups/${widget.groupId}/bills/${bill.billId}',
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  void _showMembersBottomSheet(
    BuildContext context, {
    required GroupModel group,
    required List<GroupMemberProfile> members,
    required bool isAdmin,
    required String currentUid,
  }) {
    final emailCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ctx.colors.border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Anggota Grup (${members.length})',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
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
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: Text(group.inviteCode),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...members.map((m) {
                final canKick = isAdmin && m.user.uid != currentUid;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: UserAvatar(
                    initials: m.user.initials,
                    photoUrl: m.user.photoUrl,
                    radius: 20,
                  ),
                  title: Text(
                    m.user.fullName,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${m.user.email} · ${m.membership.role.label}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  trailing: canKick
                      ? IconButton(
                          tooltip: 'Keluarkan dari grup',
                          icon: Icon(
                            Icons.person_remove_outlined,
                            color: ctx.colors.statusRejected,
                            size: 20,
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _confirmRemoveMember(
                              context,
                              group: group,
                              targetMember: m,
                              requesterUid: currentUid,
                            );
                          },
                        )
                      : null,
                );
              }),
              if (isAdmin) ...[
                const Divider(height: 24),
                const Text(
                  'Tambah Anggota via Email Terdaftar',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Form(
                        key: formKey,
                        child: TextFormField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          validator: validateEmail,
                          decoration: const InputDecoration(
                            hintText: 'email.teman@gmail.com',
                            isDense: true,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        final email = emailCtrl.text.trim();
                        final groupRepo = context.read<GroupRepository>();
                        Navigator.pop(ctx);
                        try {
                          final addedUser =
                              await groupRepo.addMemberByEmail(
                            groupId: group.groupId,
                            requesterUid: currentUid,
                            email: email,
                          );
                          if (context.mounted) {
                            AppHaptics.light();
                            AppFeedback.showSnackBar(
                              context,
                              '${addedUser.fullName} ditambahkan ke grup.',
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            AppFeedback.showSnackBar(
                              context,
                              AppAuthException.friendlyMessage(
                                e,
                                fallback:
                                    'Gagal menambahkan anggota. Coba lagi sebentar ya.',
                              ),
                              isError: true,
                            );
                          }
                        }
                      },
                      child: const Text('Tambah'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _confirmRemoveMember(
    BuildContext context, {
    required GroupModel group,
    required GroupMemberProfile targetMember,
    required String requesterUid,
  }) {
    final groupRepo = context.read<GroupRepository>();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluarkan Anggota?'),
        content: Text(
          'Keluarkan ${targetMember.user.fullName} dari grup "${group.groupName}"?',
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
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await groupRepo.removeMemberFromGroup(
                  groupId: group.groupId,
                  requesterUid: requesterUid,
                  targetUserUid: targetMember.user.uid,
                );
                if (context.mounted) {
                  AppFeedback.showSnackBar(
                    context,
                    '${targetMember.user.fullName} dikeluarkan dari grup.',
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  AppFeedback.showSnackBar(
                    context,
                    AppAuthException.friendlyMessage(
                      e,
                      fallback:
                          'Gagal mengeluarkan anggota. Coba lagi sebentar ya.',
                    ),
                    isError: true,
                  );
                }
              }
            },
            child: const Text('Keluarkan'),
          ),
        ],
      ),
    );
  }

  void _showLeaveGroupConfirmation(
    BuildContext context,
    GroupModel group,
    String userUid,
  ) {
    final groupRepo = context.read<GroupRepository>();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Grup?'),
        content: Text(
          'Kamu akan keluar dari grup "${group.groupName}". Kamu tetap bisa bergabung lagi nanti dengan kode undangan.',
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
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await groupRepo.leaveGroup(
                  groupId: group.groupId,
                  userUid: userUid,
                );
                if (context.mounted) {
                  AppFeedback.showSnackBar(
                    context,
                    'Kamu sudah keluar dari "${group.groupName}".',
                    isNeutral: true,
                  );
                  context.go('/home');
                }
              } catch (e) {
                if (context.mounted) {
                  AppFeedback.showSnackBar(
                    context,
                    AppAuthException.friendlyMessage(
                      e,
                      fallback:
                          'Gagal keluar dari grup. Coba lagi sebentar ya.',
                    ),
                    isError: true,
                  );
                }
              }
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  void _showEditGroupDialog(
    BuildContext context,
    GroupModel group,
    String requesterUid,
  ) {
    final nameCtrl = TextEditingController(text: group.groupName);
    final descCtrl = TextEditingController(text: group.description);
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Info Grup'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama Grup'),
                validator: (v) {
                  if (v == null || v.trim().length < 3) {
                    return 'Nama grup minimal 3 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Deskripsi Grup'),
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
              final newDesc = descCtrl.text.trim();
              Navigator.pop(ctx);
              try {
                await context.read<GroupRepository>().updateGroupInfo(
                      groupId: group.groupId,
                      requesterUid: requesterUid,
                      newName: newName,
                      newDescription: newDesc,
                    );
                if (context.mounted) {
                  AppHaptics.light();
                  AppFeedback.showSnackBar(context, 'Info grup diperbarui.');
                }
              } catch (e) {
                if (context.mounted) {
                  AppFeedback.showSnackBar(
                    context,
                    AppAuthException.friendlyMessage(
                      e,
                      fallback:
                          'Gagal memperbarui grup. Coba lagi sebentar ya.',
                    ),
                    isError: true,
                  );
                }
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showDeleteGroupConfirmation(
    BuildContext context,
    GroupModel group,
    String requesterUid,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Grup?'),
        content: Text(
          'Semua riwayat tagihan di "${group.groupName}" akan dihapus permanen.',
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
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await context.read<GroupRepository>().deleteGroup(
                      groupId: group.groupId,
                      requesterUid: requesterUid,
                    );
                if (context.mounted) context.go('/home');
              } catch (e) {
                if (context.mounted) {
                  AppFeedback.showSnackBar(
                    context,
                    AppAuthException.friendlyMessage(
                      e,
                      fallback:
                          'Gagal menghapus grup. Coba lagi sebentar ya.',
                    ),
                    isError: true,
                  );
                }
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final CrossAxisAlignment align;

  const _StatColumn({
    required this.label,
    required this.value,
    required this.valueColor,
    this.align = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: align,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: c.mutedInk,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.money(
              fontSize: 14,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.ink : c.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? c.ink : c.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? c.canvas : c.mutedInk,
          ),
        ),
      ),
    );
  }
}

class _BillLedgerRow extends StatelessWidget {
  final BillModel bill;
  final bool isCreator;
  final VoidCallback onTap;

  const _BillLedgerRow({
    required this.bill,
    required this.isCreator,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isSettled = bill.status == BillStatus.settled;

    return AppSurfaceCard(
      padding: const EdgeInsets.all(15),
      onTap: onTap,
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
                    Text(
                      bill.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${bill.createdAt.toIndoDate()} · ${bill.participantSummaries.length} peserta${bill.currencyCode != "IDR" ? " · ${bill.currencyCode}" : ""}',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    bill.grandTotalIdr.toRupiah(),
                    style: AppTypography.money(
                      fontSize: 15,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  StatusTag(
                    label: isSettled ? 'Semua Lunas' : 'Belum Lunas',
                    backgroundColor: isSettled ? c.sageWash : c.butterWash,
                    foregroundColor: isSettled ? c.statusPaid : c.honeyAmber,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isCreator ? 'Kamu yang bayar dulu' : 'Ikut patungan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isCreator ? c.primary : c.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}
