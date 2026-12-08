import 'dart:typed_data';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/exceptions/auth_exception.dart';
import '../../../core/extensions/format_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../repositories/bill_settlement_repository.dart';
import '../../../repositories/group_repository.dart';
import '../../../repositories/open_source_api_repository.dart';
import '../../auth/cubit/auth_cubit.dart';
import '../../settings/cubit/app_settings_cubit.dart';
import '../cubit/bill_split_cubit.dart';
import '../cubit/bill_state.dart';

class CreateBillScreen extends StatefulWidget {
  final String groupId;
  final String? editBillId;

  const CreateBillScreen({
    super.key,
    required this.groupId,
    this.editBillId,
  });

  @override
  State<CreateBillScreen> createState() => _CreateBillScreenState();
}

class _CreateBillScreenState extends State<CreateBillScreen> {
  late final BillSplitCubit _splitCubit;
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _taxCtrl = TextEditingController();
  final TextEditingController _serviceCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController();
  bool _isSubmitting = false;
  bool _isPickingImage = false;
  String? _initError;
  String? _lastSyncedCurrency;
  String? _lastSyncedOcrBadge;

  static const List<String> _supportedCurrencies = [
    'IDR',
    'USD',
    'SGD',
    'EUR',
    'JPY',
    'MYR',
  ];

