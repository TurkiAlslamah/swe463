import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import 'onboarding_screen.dart';

/// Frame 00 - Splash. Shows the Laqait brand for a moment when the app
/// starts, then opens Home (saved session), Onboarding (first launch) or
/// Sign In.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// How long the brand stays on screen.
  static const Duration showFor = Duration(milliseconds: 1200);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(SplashScreen.showFor, _openNextScreen);
  }

  @override
  void dispose() {
    // If the splash closes early, the timer must not fire afterwards.
    _timer?.cancel();
    super.dispose();
  }

  /// Signed in -> Home. Otherwise Onboarding the first time, then Sign In.
  Future<void> _openNextScreen() async {
    if (!mounted) return;
    if (context.read<AuthProvider>().isSignedIn) {
      context.go('/home');
      return;
    }
    final seen = await OnboardingScreen.isDone();
    // The screen may have closed while shared_preferences was reading.
    if (!mounted) return;
    context.go(seen ? '/sign-in' : '/onboarding');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final onBrand = colors.onBrand;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.brand,
        body: SafeArea(
          child: Column(
            children: [
              const Spacer(),
              // The logo fades and grows in a little when the app opens.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
                ),
                child: const _Brand(),
              ),
              const Spacer(),
              const _ProgressDots(),
              const SizedBox(height: 20),
              Text(
                'Every lost thing has a way back.',
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: onBrand),
              ),
              const SizedBox(height: 12),
              Text(
                'Lost & found at KFUPM',
                textAlign: TextAlign.center,
                style: text.bodySmall
                    ?.copyWith(color: onBrand.withValues(alpha: 0.75)),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

/// App icon, the "laqait" word and the Arabic name.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final shadow = Theme.of(context).colorScheme.shadow;

    // Screen readers say "Laqait" once instead of reading every piece.
    return Semantics(
      label: 'Laqait',
      child: ExcludeSemantics(
        child: Column(
          children: [
            Container(
              width: 116,
              height: 116,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.brand,
                borderRadius: BorderRadius.circular(30),
                border:
                    Border.all(color: colors.onBrand.withValues(alpha: 0.3)),
                boxShadow: [
                  BoxShadow(
                    color: shadow.withValues(alpha: 0.25),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: LaqaitMark(
                size: 72,
                color: colors.onBrand,
                holeColor: colors.brand,
              ),
            ),
            const SizedBox(height: 20),
            const _Wordmark(),
            const SizedBox(height: 4),
            Text(
              'لقيت',
              style: text.headlineMedium?.copyWith(
                color: colors.onBrand.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "laqait" in white with the dot of the i in the accent colour.
/// The i is a dotless "ı" and the dot is a small circle on top of it.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = Theme.of(context).textTheme.displayLarge?.copyWith(
          color: colors.onBrand,
          fontSize: 46,
          fontWeight: FontWeight.w700,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text('laqa', style: style),
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Text('ı', style: style),
            Positioned(
              top: 6,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: colors.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
        Text('t', style: style),
      ],
    );
  }
}

/// Three dots that light up one by one while the splash is shown.
class _ProgressDots extends StatelessWidget {
  const _ProgressDots();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: SplashScreen.showFor,
      builder: (context, t, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t >= i / 3
                    ? colors.accent
                    : colors.onBrand.withValues(alpha: 0.3),
              ),
            ),
        ],
      ),
    );
  }
}

/// The Laqait logo: a map pin with a small arch (a doorway) in its head.
///
/// It is the Material pin icon with an arch-shaped box drawn over the
/// round hole of the icon, so the app needs no image file. [holeColor]
/// should be the colour behind the pin, so the arch looks cut out.
class LaqaitMark extends StatelessWidget {
  const LaqaitMark({
    super.key,
    this.size = 48,
    required this.color,
    required this.holeColor,
  });

  final double size;
  final Color color;
  final Color holeColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Icon(Icons.location_on, size: size, color: color),
          // The icon's hole is a circle centred at 50% / 37.5% of its box.
          Positioned(
            left: size * 0.39,
            top: size * 0.265,
            width: size * 0.22,
            height: size * 0.27,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: holeColor,
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(size * 0.11)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
