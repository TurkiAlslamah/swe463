import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';
import '../widgets/campus_map.dart';

/// Frames 01-03 - Onboarding: three short pages shown on the first launch,
/// before the first sign in. Skip or Get started remembers that they were
/// seen, so next time the splash screen opens Sign In directly.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  /// shared_preferences key for "onboarding was seen".
  static const String doneKey = 'onboarding_done';

  /// True when the user already skipped or finished onboarding.
  static Future<bool> isDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(doneKey) ?? false;
  }

  /// Remembers on the phone that onboarding was seen.
  static Future<void> markDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(doneKey, true);
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    _PageInfo(
      title: 'Lost it? Post it in seconds.',
      body: 'Snap a photo, pick the building on the campus map, done. '
          'Every KFUPM student can see your report right away.',
      picture: _PostPicture(),
    ),
    _PageInfo(
      title: 'We find the match, you get it back.',
      body: 'Every new report is compared with yours. When something looks '
          'similar, we tell you why it might be yours.',
      picture: _MatchPicture(),
    ),
    _PageInfo(
      title: 'Pinned to campus. Handed over safely.',
      body: 'Every item lives on the KFUPM map. Chat in the app with '
          'verified students and meet in public spots.',
      picture: _MapPicture(),
    ),
  ];

  bool get _isLastPage => _page == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _nextPage() {
    _controller.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  /// Skip and Get started: remember the choice, then open Sign In.
  Future<void> _finish() async {
    await OnboardingScreen.markDone();
    if (!mounted) return;
    context.go('/sign-in');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        _OnboardingPage(
                          info: _pages[i],
                          index: i,
                          count: _pages.length,
                        ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: SizedBox(
                    width: double.infinity,
                    child: _isLastPage
                        ? FilledButton.icon(
                            onPressed: _finish,
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('Get started'),
                          )
                        : FilledButton(
                            onPressed: _nextPage,
                            child: const Text('Next'),
                          ),
                  ),
                ),
              ],
            ),
            if (!_isLastPage)
              Positioned(
                top: 0,
                right: 8,
                child: SafeArea(
                  child: TextButton(
                    onPressed: _finish,
                    style:
                        TextButton.styleFrom(foregroundColor: colors.onBrand),
                    child: const Text('Skip'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Text and picture of one onboarding page.
class _PageInfo {
  const _PageInfo({
    required this.title,
    required this.body,
    required this.picture,
  });

  final String title;
  final String body;
  final Widget picture;
}

/// One page: a clay panel with the picture on top, the text below.
class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.info,
    required this.index,
    required this.count,
  });

  final _PageInfo info;
  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.paddingOf(context).top;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 13,
          child: Container(
            padding: EdgeInsets.fromLTRB(20, top + 44, 20, 28),
            decoration: BoxDecoration(
              color: colors.brand,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(40)),
            ),
            // The picture is only decoration: no taps, nothing to read out.
            // FittedBox shrinks it on small phones.
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: FittedBox(fit: BoxFit.scaleDown, child: info.picture),
              ),
            ),
          ),
        ),
        Expanded(
          flex: 8,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PageDots(index: index, count: count),
                const SizedBox(height: 20),
                Text(info.title, style: text.headlineLarge),
                const SizedBox(height: 12),
                Text(
                  info.body,
                  style: text.bodyLarge?.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Small dots that show which page is open (the open one is a long pill).
class _PageDots extends StatelessWidget {
  const _PageDots({required this.index, required this.count});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      label: 'Page ${index + 1} of $count',
      child: Row(
        children: [
          for (var i = 0; i < count; i++)
            Container(
              width: i == index ? 26 : 7,
              height: 7,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: i == index
                    ? colors.brand
                    : colors.textTertiary.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
        ],
      ),
    );
  }
}

/// Page 1: a photo being taken and the report card it becomes.
/// Icons stand in for photos; the app never shows made-up pictures.
class _PostPicture extends StatelessWidget {
  const _PostPicture();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: 340,
      height: 340,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The photo being taken, slightly turned.
          Positioned(
            right: 12,
            top: 0,
            child: Transform.rotate(
              angle: 0.08,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  color: colors.surfaceMuted,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: colors.surface, width: 6),
                  boxShadow: _shadow(context),
                ),
                child: Icon(Icons.speaker, size: 96, color: colors.inverse),
              ),
            ),
          ),
          Positioned(
            left: 120,
            top: 164,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: colors.brand,
                shape: BoxShape.circle,
                border: Border.all(color: colors.onBrand, width: 2),
              ),
              child: Icon(Icons.photo_camera_outlined, color: colors.onBrand),
            ),
          ),
          // The category chip.
          Positioned(
            left: 0,
            top: 40,
            child: Transform.rotate(
              angle: -0.06,
              child: _Pill(
                icon: Icons.sell_outlined,
                label: 'Electronics',
                background: colors.inverse,
                foreground: colors.onInverse,
              ),
            ),
          ),
          // The report card that gets posted.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Transform.rotate(
              angle: -0.04,
              child: _Card(
                child: Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: colors.surfaceMuted,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child:
                          Icon(Icons.speaker, size: 36, color: colors.inverse),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _Pill(
                                icon: Icons.circle,
                                iconSize: 8,
                                label: 'Found',
                                background: colors.foundSubtle,
                                foreground: colors.textFound,
                              ),
                              const Spacer(),
                              Text('Just now', style: text.bodySmall),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text('Black speaker', style: text.titleMedium),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.place_outlined,
                                  size: 16, color: colors.textSecondary),
                              const SizedBox(width: 4),
                              Text('Library', style: text.bodySmall),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Page 2: a match alert and the match card with its reasons.
