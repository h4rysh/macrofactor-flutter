import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:sique/presentation/widgets/animated_primitives.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';
import 'package:sique/presentation/widgets/sique_weight_ruler.dart';

/// Modal bottom sheet for logging scale weight with instant trend weight preview.
class WeightLogModal extends ConsumerStatefulWidget {
  const WeightLogModal({super.key});

  static Future<void> show(BuildContext context) {
    return showSiqueSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const WeightLogModal(),
    );
  }

  @override
  ConsumerState<WeightLogModal> createState() => _WeightLogModalState();
}

class _WeightLogModalState extends ConsumerState<WeightLogModal> {
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  late String _selectedDate;
  bool _isSubmitting = false; // Button submission debouncing (ISS-8-08)

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = DateFormat('yyyy-MM-dd').format(today);
    final selectedStr = ref.read(selectedDateProvider);
    final parsedSelected = DateTime.tryParse(selectedStr);
    _selectedDate = (parsedSelected != null && !parsedSelected.isAfter(today))
        ? selectedStr
        : todayStr;
    _loadEntryForDate(_selectedDate);
  }

  void _loadEntryForDate(String dateStr) {
    final weights = ref.read(weightLogsProvider);
    final useLbs = ref.read(useImperialUnitsProvider);
    final exact = weights
        .where((e) => DateFormat('yyyy-MM-dd').format(e.date) == dateStr)
        .firstOrNull;
    final entryToShow = exact ?? (weights.isNotEmpty ? weights.last : null);
    if (entryToShow != null) {
      final kg = entryToShow.weightKg;
      final displayVal = useLbs ? UnitFormatter.kgToLbs(kg) : kg;
      _weightController.text = displayVal.toStringAsFixed(1);
      _noteController.text = exact?.note ?? '';
    }
  }

  Timer? _stepperTimer;

  @override
  void dispose() {
    _stepperTimer?.cancel();
    _weightController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _startStepperHold(double delta) {
    _stepperTimer?.cancel();
    int ticks = 0;
    _adjustWeight(delta);
    _stepperTimer = Timer.periodic(const Duration(milliseconds: 140), (timer) {
      ticks++;
      final step = (ticks > 12)
          ? (delta * 5)
          : (ticks > 5 ? (delta * 2) : delta);
      _adjustWeight(step);
    });
  }

  void _stopStepperHold() {
    _stepperTimer?.cancel();
    _stepperTimer = null;
  }

  void _adjustWeight(double delta) {
    AppHaptics.detent();
    final useLbs = ref.read(useImperialUnitsProvider);
    final defaultDisplay = useLbs ? UnitFormatter.kgToLbs(70.0) : 70.0;
    final current =
        double.tryParse(_weightController.text.replaceAll(',', '.')) ??
        defaultDisplay;
    final maxVal = useLbs ? 771.6 : 350.0;
    final minVal = useLbs ? 44.1 : 20.0;
    final updated = (current + delta).clamp(minVal, maxVal);
    setState(() {
      _weightController.text = updated.toStringAsFixed(1);
    });
  }

  void _toggleContextChip(String tag) {
    final current = _noteController.text;
    if (current.contains(tag)) {
      final updated = current
          .replaceAll(tag, '')
          .replaceAll(RegExp(r'\s*,\s*'), ', ')
          .replaceAll(RegExp(r'^,\s*|,\s*$'), '')
          .trim();
      setState(() => _noteController.text = updated);
    } else {
      final updated = current.trim().isEmpty ? tag : '$current, $tag';
      setState(() => _noteController.text = updated);
    }
  }

  void _handleSave(double parsedDisplayWeight, {required bool useLbs}) {
    if (_isSubmitting) return; // Debounce guard (ISS-8-08)
    setState(() => _isSubmitting = true);

    try {
      AppFeedback.playPair(
        haptic: SiqueHaptic.success,
        sound: SiqueSound.weightSettle,
      );
      final weightKg = useLbs
          ? UnitFormatter.lbsToKg(parsedDisplayWeight)
          : parsedDisplayWeight;
      final note = _noteController.text.trim();
      final navigator = Navigator.of(context);
      final snackBg = context.sc.cardSurface;
      ref
          .read(weightLogsProvider.notifier)
          .logWeight(_selectedDate, weightKg, note.isNotEmpty ? note : null);
      navigator.pop();

      final unitLabel = useLbs ? 'lbs' : 'kg';
      if (navigator.context.mounted) {
        showSiqueSnackBar(
          navigator.context,
          'Logged ${parsedDisplayWeight.toStringAsFixed(1)} $unitLabel for $_selectedDate',
          aboveDock: true,
          backgroundColor: snackBg,
          overlay: navigator.overlay,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _handleDelete(ScaleWeightEntry entry) {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    try {
      AppFeedback.playPair(
        haptic: SiqueHaptic.medium,
        sound: SiqueSound.deleteUndo,
      );
      final dateStr = DateFormat('yyyy-MM-dd').format(entry.date);
      final weightNotifier = ref.read(weightLogsProvider.notifier);
      final activeBlueText = context.sc.activeBlueText;
      final navigator = Navigator.of(context);
      weightNotifier.deleteWeight(dateStr);
      navigator.pop();

      if (navigator.context.mounted) {
        showSiqueSnackBar(
          navigator.context,
          'Deleted weight log for $dateStr',
          aboveDock: true,
          duration: const Duration(seconds: 5),
          overlay: navigator.overlay,
          action: SnackBarAction(
            label: 'Undo',
            textColor: activeBlueText,
            onPressed: () {
              AppSounds.deleteUndo();
              weightNotifier.logWeight(
                dateStr,
                entry.weightKg,
                entry.note,
                source: entry.source,
              );
            },
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final useLbs = ref.watch(useImperialUnitsProvider);
    final double? parsedWeight = double.tryParse(
      _weightController.text.replaceAll(',', '.'),
    );
    final double? parsedWeightKg = parsedWeight == null
        ? null
        : (useLbs ? UnitFormatter.lbsToKg(parsedWeight) : parsedWeight);
    final existingWeights = ref.watch(weightLogsProvider);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final existingEntryForDate = existingWeights
        .where((e) => DateFormat('yyyy-MM-dd').format(e.date) == _selectedDate)
        .firstOrNull;

    // Compute preview trend weight if weight is entered
    double? previewTrendWeight;
    if (parsedWeightKg != null &&
        parsedWeightKg >= 20.0 &&
        parsedWeightKg <= 350.0) {
      final simulatedList = List<ScaleWeightEntry>.from(existingWeights)
        ..removeWhere(
          (e) => DateFormat('yyyy-MM-dd').format(e.date) == _selectedDate,
        )
        ..add(
          ScaleWeightEntry(
            date: DateTime.tryParse(_selectedDate) ?? ref.read(clockProvider)(),
            weightKg: parsedWeightKg,
          ),
        );

      final series = WeightTrendV2Series.compute(
        entries: simulatedList,
        bidirectional: true,
      );
      if (series.points.isNotEmpty) {
        final trendKg = series.points.last.trendWeightKg;
        previewTrendWeight = useLbs ? UnitFormatter.kgToLbs(trendKg) : trendKg;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: sc.cardBorder, width: 0.8),
      ),
      child: SafeArea(
        top: false,
        bottom: true, // Bottom SafeArea padding (ISS-7-08)
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom: viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const ClampingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sheet Grabber
                const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 12)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Log scale weight',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: sc.textPrimary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () async {
                        final now = ref.read(clockProvider)();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate:
                              (DateTime.tryParse(_selectedDate) ?? now).isAfter(
                                DateTime(now.year, now.month, now.day),
                              )
                              ? DateTime(now.year, now.month, now.day)
                              : (DateTime.tryParse(_selectedDate) ?? now),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(now.year, now.month, now.day),
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _selectedDate = DateFormat(
                              'yyyy-MM-dd',
                            ).format(picked);
                            _loadEntryForDate(_selectedDate);
                          });
                        }
                      },
                      icon: Icon(
                        Icons.calendar_today,
                        size: 14,
                        color: sc.textPrimary,
                      ),
                      label: Text(
                        _selectedDate,
                        style: TextStyle(
                          fontSize: 13,
                          color: sc.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Numeric Weight Input with Flanking Steppers (-0.1 / +0.1)
                Row(
                  children: [
                    Semantics(
                      button: true,
                      label: useLbs
                          ? 'Decrease weight by 0.1 pounds'
                          : 'Decrease weight by 0.1 kilograms',
                      child: SiqueBouncy(
                        scaleDown: 0.90,
                        enableHaptics: false,
                        onLongPressStart: (_) => _startStepperHold(-0.1),
                        onLongPressEnd: (_) => _stopStepperHold(),
                        onLongPressCancel: _stopStepperHold,
                        onTap: () => _adjustWeight(-0.1),
                        child: Container(
                          width: 48,
                          height: 52,
                          decoration: BoxDecoration(
                            color: sc.cardElevated,
                            borderRadius: AppRadii.lgBorderRadius,
                            border: Border.all(
                              color: sc.cardBorder,
                              width: 0.8,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '-0.1',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: sc.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: sc.cardElevated,
                          borderRadius: AppRadii.lgBorderRadius,
                          border: Border.all(color: sc.cardBorder, width: 1),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                label: useLbs
                                    ? 'Scale weight in pounds'
                                    : 'Scale weight in kilograms',
                                child: TextField(
                                  controller: _weightController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: false,
                                      ),
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*[\.,]?\d*'),
                                    ),
                                    LengthLimitingTextInputFormatter(7),
                                  ],
                                  autofocus: false,
                                  onChanged: (_) => setState(() {}),
                                  style: TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w700,
                                    color: sc.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: InputDecoration(
                                    hintText: '0.0',
                                    hintStyle: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w700,
                                      color: sc.textMuted,
                                    ),
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              useLbs ? 'LBS' : 'KG',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: sc.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: useLbs
                          ? 'Increase weight by 0.1 pounds'
                          : 'Increase weight by 0.1 kilograms',
                      child: SiqueBouncy(
                        scaleDown: 0.90,
                        enableHaptics: false,
                        onLongPressStart: (_) => _startStepperHold(0.1),
                        onLongPressEnd: (_) => _stopStepperHold(),
                        onLongPressCancel: _stopStepperHold,
                        onTap: () => _adjustWeight(0.1),
                        child: Container(
                          width: 48,
                          height: 52,
                          decoration: BoxDecoration(
                            color: sc.cardElevated,
                            borderRadius: AppRadii.lgBorderRadius,
                            border: Border.all(
                              color: sc.cardBorder,
                              width: 0.8,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '+0.1',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: sc.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Precision Vernier Weight Dial
                SiqueWeightRuler(
                  value:
                      (parsedWeight ??
                              (useLbs ? UnitFormatter.kgToLbs(70.0) : 70.0))
                          .clamp(useLbs ? 44.1 : 20.0, useLbs ? 771.6 : 350.0),
                  minValue: useLbs ? 44.1 : 20.0,
                  maxValue: useLbs ? 771.6 : 350.0,
                  unitLabel: useLbs ? 'lb' : 'kg',
                  onChanged: (nextValue) {
                    setState(() {
                      _weightController.text = nextValue.toStringAsFixed(1);
                    });
                  },
                ),
                const SizedBox(height: 12),

                // Trend Weight Preview Pill
                if (previewTrendWeight != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: sc.cardElevated,
                      borderRadius: AppRadii.mdBorderRadius,
                      border: Border.all(color: sc.cardBorder, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: sc.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AnimatedCountText(
                            value: previewTrendWeight,
                            duration: AppMotion.micro,
                            formatter: (v) =>
                                'Trend weight: ${v.toStringAsFixed(1)} ${useLbs ? 'lbs' : 'kg'}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: sc.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),

                // 4 Context Chips
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: const ['Fasted', 'Post-meal', 'High salt', 'Travel']
                      .map((chip) {
                        final isSelected = _noteController.text.contains(chip);
                        return Semantics(
                          button: true,
                          selected: isSelected,
                          label: chip,
                          child: SiqueBouncy(
                            scaleDown: 0.94,
                            haptic: SiqueHaptic.selection,
                            onTap: () => _toggleContextChip(chip),
                            child: AnimatedContainer(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : AppMotion.micro,
                              curve: AppMotion.easeOut,
                              constraints: const BoxConstraints(minHeight: 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? sc.buttonBackground
                                    : sc.cardElevated,
                                borderRadius: AppRadii.xlBorderRadius,
                                border: Border.all(
                                  color: isSelected
                                      ? sc.buttonBackground
                                      : sc.cardBorder,
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                chip,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? sc.buttonText
                                      : sc.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        );
                      })
                      .toList(),
                ),
                const SizedBox(height: 10),

                // Note Input
                TextField(
                  controller: _noteController,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [LengthLimitingTextInputFormatter(200)],
                  style: TextStyle(fontSize: 14, color: sc.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Note (optional)',
                    hintStyle: TextStyle(fontSize: 13, color: sc.textMuted),
                    filled: true,
                    fillColor: sc.cardElevated,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: AppRadii.mdBorderRadius,
                      borderSide: BorderSide(color: sc.cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadii.mdBorderRadius,
                      borderSide: BorderSide(color: sc.cardBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                if (parsedWeightKg != null &&
                    (parsedWeightKg < 20.0 || parsedWeightKg > 350.0)) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        useLbs
                            ? 'Enter a weight between 44.1 and 771.6 lbs.'
                            : 'Enter a weight between 20.0 and 350.0 kg.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: sc.errorText,
                        ),
                      ),
                    ),
                  ),
                ],
                // Save Button with debouncing (ISS-8-08)
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed:
                        (parsedWeight != null &&
                            parsedWeightKg != null &&
                            parsedWeightKg >= 20.0 &&
                            parsedWeightKg <= 350.0 &&
                            !_isSubmitting)
                        ? () => _handleSave(parsedWeight, useLbs: useLbs)
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: sc.buttonBackground,
                      foregroundColor: sc.buttonText,
                      disabledBackgroundColor: sc.cardBorder,
                      disabledForegroundColor: sc.textMuted,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _isSubmitting ? 'Saving...' : 'Save scale weight',
                      ),
                    ),
                  ),
                ),
                if (existingEntryForDate != null) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      key: const Key('weight_log_delete_text_btn'),
                      onPressed: () => _handleDelete(existingEntryForDate),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 16,
                        color: sc.errorText,
                      ),
                      label: Text(
                        'Delete Weight Log for This Date',
                        style: TextStyle(
                          color: sc.errorText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
