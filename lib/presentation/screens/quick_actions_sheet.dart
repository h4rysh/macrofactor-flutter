import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/widgets/food/barcode_scanner_sheet.dart';
import 'package:sique/presentation/widgets/food/quick_add_macros_sheet.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import '../../domain/models/food_models.dart';
import '../theme/app_theme.dart';
import 'food_search_screen.dart';
import 'weight_log_modal.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Quick actions bottom sheet triggered by the center '+' navigation button.
/// Refactored into a high-craft 2+3 obsidian bento grid layout.
class QuickActionsSheet extends StatefulWidget {
  const QuickActionsSheet({super.key, this.origin});

  final Offset? origin;

  static Future<void> show(BuildContext context, {Offset? origin}) {
    return showSiqueSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => QuickActionsSheet(origin: origin),
    );
  }

  @override
  State<QuickActionsSheet> createState() => _QuickActionsSheetState();
}

class _QuickActionsSheetState extends State<QuickActionsSheet>
    with SingleTickerProviderStateMixin {
  static const int _tileCount = 6;
  static const int _bloomDurationMs = 360;
  static const int _staggerMs = 35;

  late final AnimationController _bloomController;
  late final List<CurvedAnimation> _opacityAnimations;
  late final List<CurvedAnimation> _motionAnimations;
  bool _hasStarted = false;

  Interval _intervalFor(int index, Curve curve) {
    final start = (index * _staggerMs) / _bloomDurationMs;
    final end = (start + 0.55).clamp(0.0, 1.0);
    return Interval(start, end, curve: curve);
  }

  @override
  void initState() {
    super.initState();
    _bloomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _bloomDurationMs),
    );
    _opacityAnimations = List<CurvedAnimation>.generate(
      _tileCount,
      (index) => CurvedAnimation(
        parent: _bloomController,
        curve: _intervalFor(index, AppMotion.easeOut),
      ),
    );
    _motionAnimations = List<CurvedAnimation>.generate(
      _tileCount,
      (index) => CurvedAnimation(
        parent: _bloomController,
        curve: _intervalFor(index, AppMotion.expressiveOvershoot),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _hasStarted = true;
      _bloomController.value = 1.0;
      return;
    }
    if (_hasStarted) return;
    _hasStarted = true;
    _bloomController.forward();
  }

  @override
  void dispose() {
    for (final anim in _opacityAnimations) {
      anim.dispose();
    }
    for (final anim in _motionAnimations) {
      anim.dispose();
    }
    _bloomController.dispose();
    super.dispose();
  }

  Widget _buildBloomTile({
    required int index,
    required double horizontalBias,
    required Widget child,
  }) {
    final opacityAnim = _opacityAnimations[index];
    final motionAnim = _motionAnimations[index];
    final screenWidth = MediaQuery.sizeOf(context).width;
    final origin = widget.origin;
    final double dx;
    final double dy;
    if (origin == null) {
      dx = horizontalBias * 8.0;
      dy = 12.0;
    } else {
      final originShift = screenWidth > 0
          ? ((origin.dx - screenWidth * 0.5) / (screenWidth * 0.5))
                  .clamp(-1.0, 1.0) *
              10.0
          : 0.0;
      dx = horizontalBias * 14.0 + originShift;
      dy = 16.0;
    }

    return RepaintBoundary(
      child: FadeTransition(
        opacity: opacityAnim,
        child: AnimatedBuilder(
          animation: motionAnim,
          child: child,
          builder: (context, inner) {
            final t = motionAnim.value;
            final scale = 0.86 + 0.14 * t;
            final offset = Offset(dx * (1.0 - t), dy * (1.0 - t));
            return Transform.translate(
              offset: offset,
              child: Transform.scale(
                scale: scale,
                child: inner,
              ),
            );
          },
        ),
      ),
    );
  }

  (DateTime, DateTime, String) _resolveSelectedDateAndTime(
      BuildContext context) {
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final clockNow = container.read(clockProvider)();
      final dateStr = container.read(selectedDateProvider);
      final parsed = DateTime.tryParse(dateStr) ?? clockNow;
      final loggedAt = DateTime(
        parsed.year,
        parsed.month,
        parsed.day,
        clockNow.hour,
        clockNow.minute,
        clockNow.second,
      );
      return (parsed, loggedAt, dateStr);
    } catch (_) {
      final now = DateTime.now();
      return (now, now, DateFormat('yyyy-MM-dd').format(now));
    }
  }

  void _handleCopyYesterday(BuildContext context) {
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final activeBlueText = context.sc.activeBlueText;
    navigator.pop();
    try {
      final now = container.read(clockProvider)();
      final selectedDateStr = container.read(selectedDateProvider);
      final selectedDate = DateTime.tryParse(selectedDateStr) ?? now;
      final yesterday = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day - 1,
      );
      final yesterdayStr = DateFormat('yyyy-MM-dd').format(yesterday);

      final logsNotifier = container.read(dailyFoodLogsProvider.notifier);
      final insertedIds = logsNotifier.copyFromDateReturningIds(yesterdayStr);
      final count = insertedIds.length;

      if (navigator.context.mounted) {
        showSiqueSnackBar(
          navigator.context,
          count > 0
              ? 'Copied $count ${count == 1 ? 'meal' : 'meals'} from yesterday'
              : 'No meals logged yesterday to copy',
          aboveDock: true,
          duration: const Duration(seconds: 5),
          overlay: navigator.overlay,
          action: count > 0
              ? SnackBarAction(
                  label: 'Undo',
                  textColor: activeBlueText,
                  onPressed: () => logsNotifier.removeEntries(insertedIds),
                )
              : null,
        );
      }
    } catch (_) {
      if (navigator.context.mounted) {
        showSiqueSnackBar(
          navigator.context,
          'Failed to copy yesterday’s meals. Please try again.',
          aboveDock: true,
          overlay: navigator.overlay,
        );
      }
    }
  }

  void _handleDayNote(BuildContext context) {
    final (_, _, selectedDateStr) = _resolveSelectedDateAndTime(context);
    final navigator = Navigator.of(context);
    navigator.pop();

    showSiqueSheet(
      context: navigator.context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => DayNoteSheet(date: selectedDateStr),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: context.sc.cardBorder,
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    label: 'Close sheet',
                    hint: 'Double tap to dismiss',
                    button: true,
                    onTap: () => Navigator.pop(context),
                    child: const SiqueSheetGrabber(
                        margin: EdgeInsets.only(bottom: 8)),
                  ),
                  Text(
                    'Quick Actions',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2x2 Bento Grid — Vitality Coral-Red primary hero tile + monochrome elevated tiles
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildBloomTile(
                          index: 0,
                          horizontalBias: 1.0,
                          child: _buildHeroBentoTile(
                            context: context,
                            icon: Icons.search_rounded,
                            title: 'Search Food',
                            subtitle: 'Meals & staples',
                            color: context.sc.accent,
                            isPrimaryHero: true,
                            onTap: () {
                              final (_, loggedAt, _) =
                                  _resolveSelectedDateAndTime(context);
                              final nav = Navigator.of(context);
                              final sheetRoute = ModalRoute.of(context);
                              nav.push(
                                FoodSearchScreen.route(
                                  mealType: MealType.forHour(loggedAt.hour),
                                  initialLoggedAt: loggedAt,
                                ),
                              );
                              if (sheetRoute != null && sheetRoute.isActive) {
                                nav.removeRoute(sheetRoute);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildBloomTile(
                          index: 1,
                          horizontalBias: -1.0,
                          child: _buildHeroBentoTile(
                            context: context,
                            icon: Icons.qr_code_scanner_rounded,
                            title: 'Scan Barcode',
                            subtitle: 'Packaged foods',
                            color: context.sc.textPrimary,
                            onTap: () async {
                              final (_, loggedAt, _) =
                                  _resolveSelectedDateAndTime(context);
                              final nav = Navigator.of(context);
                              nav.pop();
                              await Future<void>.delayed(
                                const Duration(milliseconds: 120),
                              );
                              if (!nav.mounted) return;
                              BarcodeScannerSheet.show(
                                nav.context,
                                mealType: MealType.forHour(loggedAt.hour),
                                loggedAt: loggedAt,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildBloomTile(
                          index: 2,
                          horizontalBias: 1.0,
                          child: _buildHeroBentoTile(
                            context: context,
                            icon: Icons.bolt_rounded,
                            title: 'Quick Add Macros',
                            subtitle: 'Calories & P/C/F',
                            color: context.sc.textPrimary,
                            onTap: () async {
                              final (selectedDate, loggedAt, _) =
                                  _resolveSelectedDateAndTime(context);
                              final nav = Navigator.of(context);
                              nav.pop();
                              await Future<void>.delayed(
                                const Duration(milliseconds: 120),
                              );
                              if (!nav.mounted) return;
                              QuickAddMacrosSheet.show(
                                nav.context,
                                date: selectedDate,
                                mealType: MealType.forHour(loggedAt.hour),
                                loggedAt: loggedAt,
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildBloomTile(
                          index: 3,
                          horizontalBias: -1.0,
                          child: _buildHeroBentoTile(
                            context: context,
                            icon: Icons.monitor_weight_outlined,
                            title: 'Log Scale Weight',
                            subtitle: 'Morning weigh-in',
                            color: context.sc.textPrimary,
                            onTap: () async {
                              final nav = Navigator.of(context);
                              nav.pop();
                              await Future<void>.delayed(
                                const Duration(milliseconds: 120),
                              );
                              if (!nav.mounted) return;
                              WeightLogModal.show(nav.context);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 2 Full-Width Utility Rows
                  _buildBloomTile(
                    index: 4,
                    horizontalBias: 0.0,
                    child: _buildActionListRow(
                      context: context,
                      icon: Icons.content_copy_rounded,
                      title: "Copy Yesterday's Meals",
                      onTap: () => _handleCopyYesterday(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildBloomTile(
                    index: 5,
                    horizontalBias: 0.0,
                    child: _buildActionListRow(
                      context: context,
                      icon: Icons.edit_note_rounded,
                      title: 'Add Day Note',
                      onTap: () => _handleDayNote(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroBentoTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
    bool isPrimaryHero = false,
  }) {
    final sc = context.sc;
    final fgPrimary = isPrimaryHero ? sc.buttonForeground : sc.textPrimary;
    final fgSecondary = isPrimaryHero
        ? sc.buttonForeground.withValues(alpha: 0.85)
        : sc.textSecondary;
    final iconBg = isPrimaryHero
        ? sc.buttonForeground.withValues(alpha: 0.18)
        : sc.cardSurface;
    final iconFg = isPrimaryHero ? sc.buttonForeground : color;

    final isLight = Theme.of(context).brightness == Brightness.light;
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      child: SiqueBouncy(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color:
                isPrimaryHero ? sc.accent : (isLight ? null : sc.cardElevated),
            gradient: !isPrimaryHero && isLight
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [sc.cardSurface, sc.cardElevated],
                  )
                : null,
            borderRadius: AppRadii.lgBorderRadius,
            border: isPrimaryHero
                ? null
                : Border.all(color: sc.cardBorder, width: isLight ? 1.0 : 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: AppRadii.mdBorderRadius,
                ),
                child: Icon(icon, color: iconFg, size: 22),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: fgPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: fgSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionListRow({
    required BuildContext context,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final sc = context.sc;
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Semantics(
      button: true,
      label: title,
      child: SiqueBouncy(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isLight ? null : sc.cardElevated,
            gradient: isLight
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [sc.cardSurface, sc.cardElevated],
                  )
                : null,
            borderRadius: AppRadii.lgBorderRadius,
            border:
                Border.all(color: sc.cardBorder, width: isLight ? 1.0 : 0.8),
          ),
          child: Row(
            children: [
              Icon(icon, color: sc.textPrimary, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: sc.textPrimary,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: sc.textSecondary,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal bottom sheet for logging or editing reflections, hunger, or energy for [date].
class DayNoteSheet extends ConsumerStatefulWidget {
  const DayNoteSheet({super.key, required this.date});
  final String date;

  @override
  ConsumerState<DayNoteSheet> createState() => _DayNoteSheetState();
}

class _DayNoteSheetState extends ConsumerState<DayNoteSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final db = ref.read(databaseProvider);
    final existing = db.diaryToolsDao.getDayNote(widget.date) ??
        db.getSetting('day_note:${widget.date}', '');
    _controller = TextEditingController(text: existing);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _saveNote() {
    final text = _controller.text.trim();
    final db = ref.read(databaseProvider);
    db.diaryToolsDao.saveDayNote(widget.date, text);
    ref.read(foodLogsRevisionProvider.notifier).state++;
    ref.read(cloudSyncStateProvider.notifier).syncDailyBucket(widget.date);
    final navigator = Navigator.of(context);
    navigator.pop();
    if (navigator.context.mounted) {
      showSiqueSnackBar(
        navigator.context,
        text.isEmpty ? 'Day note cleared' : 'Day note saved',
        aboveDock: true,
        overlay: navigator.overlay,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final parsedDate =
        DateTime.tryParse(widget.date) ?? ref.read(clockProvider)();
    final formattedDate = DateFormat('EEEE, MMM d').format(parsedDate);

    return Container(
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: context.sc.cardBorder,
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
            ),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 12)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Day Note',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: context.sc.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formattedDate,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.sc.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Close',
                        icon: Icon(Icons.close_rounded,
                            color: context.sc.textSecondary),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _controller,
                    maxLines: 4,
                    maxLength: 500,
                    autofocus: true,
                    style: TextStyle(
                      fontSize: 14,
                      color: context.sc.textPrimary,
                      height: 1.4,
                    ),
                    decoration: InputDecoration(
                      hintText:
                          'How did your energy, hunger, recovery, or sleep feel today?',
                      hintStyle: TextStyle(
                        color: context.sc.textSecondary.withValues(alpha: 0.6),
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: context.sc.cardElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: context.sc.cardBorder,
                          width: 0.8,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: context.sc.cardBorder,
                          width: 0.8,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: context.sc.accent,
                          width: 1.2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.all(14),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: SiqueBouncy(
                          semanticLabel: 'Cancel',
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: context.sc.cardElevated,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: context.sc.cardBorder,
                                width: 0.8,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'Cancel',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: context.sc.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SiqueBouncy(
                          semanticLabel: 'Save Note',
                          onTap: _saveNote,
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: context.sc.buttonBackground,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Center(
                              child: Text(
                                'Save Note',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: context.sc.buttonText,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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
