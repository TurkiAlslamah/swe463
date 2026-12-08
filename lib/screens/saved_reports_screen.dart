import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/report.dart';
import '../providers/reports_provider.dart';
import '../providers/saved_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/empty_state.dart';
import '../widgets/report_card.dart';
import '../widgets/report_list_skeleton.dart';
import '../widgets/status_chip.dart';

/// Saved Reports (F8), opened from My Account.
///
/// The saved IDs are kept on the phone by [SavedProvider]; the reports
/// themselves come from [ReportsProvider]. Every way this can fail has its
/// own clear state (Phase 3 feedback):
/// - the refresh failed but a copy is saved on the phone: a banner with the
///   time of that copy and Retry;
/// - nothing could be loaded at all: a full error with Try again;
/// - a saved report no longer exists: a row with Remove.
class SavedReportsScreen extends StatelessWidget {
  const SavedReportsScreen({super.key});

  /// "10:32 AM" for today, otherwise "Dec 5, 10:32 AM".
  static String timeLabel(DateTime d) {
    final now = DateTime.now();
    final today =
        d.year == now.year && d.month == now.month && d.day == now.day;
    return today
        ? DateFormat('h:mm a').format(d)
        : DateFormat('MMM d, h:mm a').format(d);
  }

  /// Pull to refresh and the Retry buttons. Says so if it failed again.
  Future<void> _refresh(BuildContext context) async {
    final reports = context.read<ReportsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await reports.loadReports();
    if (reports.isOffline || reports.error != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Still could not reach Laqait. Try again later.'),
        ));
    }
  }

  /// Removes a saved report and offers Undo. [title] is null when the
  /// report itself is gone.
  Future<void> _remove(BuildContext context, String id, String? title) async {
    final saved = context.read<SavedProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await saved.toggle(id);
    messenger.hideCurrentSnackBar();
    if (saved.error != null) {
      // The phone storage could not be written; the report is still saved.
      messenger.showSnackBar(SnackBar(content: Text(saved.error!)));
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Text(
          title == null ? 'Removed from saved' : 'Removed "$title" from saved'),
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          await saved.toggle(id);
          if (saved.error != null) {
            messenger.showSnackBar(SnackBar(content: Text(saved.error!)));
          }
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<SavedProvider>();
    final reports = context.watch<ReportsProvider>();
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Saved', style: text.headlineMedium),
            _SyncStatus(reports: reports),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => _refresh(context),
        child: _buildBody(context, saved, reports),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    SavedProvider saved,
    ReportsProvider reports,
  ) {
    // 1. Still reading the saved IDs from the phone.
    if (!saved.isLoaded) return const ReportListSkeleton(count: 3);

    // 2. The phone storage could not be read.
    if (saved.error != null && saved.ids.isEmpty) {
      return _fillScreen(_FailedState(
        title: "We couldn't open your saved list",
        message: saved.error!,
        onRetry: saved.load,
      ));
    }

    // 3. Nothing saved yet.
    if (saved.ids.isEmpty) {
      return _fillScreen(EmptyState(
        icon: Icons.bookmark_border,
        message: 'Nothing saved yet',
        actionLabel: 'Browse reports',
        onAction: () => context.go('/search'),
      ));
    }

    // 4. The reports are loading for the first time.
    if (reports.isLoading && reports.reports.isEmpty) {
      return ReportListSkeleton(count: saved.ids.length.clamp(1, 5));
    }

    // 5. Loading failed and there is no copy on the phone (design 15).
    if (reports.error != null && reports.reports.isEmpty) {
      return _fillScreen(_FailedState(
        title: "We couldn't load your saved reports",
        message: 'Laqait could not be reached and there is no copy of the '
            'reports on this phone yet. Your saved list is kept on this '
            'phone, so nothing was lost.',
        detail: reports.error,
        isConnectionProblem: true,
        retrying: reports.isLoading,
        onRetry: () => _refresh(context),
      ));
    }

    // 6. The list. Reports that are still open come first, then the
    // recovered ones, then IDs whose report is not in the list any more.
    final open = <Report>[];
    final recovered = <Report>[];
    final missing = <String>[];
    for (final id in saved.ids) {
      final report = reports.byId(id);
      if (report == null) {
        missing.add(id);
      } else if (report.status == ReportStatus.recovered) {
        recovered.add(report);
      } else {
        open.add(report);
      }
    }
    final count = saved.ids.length;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      children: [
        if (reports.isOffline)
          _OfflineBanner(
            savedAt: reports.lastUpdated,
            retrying: reports.isLoading,
            onRetry: () => _refresh(context),
          ),
        _SectionLabel(count == 1 ? '1 saved report' : '$count saved reports'),
        for (final r in open) _card(context, r),
        if (recovered.isNotEmpty) ...[
          const _RecoveredLabel(),
          for (final r in recovered) _card(context, r),
        ],
        for (final id in missing)
          _MissingRow(
            offline: reports.isOffline,
            onRemove: () => _remove(context, id, null),
          ),
        if (reports.isOffline) const _PullHint(),
      ],
    );
  }

  Widget _card(BuildContext context, Report report) {
    return ReportCard(
      report: report,
      showType: true,
      onTap: () => context.push('/reports/${report.id}'),
      trailing: IconButton(
        tooltip: 'Remove from saved',
        icon: Icon(Icons.bookmark, color: AppColors.of(context).brand),
        onPressed: () => _remove(context, report.id, report.title),
      ),
    );
  }

  /// Puts a state in a scroll view so pull to refresh works there too.
  Widget _fillScreen(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: child),
          ),
        ],
      ),
    );
  }
}

