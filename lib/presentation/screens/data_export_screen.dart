import 'dart:developer' as developer;
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/backup_export_repository.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/data/utils/backup_crypto.dart';
import 'package:sique/domain/constants/app_metadata.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/recipes_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/data_export_dialogs.dart';
import 'package:sique/presentation/widgets/export_card_tile.dart';

/// Screen for exporting user nutrition logs and weight observations to JSON or
/// CSV via Android share sheet, and restoring full backups (.sique.json/.enc).
class DataExportScreen extends ConsumerStatefulWidget {
  const DataExportScreen({super.key});

  /// Thin forwarder retained for test compatibility.
  static Set<String> get restorableSettingKeys =>
      BackupExportRepository.restorableSettingKeys;

  /// Thin forwarder retained for test compatibility.
  static bool isRestorableSettingKey(String key) =>
      BackupExportRepository.isRestorableSettingKey(key);

  /// Thin forwarder retained for test compatibility.
  static String exportFullBackupJson(AppDatabase db, UserProfile profile) =>
      BackupExportRepository.exportFullBackupJson(db, profile);

  /// Thin forwarder retained for test compatibility.
  static void restoreBackupIntoDatabase(
    AppDatabase db,
    DecodedBackup decoded, {
    String? userId,
  }) =>
      BackupExportRepository.restoreBackupIntoDatabase(
        db,
        decoded,
        userId: userId,
      );

  @override
  ConsumerState<DataExportScreen> createState() => _DataExportScreenState();
}

class _DataExportScreenState extends ConsumerState<DataExportScreen> {
  int _foodCatalogCount = 0;
  int _totalFoodLogs = 0;
  int _totalWeightLogs = 0;
  String? _activeExportAction;
  bool get _isProcessing => _activeExportAction != null;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  void _loadStats() {
    final stats =
        BackupExportRepository.loadStorageStats(ref.read(databaseProvider));
    setState(() {
      _foodCatalogCount = stats.foodCatalogCount;
      _totalFoodLogs = stats.totalFoodLogs;
      _totalWeightLogs = stats.totalWeightLogs;
    });
  }

