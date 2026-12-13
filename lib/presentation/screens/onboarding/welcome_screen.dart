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
    final heroTitle = Text(
      'Smarter Nutrition.\nZero Guilt.',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.15,
        letterSpacing: -0.4,
        color: context.sc.textPrimary,
      ),
    );

    final heroSubtitle = Text(
      'Sique adapts your daily targets from your weight trends and food logs — no streaks, no judgment.',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 14,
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
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      margin: const EdgeInsets.only(bottom: 18),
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
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: SiqueMetabolicOrbIllustration(size: 56),
                      ),
                    ),
                  ),
                  heroTitle,
                  const SizedBox(height: 10),
                  heroSubtitle,
                  const SizedBox(height: 24),

                  // Feature 1
                  _FeatureTile(
                    icon: Icons.favorite_border_rounded,
                    iconColor: context.sc.calories,
                    title: 'Adherence-Neutral Coaching',
                    description: 'Objective feedback without alarmist alerts',
                  ),
                  const SizedBox(height: 12),

                  // Feature 2
                  _FeatureTile(
                    icon: Icons.trending_up_rounded,
                    iconColor: context.sc.expenditure,
                    title: 'Adaptive Daily Targets',
                    description: 'Calibrated weekly to your metabolic rate',
                  ),
                  const SizedBox(height: 12),

                  // Feature 3
                  _FeatureTile(
                    icon: Icons.tune_rounded,
                    iconColor: context.sc.carbs,
                    title: 'Strategic Calorie Shifting',
                    description: 'Flexible intake across high and low days',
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: context.sc.cardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: context.sc.cardShadow,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: AppRadii.mdBorderRadius,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.sc.textSecondary,
                    height: 1.3,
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
