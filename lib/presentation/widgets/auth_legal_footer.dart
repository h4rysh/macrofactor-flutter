import 'package:flutter/material.dart';
import 'package:sique/domain/legal/legal_copy.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

/// Reusable legal footer containing Privacy Policy and Medical Disclaimer dialog triggers.
class AuthLegalFooter extends StatelessWidget {
  const AuthLegalFooter({super.key});

  static void showPrivacyPolicy(BuildContext context) {
    showSiqueDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.sc.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.lgBorderRadius,
          side: BorderSide(color: context.sc.cardBorder, width: 1.0),
        ),
        title: Text(
          LegalCopy.privacyPolicyTitle,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            LegalCopy.privacyPolicyText,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: context.sc.textSecondary,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Close',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: context.sc.activeBlueText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static void showMedicalDisclaimer(BuildContext context) {
    showSiqueDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.sc.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.lgBorderRadius,
          side: BorderSide(color: context.sc.cardBorder, width: 1.0),
        ),
        title: Text(
          LegalCopy.medicalDisclaimerTitle,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            LegalCopy.medicalDisclaimerText,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: context.sc.textSecondary,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Understood',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: context.sc.activeBlueText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        TextButton(
          key: const Key('auth_privacy_policy_btn'),
          onPressed: () => showPrivacyPolicy(context),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: const Size(44, 44),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          child: Text(
            'Privacy Policy',
            style: TextStyle(
              fontSize: 12,
              color: context.sc.textSecondary,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
        Text(
          '•',
          style: TextStyle(
            color: context.sc.textSecondary,
            fontSize: 12,
          ),
        ),
        TextButton(
          key: const Key('auth_medical_disclaimer_btn'),
          onPressed: () => showMedicalDisclaimer(context),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: const Size(44, 44),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          child: Text(
            'Medical Disclaimer',
            style: TextStyle(
              fontSize: 12,
              color: context.sc.textSecondary,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }
}
