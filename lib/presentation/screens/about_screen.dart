import 'package:flutter/material.dart';
import 'package:sique/domain/constants/app_metadata.dart';
import 'package:sique/domain/legal/legal_copy.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/auth_legal_footer.dart';
import 'package:sique/presentation/widgets/sique_logo_mark.dart';
import 'package:sique/presentation/widgets/sique_secondary_controls.dart';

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
                _buildHeaderCard(context),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: context.sc.cardSurface,
                    borderRadius: AppRadii.lgBorderRadius,
                    border: Border.all(color: context.sc.cardBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      _buildPillarRow(
                        context: context,
                        icon: Icons.biotech_rounded,
                        title: 'Adaptive Nutrition Science',
                        description:
                            'Targets adapt from your real weight trends and food logs.',
                      ),
                      Divider(
                        height: 1,
                        indent: 52,
                        color: context.sc.cardBorder,
                      ),
                      _buildPillarRow(
                        context: context,
                        icon: Icons.shield_rounded,
                        title: 'Adherence-Neutral',
                        description:
                            'No food guilt. Off-plan days simply refine your burn.',
                      ),
                      Divider(
                        height: 1,
                        indent: 52,
                        color: context.sc.cardBorder,
                      ),
                      _buildPillarRow(
                        context: context,
                        icon: Icons.restaurant_rounded,
                        title: 'Verified Food Database',
                        description:
                            '${AppMetadata.catalogCountLabel} Indian & global foods (NIN IFCT 2017).',
                      ),
                      Divider(
                        height: 1,
                        indent: 52,
                        color: context.sc.cardBorder,
                      ),
                      _buildPillarRow(
                        context: context,
                        icon: Icons.lock_outline_rounded,
                        title: 'Local-First Privacy',
                        description:
                            'Stored on your device with optional private cloud sync and no ad tracking.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildLegalSection(context),
                const SizedBox(height: 20),
                _buildFooterCard(context),
                const SizedBox(height: 32),
              ],
            ),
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
            child: SiqueSettingsRow(
              key: const Key('about_medical_disclaimer_btn'),
              leading: Icon(
                Icons.health_and_safety_outlined,
                color: context.sc.accent,
              ),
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
                style: TextStyle(fontSize: 12, color: context.sc.textSecondary),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 14,
                color: context.sc.textMuted,
              ),
              onTap: () => AuthLegalFooter.showMedicalDisclaimer(context),
            ),
          ),
          Divider(height: 1, indent: 56, color: context.sc.cardBorder),
          Semantics(
            link: true,
            label: 'Open Privacy Policy',
            child: SiqueSettingsRow(
              key: const Key('about_privacy_policy_btn'),
              leading: Icon(
                Icons.privacy_tip_outlined,
                color: context.sc.accent,
              ),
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
                style: TextStyle(fontSize: 12, color: context.sc.textSecondary),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 14,
                color: context.sc.textMuted,
              ),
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
          const SiqueLogoMark(size: 64),
          const SizedBox(height: 14),
          Text(
            'Sique',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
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
              color: context.sc.accent,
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
              AppMetadata.versionBadge,
              style: TextStyle(fontSize: 11, color: context.sc.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillarRow({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 22, color: context.sc.accent),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: context.sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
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
            'Built with Flutter & Riverpod for evidence-based nutrition.',
            style: TextStyle(
              fontSize: 11,
              color: context.sc.textMuted,
              height: 1.35,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
