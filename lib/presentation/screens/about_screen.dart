import 'package:flutter/material.dart';
import 'package:sique/domain/legal/legal_copy.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/auth_legal_footer.dart';

/// Screen displaying app provenance, metabolic science, dataset citations, and architecture notes.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.sc.background,
      appBar: AppBar(
        title: const Text('About'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              _buildHeaderCard(context),
              const SizedBox(height: 16),
              _buildPillarTile(
                context: context,
                icon: Icons.biotech_rounded,
                color: context.sc.activeBlue,
                title: 'Adaptive Nutrition Science',
                description:
                    'Daily calorie and macro targets adapt automatically from your real weight trends and food logs—no static formulas or guesswork.',
              ),
              const SizedBox(height: 12),
              _buildPillarTile(
                context: context,
                icon: Icons.shield_rounded,
                color: context.sc.expenditure,
                title: 'Adherence-Neutral Philosophy',
                description:
                    'Targets adjust smoothly to your real progress. Sique never punishes off-plan days—every log simply helps refine your daily burn.',
              ),
              const SizedBox(height: 12),
              _buildPillarTile(
                context: context,
                icon: Icons.restaurant_rounded,
                color: context.sc.fat,
                title: 'Verified Regional & Global Food Database',
                description:
                    'Over 2,500 curated foods grounded in the Indian Food Composition Tables (NIN Hyderabad) alongside global staples, with verified macro and micronutrient profiles.',
              ),
              const SizedBox(height: 12),
              _buildPillarTile(
                context: context,
                icon: Icons.lock_outline_rounded,
                color: context.sc.trendWeight,
                title: 'Local Data Sovereignty',
                description:
                    'All nutrition entries, body weights, and profile settings stay privately on your device with zero cloud tracking.',
              ),
              const SizedBox(height: 16),
              _buildLegalSection(context),
              const SizedBox(height: 24),
              _buildFooterCard(context),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegalSection(BuildContext context) {
    return Material(
      color: context.sc.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.sc.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Semantics(
            link: true,
            label: 'Open Medical Disclaimer',
            child: ListTile(
              key: const Key('about_medical_disclaimer_btn'),
              leading: Icon(Icons.health_and_safety_outlined,
                  color: context.sc.activeBlue),
              title: Text(
                LegalCopy.medicalDisclaimerTitle,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: context.sc.textPrimary,
                ),
              ),
              subtitle: Text(
                LegalCopy.medicalDisclaimerSubtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: context.sc.textSecondary,
                ),
              ),
              trailing: Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: context.sc.textMuted),
              onTap: () => AuthLegalFooter.showMedicalDisclaimer(context),
            ),
          ),
          Divider(height: 1, indent: 56, color: context.sc.cardBorder),
          Semantics(
            link: true,
            label: 'Open Privacy Policy',
            child: ListTile(
              key: const Key('about_privacy_policy_btn'),
              leading: Icon(Icons.privacy_tip_outlined,
                  color: context.sc.activeBlue),
              title: Text(
                LegalCopy.privacyPolicyTitle,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: context.sc.textPrimary,
                ),
              ),
              subtitle: Text(
                LegalCopy.privacyPolicySubtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: context.sc.textSecondary,
                ),
              ),
              trailing: Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: context.sc.textMuted),
              onTap: () => AuthLegalFooter.showPrivacyPolicy(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [context.sc.activeBlue, context.sc.calories],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: context.sc.activeBlue.withAlpha(60),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.bolt_rounded,
              size: 38,
              color: Theme.of(context).colorScheme.onPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Sique',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.sc.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Indian Edition • Adherence-Neutral',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.sc.activeBlue,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: context.sc.cardElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.sc.cardBorder),
            ),
            child: Text(
              'v5.0.0 • Pure Paper & Obsidian',
              style: TextStyle(
                fontSize: 11,
                color: context.sc.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillarTile({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 14),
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
                    fontSize: 12,
                    color: context.sc.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        children: [
          Text(
            'MIT Open Source License',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Crafted with Flutter & Riverpod. Designed for high-performance athletic macro tracking and evidence-based nutrition.',
            style: TextStyle(
              fontSize: 11,
              color: context.sc.textMuted,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
