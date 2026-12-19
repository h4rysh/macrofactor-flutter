import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/widgets/food/barcode_scanner_sheet.dart';
import 'package:sique/presentation/widgets/food/quick_add_macros_sheet.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_entrance.dart';
import '../../domain/models/food_models.dart';
import '../theme/app_theme.dart';
import 'food_search_screen.dart';
import 'weight_log_modal.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Quick actions bottom sheet triggered by the center '+' navigation button.
/// Refactored into a high-craft 2+3 obsidian bento grid layout.
class QuickActionsSheet extends StatelessWidget {
  const QuickActionsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showSiqueSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const QuickActionsSheet(),
    );
  }

  (DateTime, DateTime, String) _resolveSelectedDateAndTime(
      BuildContext context) {
    final now = DateTime.now();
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
      return (now, now, DateFormat('yyyy-MM-dd').format(now));
    }
  }

  void _handleCopyYesterday(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    Navigator.pop(context);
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

      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? 'Copied $count ${count == 1 ? 'meal' : 'meals'} from yesterday'
                : 'No meals logged yesterday to copy',
          ),
          action: count > 0
              ? SnackBarAction(
                  label: 'Undo',
                  textColor: context.sc.activeBlueText,
                  onPressed: () => logsNotifier.removeEntries(insertedIds),
                )
              : null,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Failed to copy yesterday’s meals. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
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
                      fontWeight: FontWeight.w800,
                      color: context.sc.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2x2 Bento Grid — Vitality Coral-Red primary hero tile + monochrome elevated tiles
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: SiqueEntrance(
                            index: 0,
                            duration: const Duration(milliseconds: 280),
                            curve: AppMotion.stitchBarSpring,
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
                                nav.pop();
                                nav.push(
                                  FoodSearchScreen.route(
                                    mealType: MealType.forHour(loggedAt.hour),
                                    initialLoggedAt: loggedAt,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SiqueEntrance(
                            index: 1,
                            duration: const Duration(milliseconds: 280),
                            curve: AppMotion.stitchBarSpring,
                            child: _buildHeroBentoTile(
                              context: context,
                              icon: Icons.qr_code_scanner_rounded,
                              title: 'Scan Barcode',
                              subtitle: 'Packaged & OCR',
                              color: context.sc.textPrimary,
                              onTap: () {
                                final (_, loggedAt, _) =
                                    _resolveSelectedDateAndTime(context);
                                final nav = Navigator.of(context);
                                nav.pop();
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
                  ),
                  const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: SiqueEntrance(
                            index: 2,
                            duration: const Duration(milliseconds: 280),
                            curve: AppMotion.stitchBarSpring,
                            child: _buildHeroBentoTile(
                              context: context,
                              icon: Icons.bolt_rounded,
                              title: 'Quick Add Macros',
                              subtitle: 'Calories & P/C/F',
                              color: context.sc.textPrimary,
                              onTap: () {
                                final (selectedDate, loggedAt, _) =
                                    _resolveSelectedDateAndTime(context);
                                final nav = Navigator.of(context);
                                nav.pop();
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
                          child: SiqueEntrance(
                            index: 3,
                            duration: const Duration(milliseconds: 280),
                            curve: AppMotion.stitchBarSpring,
                            child: _buildHeroBentoTile(
                              context: context,
                              icon: Icons.monitor_weight_outlined,
                              title: 'Log Scale Weight',
                              subtitle: 'Morning weigh-in',
                              color: context.sc.textPrimary,
                              onTap: () {
                                final nav = Navigator.of(context);
                                nav.pop();
                                WeightLogModal.show(nav.context);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2 Full-Width Utility Rows
                  SiqueEntrance(
                    index: 4,
                    duration: const Duration(milliseconds: 280),
                    curve: AppMotion.stitchEaseOut,
                    child: _buildActionListRow(
                      context: context,
                      icon: Icons.content_copy_rounded,
                      title: "Copy Yesterday's Meals",
                      onTap: () => _handleCopyYesterday(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SiqueEntrance(
                    index: 5,
                    duration: const Duration(milliseconds: 280),
                    curve: AppMotion.stitchEaseOut,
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
    final fgPrimary = isPrimaryHero ? sc.buttonText : sc.textPrimary;
    final fgSecondary = isPrimaryHero ? sc.buttonText : sc.textSecondary;
    final iconBg =
        isPrimaryHero ? sc.buttonText.withValues(alpha: 0.18) : sc.cardSurface;
    final iconFg = isPrimaryHero ? sc.buttonText : color;

    return Semantics(
      button: true,
      label: '$title. $subtitle',
      child: SiqueBouncy(
        onTap: () {
          AppHaptics.lightImpact();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isPrimaryHero ? sc.accent : sc.cardElevated,
            borderRadius: AppRadii.lgBorderRadius,
            border: isPrimaryHero
                ? null
                : Border.all(color: sc.cardBorder, width: 0.8),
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
    return Semantics(
      button: true,
      label: title,
      child: SiqueBouncy(
        onTap: () {
          AppHaptics.lightImpact();
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: sc.cardElevated,
            borderRadius: AppRadii.lgBorderRadius,
            border: Border.all(color: sc.cardBorder, width: 0.8),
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
    final messenger = ScaffoldMessenger.of(context);

    Navigator.pop(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text.isEmpty ? 'Day note cleared' : 'Day note saved'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    DateTime parsedDate;
    try {
      parsedDate = DateTime.parse(widget.date);
    } catch (_) {
      parsedDate = DateTime.now();
    }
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
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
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
                              fontWeight: FontWeight.w800,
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
                    autofocus: true,
                    style: TextStyle(
                      fontSize: 14,
                      color: context.sc.textPrimary,
                      height: 1.4,
                    ),
                    decoration: InputDecoration(
                      hintText:
                          'How did your energy, hunger, recovery, or workouts feel today?',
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