class _MatchPicture extends StatelessWidget {
  const _MatchPicture();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    Widget side(String caption, String title, Color tint, Color iconColor) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 84,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Icon(Icons.headphones, size: 40, color: iconColor),
              ),
            ),
            const SizedBox(height: 6),
            Text(caption, style: text.labelSmall),
            Text(title, style: text.titleSmall),
          ],
        ),
      );
    }

    return SizedBox(
      width: 340,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: -0.03,
            child: _Card(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: colors.accentSubtle,
                    child: Icon(Icons.join_inner, color: colors.textAccent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Possible match for your earbuds',
                            style: text.titleSmall),
                        Text(
                          'A case found in Building 22 looks like yours.',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Transform.rotate(
            angle: 0.025,
            child: _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Possible match for your report',
                      style: text.labelMedium
                          ?.copyWith(color: colors.textSecondary)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      side('You lost', 'White earbuds', colors.lostSubtle,
                          colors.textLost),
                      const SizedBox(width: 12),
                      side('Found in Building 22', 'Earbuds case',
                          colors.foundSubtle, colors.textFound),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _Pill(
                        icon: Icons.sell_outlined,
                        label: 'Same category',
                        background: colors.surfaceMuted,
                        foreground: colors.textSecondary,
                      ),
                      _Pill(
                        icon: Icons.apartment,
                        label: 'Same building',
                        background: colors.surfaceMuted,
                        foreground: colors.textSecondary,
                      ),
                      _Pill(
                        icon: Icons.calendar_today_outlined,
                        label: '1 day apart',
                        background: colors.surfaceMuted,
                        foreground: colors.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _ButtonShape(label: "It's mine", filled: true),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: _ButtonShape(label: 'Not mine', filled: false),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Page 3: the real campus map with a few pins and a chat message.
class _MapPicture extends StatelessWidget {
  const _MapPicture();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: 340,
      height: 350,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 6,
            right: 6,
            top: 14,
            height: 300,
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(30),
                boxShadow: _shadow(context),
              ),
              padding: const EdgeInsets.all(6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: CampusMap(
                  focusBuildingId: 'library',
                  zoom: 1.3,
                  interactive: false,
                  highlights: const {'library': MapHighlight.brand},
                  // Pins sit a little above the building names.
                  pins: [
                    CampusMapPin(
                      buildingId: 'library',
                      offset: const Offset(0, -16),
                      child: MapPinMarker(color: colors.brand, icon: Icons.key),
                    ),
                    CampusMapPin(
                      buildingId: '7',
                      offset: const Offset(0, -12),
                      child: MapPinMarker(
                        color: colors.found,
                        icon: Icons.account_balance_wallet_outlined,
                        size: 34,
                      ),
                    ),
                    CampusMapPin(
                      buildingId: '9',
                      offset: const Offset(0, -12),
                      child: MapPinMarker(
                        color: colors.lost,
                        icon: Icons.phone_iphone,
                        size: 34,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: _Pill(
              icon: Icons.verified_user_outlined,
              label: 'KFUPM verified only',
              background: colors.surface,
              foreground: colors.textPrimary,
              iconColor: colors.textBrand,
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(4),
                  bottomRight: Radius.circular(18),
                ),
                border: Border.all(color: colors.border),
                boxShadow: _shadow(context),
              ),
              child: Text('Meet at the library desk at 1 pm?',
                  style: text.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft shadow under the floating cards of the pictures.
List<BoxShadow> _shadow(BuildContext context) => [
      BoxShadow(
        color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.18),
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ];

/// White rounded card used in the pictures.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.border),
        boxShadow: _shadow(context),
      ),
      child: child,
    );
  }
}

/// Small rounded label with an icon.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    this.iconColor,
    this.iconSize = 15,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final Color? iconColor;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: iconColor ?? foreground),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}

/// Looks like a button inside a picture (the pictures cannot be tapped).
class _ButtonShape extends StatelessWidget {
  const _ButtonShape({required this.label, required this.filled});

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? colors.brand : colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: filled ? null : Border.all(color: colors.borderStrong),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: filled ? colors.onBrand : colors.textPrimary,
            ),
      ),
    );
  }
}
