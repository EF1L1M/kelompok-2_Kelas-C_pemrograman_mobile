import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../cubit/group_cubit.dart';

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
            'Kode undangan "$code" tidak ditemukan. Periksa kembali tautan dari temanmu.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _errorMessage == null
                ? AppSurfaceCard(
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
                          'Bergabung ke grup (${widget.inviteCode.toUpperCase()})...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                      ],
                    ),
                  )
                : AppSurfaceCard(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Gagal Gabung Grup',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _errorMessage!,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: c.mutedInk,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: () => context.go('/home'),
                          child: const Text('Kembali ke Beranda'),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
