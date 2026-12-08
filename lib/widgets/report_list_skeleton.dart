import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Placeholder cards shown while reports are loading. They have the same
/// shape as a report card (photo, type pill, title, building) and gently
/// pulse until the data arrives.
class ReportListSkeleton extends StatefulWidget {
  const ReportListSkeleton({super.key, this.count = 5});

  /// How many placeholder cards to show.
  final int count;

  @override
  State<ReportListSkeleton> createState() => _ReportListSkeletonState();
}

class _ReportListSkeletonState extends State<ReportListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  late final Animation<double> _opacity =
      Tween<double>(begin: 0.45, end: 1).animate(_pulse);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading reports',
      child: FadeTransition(
        opacity: _opacity,
        child: ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: widget.count,
          itemBuilder: (context, i) => const _SkeletonCard(),
        ),
      ),
    );
  }
}

/// One grey card: photo square on the left, three bars on the right.
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    Widget block(double width, double height, double radius) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: colors.surfaceMuted,
            borderRadius: BorderRadius.circular(radius),
          ),
        );

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          block(80, 80, 14),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    block(64, 22, 999), // Found / Lost pill
                    const Spacer(),
                    block(40, 10, 999), // date
                  ],
                ),
                const SizedBox(height: 12),
                block(150, 14, 6), // title
                const SizedBox(height: 10),
                block(90, 12, 6), // building
              ],
            ),
          ),
        ],
      ),
    );
  }
}
