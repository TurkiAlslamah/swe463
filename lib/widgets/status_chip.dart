import 'package:flutter/material.dart';

import '../models/report.dart';
import '../theme/app_colors.dart';

/// Active / Recovered label (Feature F5).
///
/// Active is a neutral pill. Recovered uses the olive "found" colours and a
/// check mark, because the item is back with its owner.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    if (status == ReportStatus.recovered) {
      return _Pill(
        label: 'Recovered',
        icon: Icons.check,
        textColor: colors.textFound,
        iconColor: colors.found,
        background: colors.foundSubtle,
      );
    }
    return _Pill(
      label: 'Active',
      textColor: colors.textSecondary,
      background: colors.surfaceMuted,
    );
  }
}

/// "Lost" (blue) or "Found" (olive) tag with a small dot, used on report
/// cards and on the report details screen.
class ReportTypeTag extends StatelessWidget {
  const ReportTypeTag({super.key, required this.type});

  final ReportType type;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final found = type == ReportType.found;
    return _Pill(
      label: found ? 'Found' : 'Lost',
      icon: Icons.circle,
      iconSize: 7,
      textColor: found ? colors.textFound : colors.textLost,
      iconColor: found ? colors.found : colors.lost,
      background: found ? colors.foundSubtle : colors.lostSubtle,
    );
  }
}

/// A small rounded label with an optional icon in front of the text.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.textColor,
    required this.background,
    this.icon,
    this.iconColor,
    this.iconSize = 14,
  });

  final String label;
  final Color textColor;
  final Color background;
  final IconData? icon;
  final Color? iconColor;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: iconSize, color: iconColor ?? textColor),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: textColor),
          ),
        ],
      ),
    );
  }
}