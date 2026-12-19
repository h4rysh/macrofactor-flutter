import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/presentation/screens/data_export_screen.dart';
import 'package:sique/presentation/screens/onboarding/onboarding_flow_screen.dart';
import 'package:sique/presentation/widgets/auth_legal_footer.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_theme.dart';
import '../scaffold_with_nav_bar.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Screen presented where users authenticate with Google or restore an encrypted backup.
class AuthGateScreen extends ConsumerStatefulWidget {
  const AuthGateScreen({super.key, this.onProceed});

  final VoidCallback? onProceed;

  @override
  ConsumerState<AuthGateScreen> createState() => _AuthGateScreenState();
}

class _AuthGateScreenState extends ConsumerState<AuthGateScreen> {
  bool _isLoading = false;

  void _proceed() {
    if (widget.onProceed != null) {
      widget.onProceed!();
      return;
    }

    final db = ref.read(databaseProvider);
    final isCompleted =
        db.getSetting('onboarding_completed', 'false').toLowerCase() == 'true';

    if (!mounted) return;
    if (isCompleted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ScaffoldWithNavBar()),
        (route) => false,
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const OnboardingFlowScreen()),
      );
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      final success =
          await ref.read(authNotifierProvider.notifier).signInWithGoogle();
      if (!mounted) return;
      if (success) {
        _proceed();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Google Sign-In was cancelled or incomplete.'),
          ),
        );
      }
    } catch (e, st) {
      developer.log(
        'Google Sign-In failed in AuthGateScreen',
        name: 'AuthGateScreen',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              'Unable to complete Google Sign-In. Please try again.'),
          backgroundColor: context.sc.cardElevated,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: context.sc.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: Navigator.of(context).canPop()
            ? IconButton(
                tooltip: 'Back',
                icon: Icon(Icons.arrow_back_ios_new_rounded,
                    color: context.sc.textPrimary, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Spacer(flex: 1),
                        // Lock / Account Badge
                        Center(
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: context.sc.accent.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    context.sc.accent.withValues(alpha: 0.35),
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.lock_person_rounded,
                              color: context.sc.accent,
                              size: 36,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Account & Device Data',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: context.sc.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sign in with your Google account to secure your profile. Health Connect syncs workouts and weights locally on-device. Syncs automatically when you open Sique.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.sc.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const Spacer(flex: 2),

                        if (!ref
                            .watch(authRepositoryProvider)
                            .isConfigured) ...[
                          Container(
                            key: const Key('auth_gate_unconfigured_banner'),
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: context.sc.warning.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    context.sc.warning.withValues(alpha: 0.4),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline_rounded,
                                    color: context.sc.warning, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Sign-in unavailable: Firebase not configured',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: context.sc.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Button 1: Google Sign-In
                        SiqueTonalCard(
                          key: const Key('auth_gate_google_btn'),
                          onTap: (_isLoading ||
                                  !ref
                                      .watch(authRepositoryProvider)
                                      .isConfigured)
                              ? null
                              : _handleGoogleSignIn,
                          backgroundColor:
                              ref.watch(authRepositoryProvider).isConfigured
                                  ? context.sc.buttonBackground
                                  : context.sc.cardElevated,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_isLoading)
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        context.sc.buttonText),
                                  ),
                                )
                              else ...[
                                Icon(
                                  Icons.g_mobiledata_rounded,
                                  color: ref
                                          .watch(authRepositoryProvider)
                                          .isConfigured
                                      ? context.sc.buttonText
                                      : context.sc.textMuted,
                                  size: 28,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Continue with Google',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: ref
                                            .watch(authRepositoryProvider)
                                            .isConfigured
                                        ? context.sc.buttonText
                                        : context.sc.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          key: const Key('auth_gate_restore_backup_btn'),
                          onPressed: _isLoading
                              ? null
                              : () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const DataExportScreen(),
                                    ),
                                  );
                                },
                          icon: Icon(
                            Icons.restore_rounded,
                            size: 16,
                            color: context.sc.accent,
                          ),
                          label: Text(
                            'Restore from Encrypted Backup',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: context.sc.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const AuthLegalFooter(),
                        SizedBox(
                            height: bottomPadding > 0 ? bottomPadding : 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
