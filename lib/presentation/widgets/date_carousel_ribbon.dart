import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';

/// Signature Sique Horizontal Date Carousel Ribbon.
/// Renders the `< Today >` header and the circular day badges.
class DateCarouselRibbon extends StatefulWidget {
  const DateCarouselRibbon({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
    this.leading,
    this.trailing,
    this.now,
    this.loggedDates = const {},
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;
  final Widget? leading;
  final Widget? trailing;
  final DateTime? now;
  final Set<String> loggedDates;

  @override
  State<DateCarouselRibbon> createState() => _DateCarouselRibbonState();
}

class _DateCarouselRibbonState extends State<DateCarouselRibbon> {
  int _direction = 1;

  @override
  void didUpdateWidget(covariant DateCarouselRibbon oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldDay = DateTime(
      oldWidget.selectedDate.year,
      oldWidget.selectedDate.month,
      oldWidget.selectedDate.day,
    );
    final newDay = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      widget.selectedDate.day,
    );
    if (newDay != oldDay) {
      _direction = newDay.isAfter(oldDay) ? 1 : -1;
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatHeaderDate(DateTime date, DateTime currentNow) {
    if (_isSameDay(date, currentNow)) {
      return 'Today';
    }
    if (_isSameDay(
      date,
      DateTime(currentNow.year, currentNow.month, currentNow.day - 1),
    )) {
      return 'Yesterday';
    }
    if (_isSameDay(
      date,
      DateTime(currentNow.year, currentNow.month, currentNow.day + 1),
    )) {
      return 'Tomorrow';
    }
    return DateFormat('EEE, MMM d').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final selectedDate = widget.selectedDate;
    final onDateSelected = widget.onDateSelected;
    final trailing = widget.trailing;
    final now = widget.now;
    final loggedDates = widget.loggedDates;
    final currentNow = now ?? clock.now();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    // Generate a 7-day window centered around selectedDate (calendar math is DST-safe)
    final days = List.generate(7, (i) {
      final offset = i - 3;
      return DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day + offset,
      );
    });

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Apple Health Top Navigation Bar:
        // Today ▾                                    [ ••• ]
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    button: true,
                    label: 'Pick date',
                    child: GestureDetector(
                      onTap: () async {
                        AppHaptics.detent();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate:
                              selectedDate.isAfter(
                                DateTime(
                                  currentNow.year,
                                  currentNow.month,
                                  currentNow.day,
                                ).add(const Duration(days: 7)),
                              )
                              ? DateTime(
                                  currentNow.year,
                                  currentNow.month,
                                  currentNow.day,
                                )
                              : selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(
                            currentNow.year,
                            currentNow.month,
                            currentNow.day,
                          ).add(const Duration(days: 7)),
                          builder: (context, child) {
                            final sc = context.sc;
                            final baseTheme = Theme.of(context);
                            return Theme(
                              data: baseTheme.copyWith(
                                colorScheme: baseTheme.colorScheme.copyWith(
                                  primary: sc.accent,
                                  surface: sc.cardSurface,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null && context.mounted) {
                          onDateSelected(picked);
                        }
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedSwitcher(
                              duration: disableAnimations
                                  ? Duration.zero
                                  : AppMotion.fast,
                              layoutBuilder: (currentChild, previousChildren) =>
                                  Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      ...previousChildren,
                                      if (currentChild != null) currentChild,
                                    ],
                                  ),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: CurvedAnimation(
                                      parent: animation,
                                      curve: AppMotion.easeOut,
                                    ),
                                    child: SlideTransition(
                                      position:
                                          Tween<Offset>(
                                            begin: Offset(
                                              0.08 * _direction,
                                              0.0,
                                            ),
                                            end: Offset.zero,
                                          ).animate(
                                            CurvedAnimation(
                                              parent: animation,
                                              curve: AppMotion.easeOut,
                                            ),
                                          ),
                                      child: child,
                                    ),
                                  ),
                              child: Text(
                                _formatHeaderDate(selectedDate, currentNow),
                                key: ValueKey(
                                  DateFormat('yyyy-MM-dd').format(selectedDate),
                                ),
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  color: context.sc.textPrimary,
                                  letterSpacing: -0.6,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            SiquePopBadge(
                              triggerKey: DateFormat(
                                'yyyy-MM-dd',
                              ).format(selectedDate),
                              animateOnMount: false,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: context.sc.accent,
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              trailing ?? const SizedBox(width: 40),
            ],
          ),
        ),

        // Carousel of 7 Day Pills with spring-popped center lens & directional slide
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Stack(
            children: [
              // Floating selection capsule anchored behind the centered day slot
              Positioned.fill(
                child: IgnorePointer(
                  child: Row(
                    children: [
                      const Spacer(flex: 3),
                      Expanded(
                        child: SiquePopBadge(
                          triggerKey: DateFormat(
                            'yyyy-MM-dd',
                          ).format(selectedDate),
                          animateOnMount: false,
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: context.sc.buttonBackground,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: context.sc.buttonBackground,
                                width: 1.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const Spacer(flex: 3),
                    ],
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                switchInCurve: AppMotion.stitchEaseOut,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  children: [
                    ...previousChildren,
                    if (currentChild != null) currentChild,
                  ],
                ),
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset(0.06 * _direction, 0.0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: Row(
                  key: ValueKey(
                    'ribbon_${DateFormat('yyyy-MM-dd').format(selectedDate)}',
                  ),
                  children: List.generate(days.length, (idx) {
                    final day = days[idx];
                    final distance = (idx - 3).abs();
                    final isSelected = _isSameDay(day, selectedDate);
                    final isToday = _isSameDay(day, currentNow);
                    final dayLabel = DateFormat(
                      'E',
                    ).format(day); // 'Mon', 'Tue'...
                    final dayNumber = day.day.toString();
                    final targetScale = isSelected
                        ? 1.04
                        : (1.0 - distance * 0.02).clamp(0.92, 1.0);
                    final targetOpacity = isSelected
                        ? 1.0
                        : (1.0 - distance * 0.07).clamp(0.75, 1.0);

                    return Expanded(
                      key: ValueKey('day_${day.year}_${day.month}_${day.day}'),
                      child: Semantics(
                        button: true,
                        selected: isSelected,
                        label:
                            '${DateFormat('EEEE, MMMM d').format(day)}${isSelected ? ', selected' : ''}${isToday ? ', today' : ''}',
                        child: SiqueBouncy(
                          scaleDown: 0.94,
                          haptic: SiqueHaptic.light,
                          onTap: () => onDateSelected(day),
                          child: AnimatedOpacity(
                            duration: disableAnimations
                                ? Duration.zero
                                : AppMotion.micro,
                            curve: AppMotion.easeOut,
                            opacity: disableAnimations ? 1.0 : targetOpacity,
                            child: AnimatedScale(
                              duration: disableAnimations
                                  ? Duration.zero
                                  : AppMotion.micro,
                              curve: AppMotion.fluidPill,
                              scale: disableAnimations ? 1.0 : targetScale,
                              child: AnimatedContainer(
                                duration: disableAnimations
                                    ? Duration.zero
                                    : AppMotion.micro,
                                curve: AppMotion.fluidPill,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                constraints: const BoxConstraints(
                                  minHeight: 54,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.transparent
                                      : (isToday
                                            ? context.sc.accentSoft
                                            : Colors.transparent),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        dayLabel,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: isToday && !isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: isSelected
                                              ? context.sc.buttonText
                                                    .withValues(alpha: 0.78)
                                              : (isToday
                                                    ? context.sc.accent
                                                    : context.sc.textSecondary),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        dayNumber,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: isSelected
                                              ? context.sc.buttonText
                                              : (isToday
                                                    ? context.sc.accent
                                                    : context.sc.textPrimary),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Container(
                                        width: 4.5,
                                        height: 4.5,
                                        decoration: BoxDecoration(
                                          color:
                                              loggedDates.contains(
                                                DateFormat(
                                                  'yyyy-MM-dd',
                                                ).format(day),
                                              )
                                              ? context.sc.accent
                                              : Colors.transparent,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
