import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Frame 02 - Onboarding, shown before the first sign in.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => context.go('/sign-in'),
          child: const Text('Get started'),
        ),
      ),
    );
  }
}