/// The small line under the title: when the list was last updated.
class _SyncStatus extends StatelessWidget {
  const _SyncStatus({required this.reports});

  final ReportsProvider reports;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final updated = reports.lastUpdated;

    final IconData icon;
    final String label;
    final Color color;
    if (reports.isOffline) {
      icon = Icons.cloud_off;
      label = updated == null
          ? 'Offline copy'
          : 'Offline copy from ${SavedReportsScreen.timeLabel(updated)}';
      color = colors.textAccent;
    } else if (reports.error != null && reports.reports.isEmpty) {
      icon = Icons.sync_problem;
      label = 'Not synced';
      color = colors.textError;
    } else if (reports.isLoading) {
      icon = Icons.sync;
      label = 'Updating...';
      color = colors.textSecondary;
    } else if (updated != null) {
      icon = Icons.check_circle_outline;
      label = 'Updated ${SavedReportsScreen.timeLabel(updated)}';
      color = colors.textBrand;
    } else {
      return const SizedBox.shrink();
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

/// Design 14: the refresh failed, the list is the copy saved on the phone.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({
    required this.savedAt,
    required this.retrying,
    required this.onRetry,
  });

  final DateTime? savedAt;
  final bool retrying;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final time = savedAt;
    final copy = time == null
        ? 'the copy saved on this phone'
        : 'the copy saved on this phone at '
            '${SavedReportsScreen.timeLabel(time)}';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      decoration: BoxDecoration(
        color: colors.errorSubtle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.error.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: colors.surface,
            child: Icon(Icons.error_outline, size: 20, color: colors.textError),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Couldn't refresh your saved reports",
                    style: text.titleSmall),
                const SizedBox(height: 4),
                Text(
                  'Showing $copy. Nothing was lost.',
                  style: text.bodyMedium?.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          retrying
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.textError,
                  ),
                  child: const Text('Retry'),
                ),
        ],
      ),
    );
  }
}

/// Design 15: nothing to show. Big icon, explanation and Try again.
class _FailedState extends StatelessWidget {
  const _FailedState({
    required this.title,
    required this.message,
    required this.onRetry,
    this.detail,
    this.isConnectionProblem = false,
    this.retrying = false,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  /// The error message, shown small under the button.
  final String? detail;

  /// True: cloud icon and "Check Wi-Fi" tips. False: a plain warning icon
  /// (for a problem on the phone itself).
  final bool isConnectionProblem;
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    Widget tip(IconData icon, String label) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(icon, size: 18, color: colors.textSecondary),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: text.bodyMedium)),
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 128,
            height: 128,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.errorSubtle,
              shape: BoxShape.circle,
            ),
            child: CircleAvatar(
              radius: 42,
              backgroundColor: colors.surface,
              child: Icon(
                isConnectionProblem ? Icons.cloud_off : Icons.error_outline,
                size: 36,
                color: colors.textError,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(title, textAlign: TextAlign.center, style: text.headlineSmall),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
          if (isConnectionProblem) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  tip(Icons.wifi_off, 'Check Wi-Fi or mobile data'),
                  tip(Icons.refresh, 'Then tap Try again or pull down'),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: retrying ? null : onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(retrying ? 'Trying...' : 'Try again'),
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 12),
            Text(
              'Error: $detail',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: colors.textTertiary),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(color: AppColors.of(context).textSecondary),
      ),
    );
  }
}

/// Heading above saved reports whose item was given back (F5).
class _RecoveredLabel extends StatelessWidget {
  const _RecoveredLabel();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Row(
        children: [
          const StatusChip(status: ReportStatus.recovered),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Back with their owners',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.of(context).textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// A saved ID whose report is not in the list (deleted, or not in the
/// offline copy).
class _MissingRow extends StatelessWidget {
  const _MissingRow({required this.offline, required this.onRemove});

  final bool offline;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.link_off, color: colors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  offline
                      ? 'Not in the offline copy'
                      : 'This report is no longer available',
                  style: text.titleSmall,
                ),
                Text(
                  offline
                      ? 'Pull down to refresh when you are back online.'
                      : 'It may have been removed.',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          TextButton(onPressed: onRemove, child: const Text('Remove')),
        ],
      ),
    );
  }
}

class _PullHint extends StatelessWidget {
  const _PullHint();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        children: [
          Icon(Icons.refresh, size: 16, color: colors.textSecondary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Pull down to try again.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
