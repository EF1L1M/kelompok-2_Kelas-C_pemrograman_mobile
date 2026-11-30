import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/patungin_patterns.dart';

// ============================================================================
// CODE SHOWCASE & TRACEABILITY SCREEN (BUKTI DEMO / RESPONSI 6 SYARAT MINIMUM)
// Memudahkan Anggota 1, Anggota 2, dan Anggota 3 menunjukkan lokasi file dan
// cuplikan kode aktual (Firebase Auth + Cloud Firestore) saat sesi responsi
// di depan dosen pengampu (BO-05 & Tabel 1.3).
// ============================================================================

class CodeShowcaseScreen extends StatelessWidget {
  const CodeShowcaseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.warmCream,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: OrganicWaveHeader(
              waveDepth: 26,
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.of(context).padding.top + 8,
                16,
                38,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Kembali',
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AppTheme.warmCream,
                        ),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 4),
                      const BagiTigaKanLogo(size: 28, showSubtleBorder: true),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Bukti Kode & 6 Syarat Minimum',
                          style: TextStyle(
                            color: AppTheme.warmCream,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 12, right: 8),
                    child: Text(
                      'Ringkasan keterlacakan kode aktual BagiTigaKan (Firebase Auth, Cloud Firestore, Isolate, StreamTransformer & RBAC 2 Lapis) untuk sesi demo & responsi.',
                      style: TextStyle(
                        color: AppTheme.warmCream.withValues(alpha: 0.88),
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
            sliver: SliverList.list(
              children: const [
                _ShowcaseSectionCard(
                  memberBadge:
                      'Anggota 1 · Muh. Tsaqif Ausaf (Lead Auth, RBAC & Grup)',
                  title: '1. Sealed AuthState, Mixin Validasi, Auth Guard & Firestore Rules',
                  filePath:
                      'lib/core/router/app_router.dart · firestore.rules · lib/core/utils/form_validator_mixin.dart',
                  codeSnippet: '''
// 1. Sealed Class AuthState & Dart 3 Pattern Matching
sealed class AuthState { const AuthState(); }
final class AuthAuthenticated extends AuthState { final AppUser user; ... }

// 2. Mixin Validasi Formulir & Custom AuthException (Bahasa Indonesia)
mixin FormValidatorMixin {
  String? validateEmail(String? value) { ... }
}

// 3. Firestore Security Rules RBAC Lapis ke-2 (firestore.rules)
match /groups/{gid} {
  allow read: if isAuthenticated() &&
      (request.auth.uid in resource.data.member_uids || isMember(gid));
  match /bills/{bid}/participants/{debtorUid} {
    // Member: hanya unpaid/rejected -> pending; Creator: pending -> paid/rejected
  }
}''',
                ),
                SizedBox(height: 14),
                _ShowcaseSectionCard(
                  memberBadge:
                      'Anggota 2 · Zaky Ahmad Ghufran (API, OCR & Split Engine)',
                  title:
                      '2. Generics ApiResponse<T>, Extension Rupiah, Isolate.run & Split Rp 0',
                  filePath:
                      'lib/core/utils/isolate_workers.dart · lib/core/extensions/format_extensions.dart · lib/features/split_bill/cubit/bill_split_cubit.dart',
                  codeSnippet: '''
// 1. Extension CurrencyFormatter on num (Rp 25.000)
extension CurrencyFormatter on num {
  String toRupiah({bool withPrefix = true}) { ... }
}

// 2. Generics & Sealed Class ApiResponse<T> (Frankfurter API v2 & OCR)
sealed class ApiResponse<T> { const ApiResponse(); }
final class ApiSuccess<T> extends ApiResponse<T> { final T data; ... }

// 3. Concurrency Isolate.run (Kompresi Citra & Parsing JSON OCR)
static Future<ParsedReceiptDraft> parseOcrJsonInIsolate(...) {
  return Isolate.run(() {
    final decoded = jsonDecode(rawJsonPayload);
    ...
  });
}

// 4. Higher-Order Function (.where, .fold) & Selisih Pembulatan Rp 0 (BR-03)
final double memberSubtotal = items
    .where((item) => item.assignedMemberUids.contains(member.uid))
    .fold<double>(0.0, (sum, item) => sum + (item.totalIdr(rate) / item.assignedMemberUids.length));''',
                ),
                SizedBox(height: 14),
                _ShowcaseSectionCard(
                  memberBadge:
                      'Anggota 3 · Andika Fauzan Sunarko (Settlement, Streams & FCM)',
                  title:
                      '3. StreamTransformer, async*/yield*, Saldo Real-Time & Cloud Functions',
                  filePath:
                      'lib/repositories/bill_settlement_repository.dart · functions/index.js · lib/core/services/notification_service.dart',
                  codeSnippet: '''
// 1. StreamTransformer & Generator async* / yield* (Cloud Firestore Live)
Stream<List<BillModel>> watchGroupBills(String groupId) async* {
  yield* _groupsCol.doc(groupId).collection('bills')
      .snapshots()
      .map((snap) => snap.docs.map((d) => BillModel.fromMap(d.data(), docId: d.id)).toList())
      .transform(_billSortTransformer);
}

// 2. Saldo Bersih Lintas Grup dari participantSummaries (.where, .expand, .fold)
final double youOwe = relevantBills
    .where((b) => b.creatorUid != userUid)
    .expand((b) => b.participantSummaries.values)
    .where((p) => p.debtorUid == userUid && p.paymentStatus != PaymentStatus.paid)
    .fold<double>(0.0, (acc, p) => acc + p.totalDueIdr);''',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcaseSectionCard extends StatelessWidget {
  final String memberBadge;
  final String title;
  final String filePath;
  final String codeSnippet;

  const _ShowcaseSectionCard({
    required this.memberBadge,
    required this.title,
    required this.filePath,
    required this.codeSnippet,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.paperWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.warmSand),
        boxShadow: [
          BoxShadow(
            color: AppTheme.darkSlate.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.sageWash,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    memberBadge,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryEmerald,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Salin Cuplikan Kode',
                icon: const Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: AppTheme.mutedInk,
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: codeSnippet));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Cuplikan kode disalin ke clipboard.'),
                      backgroundColor: AppTheme.primaryEmerald,
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w900,
              color: AppTheme.darkSlate,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'File: $filePath',
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.mutedInk,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppTheme.deepForest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SelectableText(
              codeSnippet,
              style: const TextStyle(
                color: AppTheme.warmCream,
                fontSize: 11.5,
                fontFamily: 'monospace',
                height: 1.48,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
