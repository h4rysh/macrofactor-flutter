import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/app_providers.dart';
import '../../providers/ui_query_providers.dart';
import '../scaffold_with_nav_bar.dart';
import 'auth_gate_screen.dart';
import 'onboarding_flow_screen.dart';
import 'welcome_screen.dart';

/// Top-level router determining whether to display the first-launch onboarding flow
/// or navigate straight into the main authenticated dashboard.
class OnboardingCoordinator extends ConsumerWidget {
  const OnboardingCoordinator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    final onboardingState = ref.watch(onboardingStateProvider);

    if (onboardingState.isCompleted) {
      return authState.isAuthenticated
          ? const ScaffoldWithNavBar()
          : const AuthGateScreen();
    }

    final savedStep = onboardingState.savedStep;
    if (savedStep >= 24) {
      return authState.isAuthenticated
          ? const ScaffoldWithNavBar()
          : const AuthGateScreen();
    }
    if (savedStep > 0) {
      return OnboardingFlowScreen(initialStep: savedStep);
    }

    return const WelcomeScreen();
  }
}
