import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/report.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import 'report_photo.dart';
import 'status_chip.dart';

/// One report in a list (Home, Search, Saved Reports, My Account and the
/// campus map sheet): photo on the left, then the Lost/Found tag (when
/// [showType] is true), the title and "building · date".
/// [trailing] is shown on the right, for example a bookmark button.
class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.report,
    this.onTap,
    this.showType = false,
    this.trailing,
  });

  final Report report;
  final VoidCallback? onTap;
  final bool showType;
  final Widget? trailing;

  /// "Today", "Yesterday", or a short date like "Nov 3".
  static String formatDate(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('MMM d').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final where = ReportService.buildingLabel(report.buildingId);

    // Card takes its colour, border and radius (20) from the theme.
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ReportPhoto(
                url: report.photoUrl,
                width: 80,
                height: 80,
                radius: 14,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showType) ...[
                      ReportTypeTag(type: report.type),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      report.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 16, color: colors.textSecondary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '$where · ${formatDate(report.occurredAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall
                                ?.copyWith(color: colors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}