import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

/// Prompts the user to select between AES-256-GCM encrypted `.sique.enc`
/// and unencrypted `.sique.json` backup formats.
Future<String?> showBackupFormatDialog(BuildContext context) {
  return showSiqueDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: context.sc.cardSurface,
      title: Text(
        'Choose Backup Format',
        style: TextStyle(color: context.sc.textPrimary),
      ),
      content: Text(
        'Protect your health data with an AES-256-GCM passphrase (.sique.enc) or export an unencrypted archive (.sique.json).',
        style: TextStyle(fontSize: 13, color: context.sc.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop('plain'),
          child: const Text('Unencrypted (.sique.json)'),
        ),
        ElevatedButton.icon(
          onPressed: () => Navigator.of(ctx).pop('encrypted'),
          icon: const Icon(Icons.lock_rounded, size: 16),
          label: const Text('Encrypted (.sique.enc)'),
          style: ElevatedButton.styleFrom(
            backgroundColor: context.sc.activeBlue,
            foregroundColor: context.sc.buttonText,
          ),
        ),
      ],
    ),
  );
}

/// Prompts the user for a backup encryption/decryption passphrase.
Future<String?> showBackupPassphraseDialog(
  BuildContext context, {
  required String title,
  required String hint,
  bool confirmPassword = false,
}) async {
  final passCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  String? errorMsg;

  try {
    return await showSiqueDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: context.sc.cardSurface,
          title: Text(title, style: TextStyle(color: context.sc.textPrimary)),
          content: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('backup_passphrase_input'),
                  controller: passCtrl,
                  obscureText: true,
                  autofocus: true,
                  inputFormatters: [LengthLimitingTextInputFormatter(128)],
                  style: TextStyle(color: context.sc.textPrimary),
                  decoration: InputDecoration(
                    labelText: hint,
                    labelStyle: TextStyle(color: context.sc.textSecondary),
                  ),
                ),
                if (confirmPassword) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmCtrl,
                    obscureText: true,
                    inputFormatters: [LengthLimitingTextInputFormatter(128)],
                    style: TextStyle(color: context.sc.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Confirm passphrase',
                      labelStyle: TextStyle(color: context.sc.textSecondary),
                    ),
                  ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorMsg!,
                    style: TextStyle(fontSize: 12, color: context.sc.calories),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final p = passCtrl.text;
                if (!confirmPassword && p.trim().isEmpty) {
                  setDialogState(
                    () => errorMsg = 'Enter your backup passphrase.',
                  );
                  return;
                }
                if (confirmPassword && p.trim().length < 8) {
                  setDialogState(
                    () =>
                        errorMsg = 'Passphrase must be at least 8 characters.',
                  );
                  return;
                }
                if (confirmPassword && p != confirmCtrl.text) {
                  setDialogState(() => errorMsg = 'Passphrases do not match.');
                  return;
                }
                Navigator.of(ctx).pop(p);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.sc.accent,
                foregroundColor: context.sc.buttonText,
              ),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
  } finally {
    passCtrl.dispose();
    confirmCtrl.dispose();
  }
}

/// Modal dialog allowing file picker selection or raw JSON/encrypted paste restore.
void showBackupRestoreDialog(
  BuildContext context, {
  required VoidCallback onPickFile,
  required ValueChanged<String> onRestoreText,
}) {
  final controller = TextEditingController();
  showSiqueDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: context.sc.cardSurface,
      title: Row(
        children: [
          Icon(Icons.restore_page_rounded, color: context.sc.activeBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Restore from Backup',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.sc.textPrimary, fontSize: 18),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton.icon(
                key: const Key('choose_backup_file_btn'),
                icon: const Icon(Icons.file_open_rounded, size: 18),
                label: const Text('Choose .sique.enc or .json File'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.sc.activeBlue,
                  foregroundColor: context.sc.buttonText,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  onPickFile();
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: Divider(color: context.sc.cardBorder)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'OR PASTE JSON',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: context.sc.textMuted,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: context.sc.cardBorder)),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('restore_backup_json_input'),
                controller: controller,
                maxLines: 5,
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: context.sc.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText:
                      '{\n  "app": "Sique",\n  "schemaVersion": 8,\n  ...\n}',
                  hintStyle: TextStyle(color: context.sc.textMuted),
                  filled: true,
                  fillColor: context.sc.cardElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: context.sc.cardBorder),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('restore_backup_confirm_btn'),
          style: ElevatedButton.styleFrom(
            backgroundColor: context.sc.buttonBackground,
            foregroundColor: context.sc.buttonText,
          ),
          onPressed: () {
            final text = controller.text.trim();
            Navigator.of(ctx).pop();
            if (text.isNotEmpty) {
              onRestoreText(text);
            }
          },
          child: const Text('Validate & Restore'),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

/// Shows a truncated scrollable preview of exported JSON or CSV content.
void showExportPreviewDialog(
  BuildContext context, {
  required String title,
  required String content,
  int maxPreviewChars = 40 * 1024,
}) {
  final isTruncated = content.length > maxPreviewChars;
  final displayContent = isTruncated
      ? '${content.substring(0, maxPreviewChars)}\n\n--- [Preview truncated for performance. Full content: ${content.length} characters] ---'
      : (content.isEmpty ? 'No entries found.' : content);

  showSiqueDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: context.sc.cardSurface,
      title: Text(title, style: TextStyle(color: context.sc.textPrimary)),
      content: SizedBox(
        width: double.maxFinite,
        height: 320,
        child: SingleChildScrollView(
          child: Text(
            displayContent,
            style: TextStyle(
              fontSize: 12,
              color: context.sc.textSecondary,
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