  void _showSnack(
    String message, {
    Color? color,
    Duration duration = const Duration(seconds: 4),
  }) {
    if (!mounted) return;
    final sc = context.sc;
    showSiqueSnackBar(
      context,
      message,
      backgroundColor: sc.cardElevated,
      duration: duration,
      content: Row(
        children: [
          if (color != null) ...[
            Icon(Icons.info_outline_rounded, size: 18, color: color),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: sc.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareExportFile({
    required String filename,
    required String content,
    required String mimeType,
    required String successMessage,
    required Color color,
    String action = 'food',
  }) async {
    if (_isProcessing) return;
    setState(() => _activeExportAction = action);

    try {
      final file = await BackupExportRepository.saveExportToTempFile(
        filename,
        content,
      );
      if (file == null) {
        _showSnack('Unable to write export archive to temporary storage.');
        return;
      }
      if (!mounted) return;
      final xFile = XFile(file.path, mimeType: mimeType, name: filename);
      ShareResult? shareResult;
      try {
        shareResult = await SharePlus.instance.share(
          ShareParams(
            files: [xFile],
            text: 'Sique Data Export: $filename',
          ),
        );
      } finally {
        try {
          if (await file.exists()) {
            await file.delete();
          }
        } catch (delErr, delSt) {
          developer.log(
            'Temp export file cleanup failed',
            name: 'DataExportScreen',
            error: delErr,
            stackTrace: delSt,
          );
        }
      }

      if (shareResult.status == ShareResultStatus.success) {
        _showSnack(successMessage, color: color);
      } else if (shareResult.status == ShareResultStatus.unavailable) {
        _showSnack('Sharing is unavailable on this device.');
      }
    } catch (e, st) {
      developer.log(
        'Error sharing export file',
        name: 'DataExportScreen',
        error: e,
        stackTrace: st,
      );
      _showSnack('Unable to export file right now. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _activeExportAction = null);
      }
    }
  }

  void _exportFoodLogs() {
    final jsonStr = BackupExportRepository.exportFoodLogsJson(
      ref.read(databaseProvider),
      ref.read(userProfileProvider),
    );
    _shareExportFile(
      filename: 'food_logs_export.json',
      content: jsonStr,
      mimeType: 'application/json',
      successMessage: 'Food logs exported ($_totalFoodLogs entries)',
      color: context.sc.activeBlue,
      action: 'food',
    );
  }

  void _exportWeightLogs() {
    final csvStr =
        BackupExportRepository.exportWeightLogsCsv(ref.read(databaseProvider));
    _shareExportFile(
      filename: 'weight_logs_export.csv',
      content: csvStr,
      mimeType: 'text/csv',
      successMessage: 'Weight logs exported ($_totalWeightLogs entries)',
      color: context.sc.trendWeight,
      action: 'weight',
    );
  }

  Future<void> _exportFullBackup() async {
    if (_isProcessing) return;
    final choice = await showBackupFormatDialog(context);
    if (!mounted || choice == null) return;

    final timestamp = ref
        .read(clockProvider)()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final backupJson = BackupExportRepository.exportFullBackupJson(
      ref.read(databaseProvider),
      ref.read(userProfileProvider),
    );

    if (choice == 'encrypted') {
      final password = await showBackupPassphraseDialog(
        context,
        title: 'Encrypt Backup (AES-256-GCM)',
        hint: 'Passphrase (min 8 characters)',
        confirmPassword: true,
      );
      if (!mounted || password == null) return;
      setState(() => _activeExportAction = 'backup');
      final String encrypted;
      try {
        encrypted = await BackupCrypto.encryptBackup(
          plaintextJson: backupJson,
          password: password,
        );
      } on BackupCryptoException catch (e) {
        if (mounted) {
          setState(() => _activeExportAction = null);
          _showSnack(e.message);
        }
        return;
      } catch (_) {
        if (mounted) {
          setState(() => _activeExportAction = null);
          _showSnack('Failed to encrypt backup archive.');
        }
        return;
      }
      if (!mounted) return;
      setState(() => _activeExportAction = null);
      await _shareExportFile(
        filename: 'sique_backup_$timestamp.sique.enc',
        content: encrypted,
        mimeType: 'application/json',
        successMessage: 'Encrypted AES-256-GCM backup created & shared',
        color: context.sc.activeBlue,
        action: 'backup',
      );
      return;
    }

    await _shareExportFile(
      filename: 'sique_backup_$timestamp.sique.json',
      content: backupJson,
      mimeType: 'application/json',
      successMessage: 'Full backup archive created & shared',
      color: context.sc.calories,
      action: 'backup',
    );
  }

  Future<void> _restoreFromBackupContent(String rawContent) async {
    if (_isProcessing) return;
    setState(() => _activeExportAction = 'restore');
    const maxEnvelopeChars = BackupCrypto.maxEnvelopeChars;
    try {
      if (rawContent.length > maxEnvelopeChars) {
        throw const FormatException(
          'Backup payload exceeds the 35 MB safety limit.',
        );
      }
      var jsonContent = rawContent;
      final isEncrypted =
          await BackupCrypto.isEncryptedEnvelopeAsync(rawContent);
      if (!mounted) return;
      if (isEncrypted) {
        final password = await showBackupPassphraseDialog(
          context,
          title: 'Decrypt Backup (.sique.enc)',
          hint: 'Enter backup passphrase',
        );
        if (password == null || !mounted) return;
        jsonContent = await BackupCrypto.decryptBackup(
          envelopeJson: rawContent,
          password: password,
        );
        if (!mounted) return;
      }

      final decoded = await BackupCodec.decodeAndValidateAsync(jsonContent);
      if (!mounted) return;
      final db = ref.read(databaseProvider);
      BackupExportRepository.restoreBackupIntoDatabase(
        db,
        decoded,
        userId: db.currentUserId,
      );

      _invalidateUserProviders();
      _loadStats();
      ref.read(cloudSyncStateProvider.notifier).syncAll();

      _showSnack(
        'Backup restored: ${decoded.foodLogs.length} foods, ${decoded.weightLogs.length} weights, profile updated.',
        color: context.sc.success,
        duration: const Duration(seconds: 5),
      );
    } catch (e, st) {
      developer.log(
        'Restore from backup failed',
        name: 'DataExportScreen',
        error: e,
        stackTrace: st,
      );
      final safeMessage = switch (e) {
        BackupCryptoException(:final message) => message,
        FormatException(:final message) => message,
        _ => 'Restore failed: Backup file could not be validated or imported.',
      };
      _showSnack(safeMessage, duration: const Duration(seconds: 5));
    } finally {
      if (mounted) {
        setState(() => _activeExportAction = null);
      }
    }
  }

  void _invalidateUserProviders() {
    ref.read(userDataEpochProvider.notifier).state++;
    ref.read(foodLogSettingsRevisionProvider.notifier).state++;
    ref.invalidate(useImperialUnitsProvider);
    ref.invalidate(userProfileProvider);
    ref.invalidate(weightLogsProvider);
    ref.invalidate(dailyFoodLogsProvider);
    ref.invalidate(dayCompletionsProvider);
    ref.invalidate(workoutSessionsProvider);
    ref.invalidate(bodyMeasurementsProvider);
    ref.invalidate(weeklyChallengesProvider);
    ref.invalidate(customRecipesProvider);
    ref.invalidate(healthConnectSyncProvider);
  }

  Future<void> _pickAndRestoreFile() async {
    const maxEnvelopeChars = BackupCrypto.maxEnvelopeChars;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);
      final path = (result != null && result.files.isNotEmpty)
          ? result.files.single.path
          : null;
      if (path == null) return;
      final file = File(path);
      if (await file.length() > maxEnvelopeChars) {
        throw const FormatException(
          'Selected backup file exceeds the 35 MB safety limit.',
        );
      }
      final content = await file.readAsString();
      if (!mounted) return;
      await _restoreFromBackupContent(content);
    } catch (e, st) {
      developer.log('File pick error', error: e, stackTrace: st);
      final msg = e is FormatException
          ? e.message
          : 'Failed to read selected backup file.';
      _showSnack(msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.sc.background,
      appBar: AppBar(
        title: const Text('Data & Export'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                _buildStorageOverviewCard(),
                const SizedBox(height: 16),
                ExportCardTile(
                  icon: Icons.data_object_rounded,
                  color: context.sc.activeBlue,
                  title: 'Export Food Logs (JSON)',
                  subtitle: 'Full meal history with timestamps and portions.',
                  badgeText: '$_totalFoodLogs meals logged',
                  primaryButtonLabel: 'Share File',
                  primaryButtonIcon: Icons.share_rounded,
                  isLoading: _activeExportAction == 'food',
                  enabled: !_isProcessing,
                  onPrimaryPressed: _exportFoodLogs,
                  secondaryButtonLabel: 'Preview',
                  secondaryButtonIcon: Icons.preview_rounded,
                  onSecondaryPressed: () => showExportPreviewDialog(
                    context,
                    title: 'Food Logs Preview',
                    content: BackupExportRepository.exportFoodLogsJson(
                      ref.read(databaseProvider),
                      ref.read(userProfileProvider),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ExportCardTile(
                  icon: Icons.table_chart_rounded,
                  color: context.sc.trendWeight,
                  title: 'Export Scale Weights (CSV)',
                  subtitle: 'Chronological weigh-ins for spreadsheets.',
                  badgeText: '$_totalWeightLogs weigh-ins logged',
                  primaryButtonLabel: 'Share File',
                  primaryButtonIcon: Icons.share_rounded,
                  isLoading: _activeExportAction == 'weight',
                  enabled: !_isProcessing,
                  onPrimaryPressed: _exportWeightLogs,
                  secondaryButtonLabel: 'Preview',
                  secondaryButtonIcon: Icons.preview_rounded,
                  onSecondaryPressed: () => showExportPreviewDialog(
                    context,
                    title: 'Scale Weights CSV Preview',
                    content: BackupExportRepository.exportWeightLogsCsv(
                      ref.read(databaseProvider),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ExportCardTile(
                  actionKey: const Key('full_backup_card'),
                  icon: Icons.backup_rounded,
                  color: context.sc.calories,
                  title: 'Full Backup & Recovery (.sique.enc / .json)',
                  subtitle: 'Encrypted or plaintext snapshot of all app data.',
                  badgeText: 'Full app backup',
                  primaryButtonLabel: 'Export Backup',
                  primaryButtonIcon: Icons.download_rounded,
                  isLoading: _activeExportAction == 'backup',
                  isSecondaryLoading: _activeExportAction == 'restore',
                  enabled: !_isProcessing,
                  onPrimaryPressed: _exportFullBackup,
                  secondaryButtonLabel: 'Restore Backup',
                  secondaryButtonIcon: Icons.restore_rounded,
                  secondaryButtonKey: const Key('restore_from_backup_btn'),
                  onSecondaryPressed: () {
                    if (_isProcessing) return;
                    showBackupRestoreDialog(
                      context,
                      onPickFile: _pickAndRestoreFile,
                      onRestoreText: _restoreFromBackupContent,
                    );
                  },
                ),
                const SizedBox(height: 16),
                _buildPrivacyCard(),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStorageOverviewCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Local Storage Diagnostics',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  label: 'Catalog Foods',
                  value: _foodCatalogCount > 0
                      ? _foodCatalogCount.toString()
                      : AppMetadata.catalogCountLabel,
                  color: context.sc.expenditure,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricTile(
                  label: 'Food Logs',
                  value: _totalFoodLogs.toString(),
                  color: context.sc.calories,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricTile(
                  label: 'Weight Logs',
                  value: _totalWeightLogs.toString(),
                  color: context.sc.trendWeight,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: context.sc.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 22,
            color: context.sc.expenditure,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Private by default. Logs stay on device and sync privately when signed in.',
              style: TextStyle(
                fontSize: 12,
                color: context.sc.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