  @override
  void initState() {
    super.initState();
    _splitCubit = BillSplitCubit(
      apiRepository: context.read<OpenSourceApiRepository>(),
      settlementRepository: context.read<BillSettlementRepository>(),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  Future<void> _loadInitialData() async {
    if (mounted && _initError != null) {
      setState(() => _initError = null);
    }
    try {
      final currentUser = context.read<AuthCubit>().currentUser;
      if (currentUser == null) return;

      final memberProfiles = await context
          .read<GroupRepository>()
          .getGroupMembersWithProfiles(
            groupId: widget.groupId,
            requesterUid: currentUser.uid,
          );
      final members = memberProfiles.map((m) => m.user).toList();

      RichBillDetail? existing;
      if (widget.editBillId != null) {
        existing = await context
            .read<BillSettlementRepository>()
            .watchRichBillDetail(
              groupId: widget.groupId,
              billId: widget.editBillId!,
            )
            .first;
        if (existing == null) {
          throw Exception('Tagihan tidak ditemukan atau sudah dihapus.');
        }
      }

      if (!mounted) return;
      _splitCubit.initializeDraft(
        members: members,
        existingBill: existing,
      );
      _syncControllersFromState(_splitCubit.state);

      // Terapkan mata uang bawaan dari Pengaturan saat membuat tagihan baru
      if (existing == null && mounted) {
        final defaultCurrency =
            context.read<AppSettingsCubit>().state.defaultCurrency;
        if (defaultCurrency != 'IDR') {
          await _splitCubit.changeCurrencyAndFetchRate(defaultCurrency);
        }
        // Pulihkan foto jika Android sempat menutup Activity saat kamera terbuka
        await _recoverLostAndroidImage();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initError =
            'Gagal memuat data grup atau tagihan. Periksa koneksimu lalu coba lagi.';
      });
    }
  }

  void _syncControllersFromState(BillState state) {
    if (state is BillLoaded) {
      _lastSyncedCurrency = state.currencyCode;
      _lastSyncedOcrBadge = state.ocrIsolateBadge;
      _titleCtrl.text = state.title;
      _taxCtrl.text = state.taxOrigin.toStringAsFixed(
        state.currencyCode == 'IDR' ? 0 : 2,
      );
      _serviceCtrl.text = state.serviceOrigin.toStringAsFixed(
        state.currencyCode == 'IDR' ? 0 : 2,
      );
      _discountCtrl.text = state.discountOrigin.toStringAsFixed(
        state.currencyCode == 'IDR' ? 0 : 2,
      );
    }
  }

  @override
  void dispose() {
    _splitCubit.close();
    _titleCtrl.dispose();
    _taxCtrl.dispose();
    _serviceCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  Future<bool> _confirmDiscardIfNeeded(
    BuildContext context,
    BillState state,
  ) async {
    if (_isSubmitting) return false;
    if (state is! BillLoaded || !state.hasDraftChanges) return true;
    final c = context.colors;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar tanpa menyimpan?'),
        content: Text(
          widget.editBillId != null
              ? 'Perubahan pada tagihan ini belum disimpan dan akan dibatalkan.'
              : 'Draft tagihan (${state.items.length} item) belum disimpan dan akan hilang jika kamu keluar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Lanjut Edit'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: c.statusRejected,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  Future<void> _handleExit(BuildContext context, BillState state) async {
    final canLeave = await _confirmDiscardIfNeeded(context, state);
    if (!canLeave || !context.mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/groups/${widget.groupId}');
    }
  }

  Future<void> _submitDraft(
    BuildContext context,
    String creatorUid,
  ) async {
    setState(() => _isSubmitting = true);
    try {
      final saved = await _splitCubit.submitBill(
        groupId: widget.groupId,
        creatorUid: creatorUid,
        existingBillId: widget.editBillId,
      );
      if (saved != null && context.mounted) {
        AppHaptics.medium();
        AppFeedback.showSnackBar(
          context,
          'Tagihan "${saved.title}" berhasil disimpan.',
        );
        context.pushReplacement(
          '/groups/${widget.groupId}/bills/${saved.billId}',
        );
        return;
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.showSnackBar(
          context,
          AppAuthException.friendlyMessage(
            e,
            fallback:
                'Gagal menyimpan tagihan. Periksa koneksimu lalu coba lagi ya.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _buildSubmitButton(
    BuildContext context,
    BillLoaded state,
    String creatorUid, {
    bool compactLabel = false,
  }) {
    final bool hasTitle = state.title.trim().isNotEmpty;
    final bool canSubmit = hasTitle &&
        state.allItemsAssigned &&
        state.grandTotalIdr > 0 &&
        !_isSubmitting;
    final String label = _isSubmitting
        ? 'Menyimpan...'
        : !hasTitle
            ? (compactLabel
                ? 'Isi Judul Dulu'
                : 'Isi Nama Tempat / Acara Dulu')
            : state.items.isEmpty
                ? (compactLabel
                    ? 'Tambah Item Dulu'
                    : 'Tambahkan Item Terlebih Dahulu')
                : !state.allItemsAssigned
                    ? (compactLabel
                        ? 'Pilih Anggota (${state.unassignedItemCount})'
                        : 'Pilih Anggota di Setiap Item Dulu')
                    : state.grandTotalIdr <= 0
                        ? 'Total Harus > Rp 0'
                        : (compactLabel
                            ? 'Simpan & Bagikan'
                            : 'Simpan & Bagikan (${state.grandTotalIdr.toRupiah()})');

    return ElevatedButton.icon(
      onPressed: canSubmit ? () => _submitDraft(context, creatorUid) : null,
      icon: _isSubmitting
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.check_circle_outline_rounded, size: 19),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildMobileStickyBottomBar(
    BuildContext context,
    BillLoaded state,
    String creatorUid,
  ) {
    final c = context.colors;
    final bool isComplete = state.allItemsAssigned && state.grandTotalIdr > 0;
    final String badgeText = state.items.isEmpty
        ? 'Belum ada item'
        : isComplete
            ? 'Selisih Rp 0'
            : '${state.unassignedItemCount} item belum dipilih';

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Tagihan (${state.items.length} item)',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: c.mutedInk,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          state.grandTotalIdr.toRupiah(),
                          style: AppTypography.money(
                            fontSize: 18,
                            color: c.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusTag(
                    label: badgeText,
                    backgroundColor: isComplete ? c.sageWash : c.butterWash,
                    foregroundColor: isComplete ? c.statusPaid : c.honeyAmber,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: _buildSubmitButton(
                  context,
                  state,
                  creatorUid,
                  compactLabel: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthCubit>().currentUser;
    if (currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return BlocProvider.value(
      value: _splitCubit,
      child: BlocConsumer<BillSplitCubit, BillState>(
        listener: (context, state) {
          if (state is BillLoaded &&
              (_titleCtrl.text != state.title ||
                  _lastSyncedCurrency != state.currencyCode ||
                  _lastSyncedOcrBadge != state.ocrIsolateBadge)) {
            _syncControllersFromState(state);
          } else if (state is BillError) {
            AppFeedback.showSnackBar(
              context,
              state.errorMessage,
              isError: true,
            );
          }
        },
        builder: (context, state) {
          final c = context.colors;
          final isDesktop = ResponsiveLayout.isDesktop(context);
          final bool blockPop =
              !_isSubmitting && state is BillLoaded && state.hasDraftChanges;
          return PopScope(
            canPop: !blockPop,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) {
                _handleExit(context, state);
              }
            },
            child: Scaffold(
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
                  onPressed: () => _handleExit(context, state),
                ),
                title: Text(
                  widget.editBillId != null ? 'Edit Tagihan' : 'Catat Tagihan',
                ),
              ),
              bottomNavigationBar: (!isDesktop && state is BillLoaded && _initError == null)
                  ? _buildMobileStickyBottomBar(
                      context,
                      state,
                      currentUser.uid,
                    )
                  : null,
              body: _initError != null
                  ? Center(
                      child: EmptyStateView(
                        icon: Icons.error_outline_rounded,
                        title: 'Gagal memuat data',
                        subtitle: _initError!,
                        action: ElevatedButton(
                          onPressed: _loadInitialData,
                          child: const Text('Coba Lagi'),
                        ),
                      ),
                    )
                  : switch (state) {
                      BillInitial() => const Padding(
                          padding: EdgeInsets.all(18),
                          child: SkeletonCardList(count: 4, cardHeight: 96),
                        ),
                      BillLoading(:final loadingStep) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: AppSurfaceCard(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: c.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    loadingStep,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14.5,
                                      color: c.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      BillError(:final errorMessage) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(errorMessage),
                          ),
                        ),
                      BillLoaded() => _buildLoadedContent(
                          context,
                          state,
                          currentUser.uid,
                        ),
                    },
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoadedContent(
    BuildContext context,
    BillLoaded state,
    String creatorUid,
  ) {
    final bool isDesktop = ResponsiveLayout.isDesktop(context);

    if (isDesktop) {
      final hPad = ResponsiveLayout.horizontalPadding(context);
      return Padding(
        padding: EdgeInsets.fromLTRB(hPad, 22, hPad, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kolom Kiri: Form editor utama (full width)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 48),
                children: [
                  _buildOcrRibbon(context, state),
                  const SizedBox(height: 22),
                  _buildHeaderAndCurrencySection(context, state),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Divider(),
                  ),
                  _buildInteractiveItemsSection(context, state),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Divider(),
                  ),
                  _buildChargesSection(context, state),
                ],
              ),
            ),
            const SizedBox(width: 28),
            // Kolom Kanan Sticky: Pratinjau Pembagian Live + Tombol Simpan
            SizedBox(
              width: 380,
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildScallopedSplitSummary(context, state, creatorUid),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: _buildSubmitButton(context, state, creatorUid),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Layout Android / Mobile asli (dengan Sticky Bottom Action Bar)
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
      children: [
        _buildOcrRibbon(context, state),
        const SizedBox(height: 22),
        _buildHeaderAndCurrencySection(context, state),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Divider(),
        ),
        _buildInteractiveItemsSection(context, state),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Divider(),
        ),
        _buildChargesSection(context, state),
        const SizedBox(height: 24),
        _buildScallopedSplitSummary(context, state, creatorUid),
      ],
    );
  }

  Widget _buildOcrRibbon(BuildContext context, BillLoaded state) {
    final c = context.colors;
    return AppSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.sageWash,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: ScannerIcon(
                  size: 20,
                  color: c.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pindai Struk',
                      style: TextStyle(
                        color: c.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Foto struk untuk mengisi item, pajak, dan kurs otomatis.',
                      style: TextStyle(
                        color: c.mutedInk,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (state.ocrIsolateBadge != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.sageWash,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  if (state.scannedReceiptBytes != null) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _showReceiptPhotoDialog(
                        context,
                        state.scannedReceiptBytes!,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          state.scannedReceiptBytes!,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ] else ...[
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: c.primary,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      state.ocrIsolateBadge!,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (state.scannedReceiptBytes != null) ...[
                    const SizedBox(width: 6),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _showReceiptPhotoDialog(
                        context,
                        state.scannedReceiptBytes!,
                      ),
                      icon: const Icon(Icons.zoom_in_rounded, size: 16),
                      label: const Text(
                        'Lihat Foto',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isPickingImage
                      ? null
                      : () {
                          AppHaptics.selection();
                          _captureAndScanReceipt(ImageSource.camera);
                        },
                  icon: const Icon(Icons.photo_camera_rounded, size: 18),
                  label: const Text(kIsWeb ? 'Kamera / Foto' : 'Ambil Foto'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isPickingImage
                      ? null
                      : () {
                          AppHaptics.selection();
                          _captureAndScanReceipt(ImageSource.gallery);
                        },
                  icon: const Icon(Icons.photo_library_rounded, size: 18),
                  label: const Text('Dari Galeri'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _isPickingImage
                  ? null
                  : () {
                      AppHaptics.selection();
                      _showDemoReceiptsSheet(context);
                    },
              icon: const Icon(Icons.receipt_long_outlined, size: 15),
              label: const Text(
                'Coba Contoh Struk (Demo)',
                style: TextStyle(fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Dialog pratinjau foto struk yang baru dipindai dengan dukungan zoom/geser
  /// agar pengguna mudah mencocokkan angka hasil OCR dengan struk asli.
  void _showReceiptPhotoDialog(BuildContext context, Uint8List imageBytes) {
    final c = context.colors;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: c.surface,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 19, color: c.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Foto Struk Asli',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: c.ink,
                            ),
                          ),
                          Text(
                            'Cubit atau scroll untuk memperbesar angka.',
                            style: TextStyle(fontSize: 11.5, color: c.mutedInk),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: c.border),
              Flexible(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(18),
                  ),
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 5.0,
                    child: Image.memory(
                      imageBytes,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || preset == null) return;
    await _splitCubit.loadDemoReceipt(preset);
  }

  /// Bottom sheet khusus contoh struk (demo) tanpa menghalangi gestur klik
  /// kamera/galeri di browser Web.
  Future<void> _showDemoReceiptsSheet(BuildContext context) async {
    final ReceiptPresetType? preset =
        await showModalBottomSheet<ReceiptPresetType>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final c = ctx.colors;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.border,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Contoh Struk (Demo)',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Data contoh siap pakai untuk mencoba pembagian tanpa struk fisik.',
                  style: TextStyle(fontSize: 12.5, color: c.mutedInk),
                ),
                const SizedBox(height: 10),
                ...ReceiptPresetType.values.map(
                  (preset) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c.surfaceSubtle,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.receipt_long_outlined,
                        size: 19,
                        color: c.ink,
                      ),
                    ),
                    title: Text(
                      preset.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: const Text(
                      'Isi otomatis item, pajak, dan layanan',
                      style: TextStyle(fontSize: 12),
                    ),
                    onTap: () => Navigator.pop(ctx, preset),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || preset == null) return;
    await _splitCubit.loadDemoReceipt(preset);
  }

  /// Memulihkan foto yang sempat tertunda bila OS Android menutup Activity
  /// aplikasi saat kamera/galeri dibuka pada perangkat ber-RAM terbatas.
  Future<void> _recoverLostAndroidImage() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final LostDataResponse response = await _imagePicker.retrieveLostData();
      if (response.isEmpty || !mounted) return;
      final XFile? file = response.file;
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted || bytes.isEmpty) return;
      final allowAi =
          context.read<AppSettingsCubit>().state.enableAiReceiptScan;
      await _splitCubit.scanReceiptImage(bytes, allowAi: allowAi);
    } catch (e) {
      debugPrint('retrieveLostData error: $e');
    }
  }

  /// Ambil foto struk langsung dari klik pengguna (tanpa delay modal animasi),
  /// lalu jalankan AI / OCR sesuai preferensi Pengaturan.
  Future<void> _captureAndScanReceipt(ImageSource source) async {
    if (_isPickingImage) return;
    setState(() => _isPickingImage = true);
    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: source,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 90,
      );
      if (photo == null || !mounted) return;

      final Uint8List bytes = await photo.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        AppFeedback.showSnackBar(
          context,
          'Foto yang dipilih kosong. Coba ambil ulang atau pilih foto lain.',
          isError: true,
        );
        return;
      }
      final allowAi = context.read<AppSettingsCubit>().state.enableAiReceiptScan;
      await _splitCubit.scanReceiptImage(bytes, allowAi: allowAi);
    } on PlatformException catch (e) {
      debugPrint('image_picker PlatformException(${e.code}): ${e.message}');
      if (!mounted) return;
      final label = source == ImageSource.camera ? 'kamera' : 'galeri';
      final String msg = switch (e.code) {
        'camera_access_denied' =>
          'Izin kamera ditolak. Aktifkan izin Kamera di Pengaturan HP lalu coba lagi.',
        'photo_access_denied' =>
          'Izin akses foto/galeri ditolak. Aktifkan izin di Pengaturan HP lalu coba lagi.',
        'no_available_camera' =>
          'Kamera tidak ditemukan di perangkat ini. Gunakan tombol "Dari Galeri".',
        'already_active' =>
          'Pemilih foto masih terbuka. Tunggu sebentar lalu coba lagi.',
        _ =>
          'Tidak bisa membuka $label (${e.code}). Pastikan izin akses sudah diberikan.',
      };
      AppFeedback.showSnackBar(context, msg, isError: true);
    } catch (e) {
      debugPrint('captureAndScanReceipt error: $e');
      if (!mounted) return;
      final label = source == ImageSource.camera ? 'kamera' : 'galeri';
      AppFeedback.showSnackBar(
        context,
        AppAuthException.friendlyMessage(
          e,
          fallback:
              'Tidak bisa membuka $label. Pastikan izin akses sudah diberikan ya.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Widget _buildHeaderAndCurrencySection(
    BuildContext context,
    BillLoaded state,
  ) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Judul & Mata Uang',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 17,
            letterSpacing: -0.3,
            color: c.ink,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _titleCtrl,
          onChanged: (v) => _splitCubit.updateHeaderAndCharges(title: v),
          decoration: const InputDecoration(
            labelText: 'Nama Tempat / Acara',
            prefixIcon: Icon(Icons.storefront_outlined),
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _supportedCurrencies.map((code) {
              final selected = state.currencyCode == code;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => _splitCubit.changeCurrencyAndFetchRate(code),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? c.ink : c.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? c.ink : c.border,
                      ),
                    ),
                    child: Text(
                      code,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: selected ? c.canvas : c.ink,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        if (state.currencyCode != 'IDR') ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.skyWash,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.currency_exchange_rounded,
                  color: context.isDark
                      ? const Color(0xFF7CC4F8)
                      : const Color(0xFF1F638C),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1 ${state.currencyCode} = ${state.exchangeRate.toRupiah()} (${state.rateDate.toIndoDate()})',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: c.ink,
                        ),
                      ),
                      Text(
                        state.rateSourceInfo,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: c.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => _showManualRateDialog(context, state),
                  child: const Text('Edit'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildInteractiveItemsSection(BuildContext context, BillLoaded state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Siapa Pesan Apa?',
          subtitle: 'Ketuk nama teman pada tiap item.',
          trailing: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (state.items.isNotEmpty && !state.allItemsSplitEqually)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () {
                    AppHaptics.selection();
                    _splitCubit.selectAllMembersForAllItems();
                    AppFeedback.showSnackBar(
                      context,
                      'Semua item dibagi rata ke seluruh anggota.',
                      isNeutral: true,
                    );
                  },
                  icon: const Icon(Icons.done_all_rounded, size: 16),
                  label: const Text('Bagi Rata'),
                ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () {
                  AppHaptics.selection();
                  _showAddOrEditItemDialog(context, state);
                },
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Tambah Item'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (state.items.isEmpty)
          AppSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            child: EmptyStateView(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada item',
              subtitle:
                  'Tambahkan item manual atau ketuk "Pindai Struk" di atas untuk mengisi otomatis.',
              action: ElevatedButton.icon(
                onPressed: () => _showAddOrEditItemDialog(context, state),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah Item Pertama'),
              ),
            ),
          )
        else
          ...List.generate(state.items.length, (idx) {
            final item = state.items[idx];
            final itemIdr = item.totalIdr(state.exchangeRate);
            final perPersonIdr = item.assignedMemberUids.isEmpty
                ? 0.0
                : itemIdr / item.assignedMemberUids.length;
            final allSelected =
                item.assignedMemberUids.length == state.groupMembers.length;
            final isUnassigned = item.assignedMemberUids.isEmpty;

            final c = context.colors;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppSurfaceCard(
                padding: const EdgeInsets.all(14),
                color: isUnassigned ? c.apricotWash : c.surface,
                borderColor: isUnassigned
                    ? c.statusRejected.withValues(alpha: 0.5)
                    : c.border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item.qty}× ${item.name}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: c.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                state.currencyCode == 'IDR'
                                    ? '@ ${item.unitPriceOrigin.toRupiah()} = ${itemIdr.toRupiah()}'
                                    : '${item.totalOrigin.toCurrency(state.currencyCode)} → ${itemIdr.toRupiah()}',
                                style: AppTypography.money(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: c.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!allSelected)
                          TextButton(
                            onPressed: () {
                              AppHaptics.selection();
                              _splitCubit.selectAllMembersForItem(item.id);
                            },
                            child: const Text(
                              'Semua',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        IconButton(
                          tooltip: 'Edit Item',
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _showAddOrEditItemDialog(
                            context,
                            state,
                            existingItem: item,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Hapus Item',
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: c.statusRejected,
                          ),
                          onPressed: () {
                            AppHaptics.light();
                            final removedItem = item;
                            final removedIndex = idx;
                            _splitCubit.removeDraftItem(item.id);
                            AppFeedback.showSnackBar(
                              context,
                              'Item "${removedItem.name}" dihapus.',
                              isNeutral: true,
                              duration: const Duration(seconds: 4),
                              actionLabel: 'Urungkan',
                              onAction: () {
                                _splitCubit.restoreDraftItem(
                                  removedItem,
                                  atIndex: removedIndex,
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: state.groupMembers.map((member) {
                        final isChecked =
                            item.assignedMemberUids.contains(member.uid);
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            AppHaptics.selection();
                            _splitCubit.toggleMemberOnItem(
                              itemId: item.id,
                              memberUid: member.uid,
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isChecked ? c.sageWash : c.canvas,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isChecked ? c.primary : c.border,
                                width: isChecked ? 1.2 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isChecked
                                      ? Icons.check_rounded
                                      : Icons.add_rounded,
                                  size: 13,
                                  color: isChecked ? c.primary : c.mutedInk,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${member.fullName.split(' ').first} · ${isChecked ? perPersonIdr.toRupiah() : "Rp 0"}',
                                  style: AppTypography.money(
                                    fontSize: 11.5,
                                    fontWeight: isChecked
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: isChecked ? c.primary : c.mutedInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    if (isUnassigned)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Pilih minimal 1 orang untuk item ini.',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.statusRejected,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildChargesSection(BuildContext context, BillLoaded state) {
    final c = context.colors;
    final suffix = state.currencyCode;
    final subtotalOrigin = state.items.fold<double>(
      0.0,
      (acc, item) => acc + item.totalOrigin,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pajak, Layanan & Diskon ($suffix)',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 17,
            letterSpacing: -0.3,
            color: c.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Otomatis dibagi proporsional mengikuti porsi pesanan tiap orang.',
          style: TextStyle(fontSize: 12.5, color: c.mutedInk),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              backgroundColor: c.surface,
              side: BorderSide(color: c.border),
              label: Text(
                'PB1 10%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              onPressed: () {
                final val = state.currencyCode == 'IDR'
                    ? (subtotalOrigin * 0.10).roundToDouble()
                    : double.parse((subtotalOrigin * 0.10).toStringAsFixed(2));
                _taxCtrl.text = val.toStringAsFixed(
                  state.currencyCode == 'IDR' ? 0 : 2,
                );
                _splitCubit.updateHeaderAndCharges(taxOrigin: val);
              },
            ),
            ActionChip(
              backgroundColor: c.surface,
              side: BorderSide(color: c.border),
              label: Text(
                'PPN 11%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              onPressed: () {
                AppHaptics.selection();
                final val = state.currencyCode == 'IDR'
                    ? (subtotalOrigin * 0.11).roundToDouble()
                    : double.parse((subtotalOrigin * 0.11).toStringAsFixed(2));
                _taxCtrl.text = val.toStringAsFixed(
                  state.currencyCode == 'IDR' ? 0 : 2,
                );
                _splitCubit.updateHeaderAndCharges(taxOrigin: val);
              },
            ),
            ActionChip(
              backgroundColor: c.surface,
              side: BorderSide(color: c.border),
              label: Text(
                'Layanan 5%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              onPressed: () {
                final val = state.currencyCode == 'IDR'
                    ? (subtotalOrigin * 0.05).roundToDouble()
                    : double.parse((subtotalOrigin * 0.05).toStringAsFixed(2));
                _serviceCtrl.text = val.toStringAsFixed(
                  state.currencyCode == 'IDR' ? 0 : 2,
                );
                _splitCubit.updateHeaderAndCharges(serviceOrigin: val);
              },
            ),
            ActionChip(
              backgroundColor: c.surfaceSubtle,
              side: BorderSide(color: c.border),
              label: Text(
                'Nolkan',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.mutedInk,
                ),
              ),
              onPressed: () {
                _taxCtrl.text = '0';
                _serviceCtrl.text = '0';
                _discountCtrl.text = '0';
                _splitCubit.updateHeaderAndCharges(
                  taxOrigin: 0,
                  serviceOrigin: 0,
                  discountOrigin: 0,
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _taxCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Pajak ($suffix)'),
                onChanged: (v) => _splitCubit.updateHeaderAndCharges(
                  taxOrigin: double.tryParse(v.trim().replaceAll(',', '.')) ?? 0,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _serviceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Layanan ($suffix)'),
                onChanged: (v) => _splitCubit.updateHeaderAndCharges(
                  serviceOrigin:
                      double.tryParse(v.trim().replaceAll(',', '.')) ?? 0,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _discountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Diskon ($suffix)'),
                onChanged: (v) => _splitCubit.updateHeaderAndCharges(
                  discountOrigin:
                      double.tryParse(v.trim().replaceAll(',', '.')) ?? 0,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Ringkasan pembagian bergaya editorial bersih
  Widget _buildScallopedSplitSummary(
    BuildContext context,
    BillLoaded state,
    String creatorUid,
  ) {
    final c = context.colors;
    return AppSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pratinjau Pembagian',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                    color: c.ink,
                  ),
                ),
              ),
              if (state.allItemsAssigned && state.grandTotalIdr > 0)
                StatusTag(
                  label: 'Selisih Rp 0',
                  backgroundColor: c.sageWash,
                  foregroundColor: c.statusPaid,
                )
              else
                StatusTag(
                  label: 'Belum Lengkap',
                  backgroundColor: c.butterWash,
                  foregroundColor: c.honeyAmber,
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: DashedDivider(),
          ),
          ...state.computedSplits.map((split) {
            final isCreator = split.user.uid == creatorUid;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UserAvatar(
                    initials: split.user.initials,
                    photoUrl: split.user.photoUrl,
                    radius: 16,
                    fontSize: 11,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${split.user.fullName}${isCreator ? " · Yang Bayar Dulu" : ""}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: c.ink,
                          ),
                        ),
                        Text(
                          _formatSplitBreakdown(split),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: c.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    split.totalDueIdr.toRupiah(),
                    style: AppTypography.money(
                      fontSize: 14.5,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            );
          }),
          const DashedDivider(),
          const SizedBox(height: 12),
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
                state.grandTotalIdr.toRupiah(),
                style: AppTypography.money(
                  fontSize: 19,
                  color: c.ink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatSplitBreakdown(ComputedParticipantSplit split) {
    final parts = <String>['Item ${split.itemsSubtotalIdr.toRupiah()}'];
    if (split.taxShareIdr > 0) {
      parts.add('+Pajak ${split.taxShareIdr.toRupiah()}');
    }
    if (split.serviceShareIdr > 0) {
      parts.add('+Layanan ${split.serviceShareIdr.toRupiah()}');
    }
    if (split.discountShareIdr > 0) {
      parts.add('-Diskon ${split.discountShareIdr.toRupiah()}');
    }
    return parts.join(' · ');
  }

  void _showManualRateDialog(BuildContext context, BillLoaded state) {
    final formKey = GlobalKey<FormState>();
    final ctrl = TextEditingController(
      text: state.exchangeRate.toStringAsFixed(0),
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Atur Kurs Manual (${state.currencyCode} ke IDR)'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Harga 1 ${state.currencyCode} dalam Rupiah',
            ),
            validator: (v) {
              final parsed =
                  double.tryParse((v ?? '').trim().replaceAll(',', '.'));
              if (parsed == null || parsed <= 0) {
                return 'Masukkan nilai kurs lebih dari 0.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final parsed =
                  double.parse(ctrl.text.trim().replaceAll(',', '.'));
              _splitCubit.updateManualExchangeRate(parsed);
              Navigator.pop(ctx);
            },
            child: const Text('Simpan Kurs'),
          ),
        ],
      ),
    );
  }

  void _showAddOrEditItemDialog(
    BuildContext context,
    BillLoaded state, {
    DraftBillItem? existingItem,
  }) {
    final nameCtrl = TextEditingController(text: existingItem?.name ?? '');
    final qtyCtrl = TextEditingController(
      text: (existingItem?.qty ?? 1).toString(),
    );
    final priceCtrl = TextEditingController(
      text: existingItem != null
          ? existingItem.unitPriceOrigin.toStringAsFixed(
              state.currencyCode == 'IDR' ? 0 : 2,
            )
          : '',
    );

    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final c = ctx.colors;
          int currentQty() => int.tryParse(qtyCtrl.text.trim()) ?? 1;

          void stepQty(int delta) {
            final next = (currentQty() + delta).clamp(1, 999);
            qtyCtrl.text = '$next';
            setDialogState(() {});
          }

          bool saveItem({required bool closeAfter}) {
            if (!(formKey.currentState?.validate() ?? false)) return false;
            final name = nameCtrl.text.trim();
            final qty = int.parse(qtyCtrl.text.trim());
            final price = double.parse(
              priceCtrl.text.trim().replaceAll(',', '.'),
            );
            if (existingItem == null) {
              _splitCubit.addDraftItem(
                name: name,
                qty: qty,
                unitPriceOrigin: price,
              );
            } else {
              _splitCubit.updateDraftItem(
                itemId: existingItem.id,
                name: name,
                qty: qty,
                unitPriceOrigin: price,
              );
            }
            AppHaptics.selection();
            if (closeAfter) {
              Navigator.pop(ctx);
            } else {
              nameCtrl.clear();
              qtyCtrl.text = '1';
              priceCtrl.clear();
              setDialogState(() {});
              AppFeedback.showSnackBar(
                context,
                'Item "$name" ditambahkan.',
              );
            }
            return true;
          }

          return AlertDialog(
            title: Text(existingItem == null ? 'Tambah Item' : 'Edit Item'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    autofocus: existingItem == null,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Nama Item'),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Nama item wajib diisi.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        tooltip: 'Kurangi jumlah',
                        style: IconButton.styleFrom(
                          backgroundColor: c.surfaceSubtle,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: currentQty() > 1 ? () => stepQty(-1) : null,
                        icon: const Icon(Icons.remove_rounded, size: 18),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: qtyCtrl,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Jumlah'),
                          onChanged: (_) => setDialogState(() {}),
                          validator: (v) {
                            final parsed = int.tryParse((v ?? '').trim());
                            if (parsed == null || parsed <= 0) {
                              return 'Minimal 1.';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Tambah jumlah',
                        style: IconButton.styleFrom(
                          backgroundColor: c.surfaceSubtle,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => stepQty(1),
                        icon: const Icon(Icons.add_rounded, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Harga Satuan (${state.currencyCode})',
                    ),
                    onFieldSubmitted: (_) => saveItem(closeAfter: true),
                    validator: (v) {
                      final parsed = double.tryParse(
                        (v ?? '').trim().replaceAll(',', '.'),
                      );
                      if (parsed == null || parsed <= 0) {
                        return 'Harga satuan harus lebih dari 0.';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              if (existingItem == null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => saveItem(closeAfter: false),
                  child: const Text('+ Tambah Lagi'),
                ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onPressed: () => saveItem(closeAfter: true),
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }
}
