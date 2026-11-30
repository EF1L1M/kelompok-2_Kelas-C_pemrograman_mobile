import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/patungin_patterns.dart';
import '../cubit/group_cubit.dart';

// ============================================================================
// JOIN GROUP DEEP LINK SCREEN (/join/:inviteCode)
// Memungkinkan teman langsung bergabung ke grup lewat tautan seperti:
//   https://bagitigakan.web.app/join/BALI26
// tanpa harus menyalin-tempel kode 6 huruf secara manual.
// ============================================================================

class JoinGroupLinkScreen extends StatefulWidget {
  final String inviteCode;

  const JoinGroupLinkScreen({
    super.key,
    required this.inviteCode,
  });

  @override
  State<JoinGroupLinkScreen> createState() => _JoinGroupLinkScreenState();
}

class _JoinGroupLinkScreenState extends State<JoinGroupLinkScreen> {
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _attemptJoin());
  }

  Future<void> _attemptJoin() async {
    final code = widget.inviteCode.trim().toUpperCase();
    if (code.length < 5) {
      setState(() => _errorMessage = 'Kode undangan "$code" tidak valid.');
      return;
    }

    final cubit = context.read<GroupCubit>();
    final joined = await cubit.joinGroupByCode(code);
    if (!mounted) return;

    if (joined != null) {
      context.go('/groups/${joined.groupId}');
    } else {
      setState(() {
        _errorMessage = cubit.state.feedbackMessage ??
            'Kode undangan "$code" tidak ditemukan. Cek lagi tautan dari temanmu ya.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.warmCream,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: _errorMessage == null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const OrganicPebbleBadge(
                        size: 82,
                        color: AppTheme.sageWash,
                        child: SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(strokeWidth: 2.8),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Bergabung ke grup (${widget.inviteCode.toUpperCase()})...',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.darkSlate,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: OrganicPebbleBadge(
                          size: 80,
                          color: AppTheme.apricotWash,
                          child: Icon(
                            Icons.confirmation_num_outlined,
                            size: 36,
                            color: AppTheme.statusRejected,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Gagal Gabung Grup',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.darkSlate,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.mutedInk,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 22),
                      ElevatedButton.icon(
                        onPressed: () => context.go('/home'),
                        icon: const Icon(Icons.home_rounded),
                        label: const Text('Kembali ke Beranda'),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
