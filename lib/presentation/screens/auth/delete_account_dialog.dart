import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/presentation/providers/auth_providers.dart';
import 'package:sique/presentation/screens/onboarding/welcome_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

/// Modal confirmation dialog for permanently deleting user account and session.
class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key, required this.user});

  final UserAccount user;

  static Future<bool?> show(BuildContext context, {required UserAccount user}) {
    return showSiqueDialog<bool>(
      context: context,
      builder: (ctx) => DeleteAccountDialog(user: user),
    );
  }

  @override
  ConsumerState<DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _handleDelete() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await ref
          .read(authNotifierProvider.notifier)
          .deleteAccount();
      if (mounted) {
        if (success) {
          Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
            MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
            (_) => false,
          );
        } else {
          final authState = ref.read(authNotifierProvider);
          setState(() {
            _errorMessage = (authState is AuthError)
                ? authState.message
                : 'Account deletion failed. Please re-authenticate and try again.';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst(
            RegExp(r'^(Exception|StateError):\s*'),
            '',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.sc.cardSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: context.sc.calories,
            size: 24,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Delete Account',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: context.sc.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Permanently delete your account (${widget.user.displayName}). All local nutrition, weight, and body measurement data will be permanently wiped. This cannot be undone. Only your personal logs and profile are cleared; the verified Indian food catalog is preserved.',
                style: TextStyle(
                  fontSize: 14,
                  color: context.sc.textSecondary,
                  height: 1.4,
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.sc.errorText.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: context.sc.errorText.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(fontSize: 12, color: context.sc.errorText),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('delete_account_cancel_btn'),
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('delete_account_confirm_btn'),
          onPressed: _isLoading ? null : _handleDelete,
          style: ElevatedButton.styleFrom(
            backgroundColor: context.sc.errorText,
            foregroundColor: context.sc.buttonText,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: _isLoading
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.sc.buttonText,
                  ),
                )
              : const Text('Permanently Delete'),
        ),
      ],
    );
  }
}
