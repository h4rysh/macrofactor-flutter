import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../domain/algorithms/anthropometric_service.dart';
import '../../domain/models/body_measurement_entry.dart';
import '../../utils/unit_formatter.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Card on Strategy tab showing anthropometric body composition and silent recomp status.
class AnthropometricsCard extends ConsumerWidget {
  const AnthropometricsCard({super.key});

  void _openMeasurementsSheet(BuildContext context) {
    showSiqueSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const BodyMeasurementsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final measurements = ref.watch(bodyMeasurementsProvider);
    final profile = ref.watch(userProfileProvider);
    final isSilentRecomp = ref.watch(recompositionStatusProvider);

    final latest = measurements.isNotEmpty ? measurements.first : null;
    final waist = latest?.waistCm;
    final neck = latest?.neckCm ?? profile.neckCircumferenceCm;
    final hips = latest?.hipsCm;
    final height = profile.heightCm;

    // Calculate US Navy Body Fat % if possible
    double? navyBf;
    if (waist != null && neck != null && height > 0) {
      navyBf = AnthropometricService.calculateNavyBodyFatPct(
        isMale: profile.isMale,
        heightCm: height,
        waistCm: waist,
        neckCm: neck,
        hipsCm: hips,
      );
    }

    // Waist-to-Height Ratio
    double? whtr;
    String? whtrClassification;
    if (waist != null && height > 0) {
      whtr = AnthropometricService.calculateWhtr(
        waistCm: waist,
        heightCm: height,
      );
      if (whtr != null) {
        whtrClassification =
            AnthropometricService.classifyWhtr(whtr).displayName;
      }
    }

    return SiqueTonalCard(
      padding: const EdgeInsets.all(18),
      borderRadius: BorderRadius.circular(20),
      backgroundColor: sc.cardSurface,
      borderColor:
          isSilentRecomp ? sc.success.withValues(alpha: 0.6) : sc.cardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isSilentRecomp
                      ? sc.success.withValues(alpha: 0.16)
                      : sc.activeBlue.withValues(alpha: 0.16),
                  borderRadius: AppRadii.mdBorderRadius,
                ),
                child: Icon(
                  isSilentRecomp
                      ? Icons.fitness_center_rounded
                      : Icons.straighten_rounded,
                  size: 20,
                  color: isSilentRecomp ? sc.success : sc.activeBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSilentRecomp
                          ? 'SILENT RECOMPOSITION ACTIVE'
                          : 'BODY COMPOSITION & MEASUREMENTS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isSilentRecomp ? sc.success : sc.textSecondary,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isSilentRecomp
                          ? 'Fat Loss & Muscle Growth Detected'
                          : 'Circumference & Navy BF% Radar',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: sc.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _openMeasurementsSheet(context),
                icon: Icon(
                  Icons.edit_calendar_rounded,
                  color: sc.activeBlue,
                  size: 20,
                ),
                tooltip: 'Log Body Measurements',
              ),
            ],
          ),
          if (isSilentRecomp) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: sc.success.withValues(alpha: 0.12),
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(
                  color: sc.success.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: sc.success,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Scale weight holds steady while waist circumference shrank. Sique preserves your calorie targets to support muscle building.',
                      style: TextStyle(
                        fontSize: 12,
                        color: sc.textPrimary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          // Metric Summary Row
          Row(
            children: [
              Expanded(
                child: Builder(builder: (context) {
                  final useImperial = ref.watch(useImperialUnitsProvider);
                  final waistDisplay = waist == null
                      ? '—'
                      : useImperial
                          ? '${(waist / UnitFormatter.cmPerInch).toStringAsFixed(1)} in'
                          : '${waist.toStringAsFixed(1)} cm';
                  return _buildMetricTile(
                    sc: sc,
                    label: 'Waist',
                    value: waistDisplay,
                    sub: whtrClassification ?? 'Not logged',
                    color: sc.activeBlue,
                  );
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricTile(
                  sc: sc,
                  label: 'Navy Body Fat',
                  value: navyBf != null ? '${navyBf.toStringAsFixed(1)}%' : '—',
                  sub: navyBf != null ? 'US Navy formula' : 'Add neck + waist',
                  color: sc.protein,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricTile(
                  sc: sc,
                  label: 'WHtR Ratio',
                  value: whtr != null ? whtr.toStringAsFixed(2) : '—',
                  sub: whtr != null
                      ? (whtr < 0.50 ? 'Optimal' : 'Elevated')
                      : 'Target < 0.50',
                  color: sc.carbs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SiqueBouncy(
            scaleDown: 0.96,
            semanticLabel: 'Log Circumference & Body Fat',
            onTap: () => _openMeasurementsSheet(context),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: sc.cardElevated,
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(color: sc.cardBorder, width: 1),
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded, size: 16, color: sc.activeBlueText),
                    const SizedBox(width: 6),
                    Text(
                      'Log Circumference & Body Fat',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: sc.activeBlueText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required SiqueColors sc,
    required String label,
    required String value,
    required String sub,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: sc.cardElevated,
        borderRadius: AppRadii.mdBorderRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: sc.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: TextStyle(
              fontSize: 11,
              color: sc.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet for logging new circumference entries.
class BodyMeasurementsSheet extends ConsumerStatefulWidget {
  const BodyMeasurementsSheet({super.key});

  @override
  ConsumerState<BodyMeasurementsSheet> createState() =>
      _BodyMeasurementsSheetState();
}

class _BodyMeasurementsSheetState extends ConsumerState<BodyMeasurementsSheet> {
  late final TextEditingController _waistCtrl;
  late final TextEditingController _neckCtrl;
  late final TextEditingController _hipsCtrl;
  late final TextEditingController _chestCtrl;
  late final TextEditingController _thighCtrl;
  late final TextEditingController _bicepsCtrl;
  late bool _useImperial;
  late DateTime _selectedDate;
  String? _errorText;

  String _formatField(double? cm) {
    if (cm == null || !cm.isFinite || cm <= 0) return '';
    final v = _useImperial ? cm / UnitFormatter.cmPerInch : cm;
    return v.toStringAsFixed(1);
  }

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider);
    final recent = ref.read(bodyMeasurementsProvider);
    final latest = recent.isNotEmpty ? recent.first : null;
    _useImperial = ref.read(useImperialUnitsProvider);
    final now = ref.read(clockProvider)();
    _selectedDate = DateTime(now.year, now.month, now.day);

    _waistCtrl = TextEditingController(text: _formatField(latest?.waistCm));
    _neckCtrl = TextEditingController(
      text: _formatField(latest?.neckCm ?? profile.neckCircumferenceCm),
    );
    _hipsCtrl = TextEditingController(text: _formatField(latest?.hipsCm));
    _chestCtrl = TextEditingController(text: _formatField(latest?.chestCm));
    _thighCtrl = TextEditingController(text: _formatField(latest?.thighCm));
    _bicepsCtrl = TextEditingController(text: _formatField(latest?.bicepsCm));
  }

  @override
  void dispose() {
    _waistCtrl.dispose();
    _neckCtrl.dispose();
    _hipsCtrl.dispose();
    _chestCtrl.dispose();
    _thighCtrl.dispose();
    _bicepsCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final unit = _useImperial ? 'in' : 'cm';
    final outOfRange = <String>[];

    double? parseToCm(String label, String text, double minCm, double maxCm) {
      final trimmed = text.trim();
      if (trimmed.isEmpty) return null;
      final minDisp = _useImperial
          ? (minCm / UnitFormatter.cmPerInch).round()
          : minCm.round();
      final maxDisp = _useImperial
          ? (maxCm / UnitFormatter.cmPerInch).round()
          : maxCm.round();
      final raw = double.tryParse(trimmed.replaceAll(',', '.'));
      if (raw == null) {
        outOfRange.add('$label ($minDisp–$maxDisp $unit)');
        return null;
      }
      final cm = _useImperial ? raw * UnitFormatter.cmPerInch : raw;
      if (cm < minCm || cm > maxCm) {
        outOfRange.add('$label ($minDisp–$maxDisp $unit)');
        return null;
      }
      return cm;
    }

    final waist = parseToCm('Waist', _waistCtrl.text, 30.0, 250.0);
    final neck = parseToCm('Neck', _neckCtrl.text, 15.0, 90.0);
    final hips = parseToCm('Hips', _hipsCtrl.text, 30.0, 250.0);
    final chest = parseToCm('Chest', _chestCtrl.text, 30.0, 250.0);
    final thigh = parseToCm('Thigh', _thighCtrl.text, 20.0, 150.0);
    final biceps = parseToCm('Bicep', _bicepsCtrl.text, 15.0, 100.0);

    if (outOfRange.isNotEmpty) {
      AppFeedback.playPair(
        haptic: SiqueHaptic.warning,
        sound: SiqueSound.errorKnock,
      );
      setState(() {
        _errorText = 'Check valid range for: ${outOfRange.join(', ')}.';
      });
      return;
    }

    // Guard: Require at least one valid measurement with clear inline feedback
    if (waist == null &&
        neck == null &&
        hips == null &&
        chest == null &&
        thigh == null &&
        biceps == null) {
      AppFeedback.playPair(
        haptic: SiqueHaptic.warning,
        sound: SiqueSound.errorKnock,
      );
      setState(() {
        _errorText =
            'Enter at least one valid measurement in ${_useImperial ? 'inches' : 'cm'}.';
      });
      return;
    }

    final profile = ref.read(userProfileProvider);
    final now = ref.read(clockProvider)();
    final entryDate = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      now.hour,
      now.minute,
    );

    // Compute US Navy body fat if inputs are present
    double? bf;
    if (waist != null && neck != null && profile.heightCm > 0) {
      bf = AnthropometricService.calculateNavyBodyFatPct(
        isMale: profile.isMale,
        heightCm: profile.heightCm,
        waistCm: waist,
        neckCm: neck,
        hipsCm: hips,
      );
    }

    final entry = BodyMeasurementEntry(
      id: 'bm_${now.millisecondsSinceEpoch}',
      date: entryDate,
      waistCm: waist,
      neckCm: neck,
      hipsCm: hips,
      chestCm: chest,
      thighCm: thigh,
      bicepsCm: biceps,
      bodyFatPct: bf,
      loggedAt: now,
    );

    ref.read(bodyMeasurementsProvider.notifier).saveMeasurement(entry);

    // Also update profile baseline neck circumference if provided
    if (neck != null) {
      ref.read(userProfileProvider.notifier).updateProfile(
            profile.copyWith(neckCircumferenceCm: neck),
          );
    }

    AppFeedback.playPair(
      haptic: SiqueHaptic.success,
      sound: SiqueSound.weightSettle,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final unit = _useImperial ? 'in' : 'cm';

    return Container(
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: sc.cardBorder, width: 0.8),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 16),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const ClampingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 8)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Log Body Measurements',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: sc.textPrimary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final now = ref.read(clockProvider)();
                        final today = DateTime(now.year, now.month, now.day);
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate.isAfter(today)
                              ? today
                              : _selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: today,
                        );
                        if (picked != null && mounted) {
                          setState(() => _selectedDate = picked);
                        }
                      },
                      icon: Icon(Icons.calendar_today_rounded,
                          size: 14, color: sc.activeBlueText),
                      label: Text(
                        DateFormat('MMM d').format(_selectedDate),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: sc.activeBlueText,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, color: sc.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  ref.watch(userProfileProvider).isMale
                      ? 'Record circumferences in ${_useImperial ? 'inches' : 'centimeters'}. Sique calculates US Navy Body Fat % and monitors waist trends.'
                      : 'Record circumferences in ${_useImperial ? 'inches' : 'centimeters'}. Enter waist, neck, and hips to calculate female US Navy Body Fat %.',
                  style: TextStyle(
                    fontSize: 12,
                    color: sc.textSecondary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildInputField(
                        controller: _waistCtrl,
                        label: 'Waist ($unit)',
                        hint: _useImperial ? 'e.g. 32.3' : 'e.g. 82.0',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInputField(
                        controller: _neckCtrl,
                        label: 'Neck ($unit)',
                        hint: _useImperial ? 'e.g. 15.0' : 'e.g. 38.0',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildInputField(
                        controller: _hipsCtrl,
                        label: 'Hips ($unit)',
                        hint: _useImperial ? 'e.g. 37.8' : 'e.g. 96.0',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInputField(
                        controller: _chestCtrl,
                        label: 'Chest ($unit)',
                        hint: _useImperial ? 'e.g. 38.6' : 'e.g. 98.0',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildInputField(
                        controller: _thighCtrl,
                        label: 'Thigh ($unit)',
                        hint: _useImperial ? 'e.g. 22.0' : 'e.g. 56.0',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInputField(
                        controller: _bicepsCtrl,
                        label: 'Bicep ($unit)',
                        hint: _useImperial ? 'e.g. 13.4' : 'e.g. 34.0',
                      ),
                    ),
                  ],
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Semantics(
                    key: ValueKey(_errorText),
                    container: true,
                    liveRegion: true,
                    child: Text(
                      _errorText!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: sc.errorText,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SiqueBouncy(
                  scaleDown: 0.96,
                  haptic: SiqueHaptic.none,
                  semanticLabel: 'Save Measurements',
                  onTap: _save,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: sc.accent,
                      borderRadius: AppRadii.lgBorderRadius,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Save Measurements',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: sc.buttonForeground,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    final sc = context.sc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: sc.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            LengthLimitingTextInputFormatter(6),
            FilteringTextInputFormatter.allow(RegExp(r'^\d*[\.,]?\d*')),
          ],
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: 13,
              color: sc.textMuted,
            ),
            filled: true,
            fillColor: sc.cardElevated,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: const OutlineInputBorder(
              borderRadius: AppRadii.mdBorderRadius,
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}
