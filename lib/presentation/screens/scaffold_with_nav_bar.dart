import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/services/notification_schedule_planner.dart';
import '../providers/food_log_providers.dart';
import '../providers/notification_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/app_lifecycle_sync_observer.dart';
import '../widgets/sique_bouncy.dart';
import '../widgets/sique_container_route.dart';
import '../widgets/sique_morph_icon.dart';
import '../widgets/sique_sheet_depth_host.dart';
import '../widgets/sique_snackbar_helper.dart';
import 'dashboard_screen.dart';
import 'food_log_screen.dart';
import 'food_search_screen.dart';
import 'more_screen.dart';
import 'quick_actions_sheet.dart';
import 'strategy_screen.dart';
import 'weight_log_modal.dart';

/// Authentic Sique 5-destination Scaffold with Center Action Button.
/// Elevated with frosted floating dock chrome, animated tab indicator pill,
/// and responsive spring micro-interactions.
class ScaffoldWithNavBar extends StatefulWidget {
  const ScaffoldWithNavBar({super.key});

  @override
  State<ScaffoldWithNavBar> createState() => _ScaffoldWithNavBarState();
}

class _ScaffoldWithNavBarState extends State<ScaffoldWithNavBar>
    with SingleTickerProviderStateMixin {
  // Index 0: Dashboard (Insights & Focus Tile)
  // Index 1: Food Log (Hourly timeline & Date carousel - Authentic Default)
  // Index 2: Strategy
  // Index 3: More
  int _currentIndex = 1;
  int? _exitingIndex;
  int _tabDirection = 1;
  bool _quickActionsOpen = false;
  final GlobalKey _fabKey = GlobalKey();
  late final AnimationController _tabController;
  late final CurvedAnimation _tabCurve;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _tabController =
        AnimationController(vsync: this, duration: AppMotion.normal, value: 1.0)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed &&
                _exitingIndex != null &&
                mounted) {
              setState(() => _exitingIndex = null);
            }
          });
    _tabCurve = CurvedAnimation(
      parent: _tabController,
      curve: AppMotion.stitchEaseOut,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        try {
          ProviderScope.containerOf(
            context,
            listen: false,
          ).read(defaultFoodBrowseProvider);
        } catch (_) {
          // Best-effort speculative warmup; FoodSearchScreen handles errors explicitly.
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations && _tabController.isAnimating) {
      _tabController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _tabCurve.dispose();
    _tabController.dispose();
    super.dispose();
  }

  late final List<Widget> _screens = [
    DashboardScreen(
      onNavigateToStrategy: () => _onTabSelected(2),
      onNavigateToFoodLog: () => _onTabSelected(1),
    ),
    const FoodLogScreen(),
    const StrategyScreen(),
    const MoreScreen(),
  ];

  void _switchToTab(int index) {
    dismissSiqueSnackBars();
    setState(() {
      _tabDirection = index > _currentIndex ? 1 : -1;
      _exitingIndex = _disableAnimations ? null : _currentIndex;
      _currentIndex = index;
    });
    if (_disableAnimations) {
      _tabController.value = 1.0;
    } else {
      _tabController.forward(from: 0.0);
    }
  }

  void _handleNotificationRoute(SiqueNotificationRoute route) {
    if (!mounted) return;
    switch (route) {
      case SiqueNotificationRoute.weighIn:
        unawaited(WeightLogModal.show(context));
      case SiqueNotificationRoute.foodSearch:
        _switchToTab(1);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).push(FoodSearchScreen.route());
        });
      case SiqueNotificationRoute.weeklyCheckIn:
        _switchToTab(2);
      case SiqueNotificationRoute.foodLog:
        _switchToTab(1);
    }
  }

  void _onTabSelected(int index) {
    if (_currentIndex != index) {
      AppHaptics.selectionClick();
      _switchToTab(index);
    }
  }

  Future<void> _openQuickActions(BuildContext context) async {
    if (_quickActionsOpen) return;
    setState(() => _quickActionsOpen = true);
    final fabContext = _fabKey.currentContext;
    final Offset? fabOrigin = fabContext == null
        ? null
        : SiqueContainerRoute.rectOf(fabContext)?.center;
    try {
      await QuickActionsSheet.show(context, origin: fabOrigin);
    } finally {
      if (mounted) setState(() => _quickActionsOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppLifecycleSyncObserver(
      child: _NotificationDeepLinkListener(
        onNavigate: _handleNotificationRoute,
        child: PopScope(
          canPop: _currentIndex == 1,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            if (_currentIndex != 1) {
              AppHaptics.lightImpact();
              _switchToTab(1);
            }
          },
          child: SiqueSheetDepthHost(
            child: Scaffold(
              extendBody: true,
              backgroundColor: context.sc.background,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  for (int i = 0; i < _screens.length; i++)
                    _buildTabPage(context, index: i, child: _screens[i]),
                ],
              ),
              bottomNavigationBar: SafeArea(
                top: false,
                bottom: true,
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    boxShadow: Theme.of(context).brightness == Brightness.light
                        ? const [
                            BoxShadow(
                              color: Color(0x0F000000),
                              blurRadius: 4,
                              offset: Offset(0, 2),
                            ),
                            BoxShadow(
                              color: Color(0x0C000000),
                              blurRadius: 12,
                              spreadRadius: -2,
                              offset: Offset(0, 6),
                            ),
                          ]
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.55),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                            BoxShadow(
                              color: context.sc.cardShadow,
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                  ),
                  child: RepaintBoundary(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: context.sc.dockBackground,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            border: Border.all(
                              color: context.sc.dockBorder,
                              width: 1,
                            ),
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 58),
                            child: Row(
                              children: [
                                // 1. Dashboard Tab
                                _buildNavItem(
                                  index: 0,
                                  icon: Icons.grid_view_outlined,
                                  selectedIcon: Icons.grid_view_rounded,
                                  label: 'Dashboard',
                                ),

                                // 2. Log Tab
                                _buildNavItem(
                                  index: 1,
                                  icon: Icons.restaurant_menu_rounded,
                                  selectedIcon: Icons.restaurant_rounded,
                                  label: 'Food Log',
                                ),

                                // 3. Center Floating Action Button (+)
                                // Fixed 56dp slot so the 4 labeled tabs get generous width
                                SizedBox(
                                  width: 56,
                                  child: Center(
                                    heightFactor: 1.0,
                                    child: Semantics(
                                      button: true,
                                      label: 'Open quick actions menu',
                                      hint:
                                          'Long press to search food directly',
                                      onTap: () {
                                        AppHaptics.mediumImpact();
                                        _openQuickActions(context);
                                      },
                                      onLongPress: () {
                                        AppHaptics.heavyImpact();
                                        Navigator.push(
                                          context,
                                          FoodSearchScreen.route(),
                                        );
                                      },
                                      child: ExcludeSemantics(
                                        child: SiqueBouncy(
                                          haptic: SiqueHaptic.medium,
                                          hapticOnPressDown: true,
                                          scaleDown: 0.92,
                                          onTap: () {
                                            _openQuickActions(context);
                                          },
                                          onLongPress: () {
                                            Navigator.push(
                                              context,
                                              FoodSearchScreen.route(),
                                            );
                                          },
                                          child: KeyedSubtree(
                                            key: _fabKey,
                                            child: Container(
                                              key: const Key(
                                                'center_action_fab',
                                              ),
                                              width: 48,
                                              height: 48,
                                              decoration: BoxDecoration(
                                                color:
                                                    context.sc.buttonBackground,
                                                shape: BoxShape.circle,
                                                boxShadow: [
                                                  BoxShadow(
                                                    color:
                                                        context.sc.cardShadow,
                                                    blurRadius: 12,
                                                    offset: const Offset(0, 4),
                                                  ),
                                                ],
                                              ),
                                              child: AnimatedScale(
                                                scale: _quickActionsOpen
                                                    ? 0.92
                                                    : 1.0,
                                                duration:
                                                    MediaQuery.disableAnimationsOf(
                                                      context,
                                                    )
                                                    ? Duration.zero
                                                    : AppMotion.fast,
                                                curve: AppMotion.stitchSpring,
                                                child: AnimatedRotation(
                                                  turns: _quickActionsOpen
                                                      ? 0.125
                                                      : 0.0,
                                                  duration:
                                                      MediaQuery.disableAnimationsOf(
                                                        context,
                                                      )
                                                      ? Duration.zero
                                                      : AppMotion.fast,
                                                  curve: AppMotion.stitchSpring,
                                                  child: Icon(
                                                    Icons.add_rounded,
                                                    color:
                                                        context.sc.buttonText,
                                                    size: 28,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // 4. Strategy Tab
                                _buildNavItem(
                                  index: 2,
                                  icon: Icons.hub_outlined,
                                  selectedIcon: Icons.hub_rounded,
                                  label: 'Strategy',
                                ),

                                // 5. More Tab
                                _buildNavItem(
                                  index: 3,
                                  icon: Icons.more_horiz_outlined,
                                  selectedIcon: Icons.more_horiz_rounded,
                                  label: 'More',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabPage(
    BuildContext context, {
    required int index,
    required Widget child,
  }) {
    final isActive = _currentIndex == index;
    final isExiting = _exitingIndex == index && !isActive;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final shouldBeOffstage = !isActive && (!isExiting || disableAnimations);

    final Animation<double> opacity =
        disableAnimations || (!isActive && !isExiting)
        ? AlwaysStoppedAnimation<double>(isActive ? 1.0 : 0.0)
        : isActive
        ? _tabCurve
        : Tween<double>(begin: 1.0, end: 0.0).animate(_tabCurve);

    final Widget animatedChild = disableAnimations || (!isActive && !isExiting)
        ? child
        : AnimatedBuilder(
            animation: _tabCurve,
            child: child,
            builder: (context, child) {
              final t = _tabCurve.value;
              final dx = isActive
                  ? (1.0 - t) * 18.0 * _tabDirection
                  : -t * 14.0 * _tabDirection;
              final scale = isActive ? 0.985 + (0.015 * t) : 1.0 - (0.015 * t);
              return Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(scale: scale, child: child),
              );
            },
          );

    return Offstage(
      offstage: shouldBeOffstage,
      child: ExcludeFocus(
        excluding: !isActive,
        child: ExcludeSemantics(
          excluding: !isActive,
          child: IgnorePointer(
            ignoring: !isActive,
            child: FadeTransition(
              opacity: opacity,
              child: TickerMode(enabled: isActive, child: animatedChild),
            ),
          ),
        ),
      ),
    );
  }

  static ({double selectedScale, double rotationTurns}) _tabChoreography(
    int index,
  ) => switch (index) {
    0 => (selectedScale: 1.08, rotationTurns: 0.0),
    1 => (selectedScale: 1.06, rotationTurns: 0.011),
    2 => (selectedScale: 1.06, rotationTurns: 0.033),
    _ => (selectedScale: 1.06, rotationTurns: 0.0),
  };

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    IconData? selectedIcon,
    required String label,
  }) {
    final sc = context.sc;
    final isSelected = _currentIndex == index;
    final color = isSelected ? sc.accent : sc.textSecondary;
    final effectiveIcon = (isSelected && selectedIcon != null)
        ? selectedIcon
        : icon;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration = disableAnimations ? Duration.zero : AppMotion.micro;
    final pillDuration = disableAnimations ? Duration.zero : AppMotion.fast;
    final choreography = _tabChoreography(index);

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        onTap: () => _onTabSelected(index),
        child: ExcludeSemantics(
          child: SiqueBouncy(
            enableHaptics: false,
            scaleDown: 0.97,
            onTap: () => _onTabSelected(index),
            child: AnimatedContainer(
              duration: pillDuration,
              curve: AppMotion.fluidPill,
              margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected
                    ? (Theme.of(context).brightness == Brightness.dark
                          ? sc.cardElevated
                          : sc.accentSoft)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                border: isSelected
                    ? Border.all(
                        color: sc.accent.withValues(alpha: 0.38),
                        width: 1,
                      )
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSlide(
                    offset: Offset(0, isSelected ? -0.10 : 0.0),
                    duration: pillDuration,
                    curve: AppMotion.stitchSpring,
                    child: AnimatedScale(
                      scale: isSelected ? choreography.selectedScale : 1.0,
                      duration: pillDuration,
                      curve: AppMotion.stitchSpring,
                      child: SiqueMorphIcon(
                        icon: effectiveIcon,
                        color: color,
                        size: 20,
                        duration: animDuration,
                        rotationTurns: choreography.rotationTurns,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  AnimatedDefaultTextStyle(
                    duration: animDuration,
                    style: AppTypography.labelSmall.copyWith(
                      fontSize: 11,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: color,
                      letterSpacing: -0.1,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, maxLines: 1, softWrap: false),
                    ),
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

/// Lightweight Riverpod wrapper inside [ScaffoldWithNavBar] that listens for
/// tapped local notification deep-links without changing the scaffold's type.
class _NotificationDeepLinkListener extends ConsumerStatefulWidget {
  const _NotificationDeepLinkListener({
    required this.onNavigate,
    required this.child,
  });

  final void Function(SiqueNotificationRoute route) onNavigate;
  final Widget child;

  @override
  ConsumerState<_NotificationDeepLinkListener> createState() =>
      _NotificationDeepLinkListenerState();
}

class _NotificationDeepLinkListenerState
    extends ConsumerState<_NotificationDeepLinkListener> {
  StreamSubscription<SiqueNotificationRoute>? _sub;

  @override
  void initState() {
    super.initState();
    final service = ref.read(notificationServiceProvider);
    _sub = service.routeStream.listen((route) {
      if (mounted) widget.onNavigate(route);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pending = service.consumePendingRoute();
      if (pending != null) widget.onNavigate(pending);
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
