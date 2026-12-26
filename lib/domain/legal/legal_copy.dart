/// Centralized single source of truth for all legal copy across Sique.
/// Includes Privacy Policy, Medical Disclaimer, Terms of Service, and related notices.
class LegalCopy {
  const LegalCopy._();

  // --- Privacy Policy ---
  static const String privacyPolicyTitle = 'Privacy Policy';
  static const String privacyPolicySubtitle =
      'Local-first storage, authentication & privacy';

  static const String privacyPolicyText =
      'Sique prioritizes your data privacy and security.\n\n'
      '1. Data Collection & Local Storage:\n'
      'All your nutritional intake, body weight metrics, body measurements, and personal health data '
      'are stored locally in a private SQLite database protected by Android application sandboxing '
      'and hardware-backed File-Based Encryption (FBE).\n\n'
      '2. Cloud Authentication, Sync & Diagnostics:\n'
      'When you sign in with Google, your identity is authenticated securely via Firebase Auth and '
      'your nutrition entries, weight records, body measurements, workouts, and profile settings are '
      'synced to your private owner-scoped Cloud Firestore subtree for multi-device backup and restore. '
      'Release builds also send crash diagnostics via Firebase Crashlytics to improve app stability. '
      'We do not sell or monetize your personal nutrition or health data.\n\n'
      '3. Google Health Connect Integration:\n'
      'When enabled, Sique reads body weight readings, daily step counts, and exercise sessions '
      'locally from Android Health Connect (plus optional opt-in nutrition summary write-back). '
      'Sique does not read sleep data from Health Connect.\n\n'
      '4. Account Deletion & Data Wipe:\n'
      'You may permanently delete your account at any time from Settings. '
      'Deleting your account permanently wipes your Cloud Firestore subtree, deletes your authentication '
      'profile, and clears all on-device databases.';

  // --- Medical Disclaimer ---
  static const String medicalDisclaimerTitle = 'Medical Disclaimer';
  static const String medicalDisclaimerSubtitle =
      'Safety notices, nutrition guidelines & liability';

  static const String medicalDisclaimerText =
      'Important Health & Safety Notice:\n\n'
      '1. Informational Purposes Only:\n'
      'Sique is an automated fitness and nutritional tracking tool. It does not provide medical advice, '
      'diagnosis, or treatment plans.\n\n'
      '2. Consult Healthcare Professionals:\n'
      'Always consult a physician or licensed healthcare provider before making significant adjustments to your diet, '
      'calorie intake, macronutrient distribution, or starting an intensive physical exercise regimen.\n\n'
      '3. Assumption of Risk:\n'
      'By using Sique, you acknowledge that participation in exercise programs and dietary modifications carries '
      'inherent risks, and you do so voluntarily.';

  // --- Onboarding Medical Disclaimer ---
  static const String onboardingNoticeTitle = 'Health & Safety Notice';
  static const String onboardingNoticeSubtitle =
      'Please review and acknowledge Sique\'s clinical disclaimer before activating your program.';
  static const String onboardingDisclaimerBody =
      '1. Not Medical Advice:\n'
      'Sique is an automated algorithmic tracking and nutritional estimation tool. It does not provide medical diagnosis, treatment, or clinical nutrition therapy.\n\n'
      '2. Physician Consultation:\n'
      'Always consult a qualified healthcare physician or registered clinical dietitian before starting an intensive dietary deficit, surplus, or high-volume resistance training regimen.\n\n'
      '3. Personal Health Responsibility:\n'
      'If you experience faintness, dizzy spells, severe fatigue, or gastrointestinal distress, discontinue the program and seek immediate medical evaluation.';
  static const String onboardingDisclaimerAgreement =
      'I have read, understood, and agree to the Health & Medical Disclaimer.';

  // --- Terms of Service ---
  static const String termsTitle = 'Terms of Service';
  static const String termsSubtitle =
      'Usage terms, user obligations & liability limitations';

  static const String termsText =
      'Terms of Service:\n\n'
      '1. Acceptance of Terms:\n'
      'By accessing or using Sique, you agree to be bound by these Terms of Service. '
      'If you do not agree to these terms, do not use the application.\n\n'
      '2. Health & Fitness Information:\n'
      'All recommendations, estimates, and data provided by Sique are for personal '
      'informational purposes only and do not constitute medical or healthcare advice.\n\n'
      '3. Data Storage & Sync:\n'
      'Your data is stored locally in SQLite for offline access. When you sign in with Google, '
      'your records are also synced to your private Cloud Firestore account so you can restore across devices. '
      'You remain responsible for managing your account credentials and any exported backups.\n\n'
      '4. Limitation of Liability:\n'
      'To the maximum extent permitted by applicable law, Sique and its contributors '
      'shall not be liable for any direct, indirect, incidental, or consequential damages '
      'resulting from the use of this software.';
}
