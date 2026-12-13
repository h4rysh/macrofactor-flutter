import 'package:flutter/material.dart';
import 'package:sique/presentation/screens/onboarding/auth_gate_screen.dart';
import 'package:sique/presentation/screens/onboarding/onboarding_flow_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/presentation/widgets/sique_illustrations.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// First-launch Welcome Screen introducing Sique's Adherence-Neutral philosophy.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final headerBadge = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [context.sc.calories, context.sc.caloriesSecondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: AppRadii.mdBorderRadius,
            boxShadow: [
              BoxShadow(
                color: context.sc.calories.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            Icons.bolt_rounded,
            color: Theme.of(context).colorScheme.onPrimary,
            size: 26,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          'SIQUE',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.0,
            color: context.sc.textPrimary,
          ),
        ),
      ],
    );

    final heroTitle = Text(
      'Smarter Nutrition.\nZero Guilt.',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: -0.5,
        color: context.sc.textPrimary,
      ),
    );

    final heroSubtitle = Text(
      'Sique reverse-engineers your metabolism and dynamically adapts your targets — no matter what you eat.',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 15,
        color: context.sc.textSecondary,
        height: 1.4,
      ),
    );

    final primaryCta = SiqueTonalCard(
      key: const Key('welcome_configure_strategy_btn'),
      semanticLabel: 'Build my strategy — 2 minutes',
      onTap: () {
        AppHaptics.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const OnboardingFlowScreen(),
          ),
        );
      },
      backgroundColor: context.sc.buttonBackground,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Build my strategy — 2 min',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: context.sc.buttonText,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_rounded,
              color: context.sc.buttonText,
              size: 20,
            ),
          ],
        ),
      ),
    );

    final secondaryCta = TextButton(
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const AuthGateScreen(),
          ),
        );
      },
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 8),
      ),
      child: Text(
        'Already have an account? Sign in',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: context.sc.textSecondary,
        ),
      ),
    );

    return Scaffold(
      backgroundColor: context.sc.background,
      body: SafeArea(
        child: Column(
          children: [
            // Scrollable feature highlights
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                children: [
                  const SizedBox(height: 24),
                  headerBadge,
                  const SizedBox(height: 28),
                  Center(
                    child: Container(
                      width: 112,
                      height: 112,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: context.sc.cardElevated,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: context.sc.cardBorder,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: context.sc.cardShadow,
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: SiqueMetabolicOrbIllustration(size: 84),
                      ),
                    ),
                  ),
                  heroTitle,
                  const SizedBox(height: 10),
                  heroSubtitle,
                  const SizedBox(height: 20),

                  // Feature 1
                  _FeatureTile(
                    icon: Icons.favorite_border_rounded,
                    iconColor: context.sc.calories,
                    title: 'Adherence-Neutral Coaching',
                    description:
                        'No guilt, no red numbers, no streaks. Eat more or less than planned, and the algorithm adapts without judgment.',
                  ),
                  const SizedBox(height: 16),

                  // Feature 2: Live Mini Preview Card (Expenditure Curve + Macro Ring)
                  const _LiveMiniPreviewCard(),
                  const SizedBox(height: 16),

                  // Feature 3
                  _FeatureTile(
                    icon: Icons.tune_rounded,
                    iconColor: context.sc.carbs,
                    title: 'Strategic Day Calorie Shifting',
                    description:
                        'Shift carbs and calories into heavy workout days while keeping weekly energy balance invariant.',
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),

            // Pinned Frosted Bottom Bar (CTA never scrolls away)
            SiqueFrostedChrome(
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(width: double.infinity, child: primaryCta),
                      const SizedBox(height: 6),
                      secondaryCta,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveMiniPreviewCard extends StatelessWidget {
  const _LiveMiniPreviewCard();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label:
          'Adaptive Daily Targets preview showing calorie and macro target rings',
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.sc.cardSurface,
          borderRadius: AppRadii.lgBorderRadius,
          border: Border.all(color: context.sc.cardBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: context.sc.cardShadow,
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: context.sc.expenditure.withValues(alpha: 0.12),
                    borderRadius: AppRadii.mdBorderRadius,
                  ),
                  child: Icon(
                    Icons.trending_up_rounded,
                    color: context.sc.expenditure,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Adaptive Daily Targets',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.sc.cardElevated,
                borderRadius: AppRadii.mdBorderRadius,
              ),
              child: Row(
                children: [
                  // Mini Macro Ring
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: CustomPaint(
                      painter: _MiniMacroRingPainter(sc: context.sc),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Expenditure Curve & Stats
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                '2,420 kcal/day',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: context.sc.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '±28 kcal conf.',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: context.sc.expenditure,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        // Mini Curve Canvas
                        SizedBox(
                          height: 20,
                          child: CustomPaint(
                            size: const Size(double.infinity, 20),
                            painter: _MiniCurvePainter(sc: context.sc),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Your daily targets adapt automatically from your weight trends and food logs.',
              style: TextStyle(
                fontSize: 12,
                color: context.sc.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMacroRingPainter extends CustomPainter {
  const _MiniMacroRingPainter({required this.sc});

  final SiqueColors sc;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 3;
    final bgPaint = Paint()
      ..color = sc.cardBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawCircle(center, radius, bgPaint);

    final fgPaint = Paint()
      ..color = sc.calories
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.5;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.57,
      4.2,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniCurvePainter extends CustomPainter {
  const _MiniCurvePainter({required this.sc});

  final SiqueColors sc;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = sc.expenditure
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final path = Path();
    path.moveTo(0, size.height * 0.7);
    path.cubicTo(
      size.width * 0.3,
      size.height * 0.8,
      size.width * 0.6,
      size.height * 0.2,
      size.width,
      size.height * 0.35,
    );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: context.sc.cardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: context.sc.cardShadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: AppRadii.mdBorderRadius,
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.sc.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
