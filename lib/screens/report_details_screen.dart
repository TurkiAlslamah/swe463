import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/report.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/reports_provider.dart';
import '../providers/saved_provider.dart';
import '../services/chat_service.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../widgets/campus_map.dart';
import '../widgets/empty_state.dart';
import '../widgets/report_card.dart';
import '../widgets/report_photo.dart';
import '../widgets/status_chip.dart';

/// Frame 07 - one report: message the finder, save it,
/// or (owner) mark it as recovered. Features F4, F5, F7, F8.
class ReportDetailsScreen extends StatefulWidget {
  const ReportDetailsScreen({super.key, required this.reportId});

  final String reportId;

  @override
  State<ReportDetailsScreen> createState() => _ReportDetailsScreenState();
}

class _ReportDetailsScreenState extends State<ReportDetailsScreen> {
  /// True while "Mark as recovered" is being saved.
  bool _updating = false;

  /// True while the chat is being opened (stops double taps).
  bool _opening = false;

  /// Back to the previous page, or to Home when the page was opened directly.
  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  void _toggleSaved(Report report) {
    final saved = context.read<SavedProvider>();
    final wasSaved = saved.isSaved(report.id);
    saved.toggle(report.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(wasSaved ? 'Removed from saved' : 'Saved'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => saved.toggle(report.id),
        ),
      ));
  }

  Future<void> _markRecovered(Report report) async {
    final reports = context.read<ReportsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mark as recovered?'),
        content: const Text(
            'Everyone will see that this item went back to its owner.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Mark recovered'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _updating = true);
    try {
      await reports.markRecovered(report.id);
      messenger
          .showSnackBar(const SnackBar(content: Text('Marked as recovered')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(
              'Could not update the report. ${ReportService.describe(e)}')));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  /// Opens the chat with the other person (creates it the first time).
  Future<void> _message(Report report) async {
    final chat = context.read<ChatProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _opening = true);
    try {
      final id = await chat.startChat(report.id);
      if (mounted) context.push('/chats/$id');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ChatService.describe(e))));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reports = context.watch<ReportsProvider>();
    final report = reports.byId(widget.reportId);
    final isSaved = context.watch<SavedProvider>().isSaved(widget.reportId);
    final userId = context.watch<AuthProvider>().user?.id;
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    if (report == null) {
      Widget body;
      if (reports.isLoading) {
        body = const Center(child: CircularProgressIndicator());
      } else if (reports.error != null) {
        // The reports could not be loaded at all (no saved copy either).
        body = EmptyState(
          icon: Icons.cloud_off,
          message: reports.error!,
          actionLabel: 'Retry',
          onAction: reports.loadReports,
        );
      } else {
        body = EmptyState(
          icon: Icons.search_off,
          message: 'Report not found',
          actionLabel: 'Go back',
          onAction: _goBack,
        );
      }
      return Scaffold(appBar: AppBar(), body: body);
    }

    final isOwner = userId != null && report.ownerId == userId;
    final found = report.type == ReportType.found;
    final when = report.occurredAt;

    return Scaffold(
      // The photo goes up to the top of the screen, under the back button.
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: IconButton.filled(
              tooltip: 'Back',
              onPressed: _goBack,
              style: IconButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.textPrimary,
              ),
              icon: const Icon(Icons.arrow_back),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          ReportPhoto(
            url: report.photoUrl,
            width: double.infinity,
            // Lost reports often have no photo, so keep the empty box short.
            height: report.photoUrl == null ? 240 : 340,
            radius: 0,
            iconSize: 56,
          ),
          // The content sheet slides 28 px over the photo, like the design.
          Transform.translate(
            offset: const Offset(0, -28),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              decoration: BoxDecoration(
                color: colors.canvas,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (reports.isOffline) ...[
                    const _OfflineNote(),
                    const SizedBox(height: 14),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ReportTypeTag(type: report.type),
                      StatusChip(status: report.status),
                      if (isOwner) const _YourReportTag(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(report.title, style: text.headlineMedium),
                  const SizedBox(height: 16),
                  // Same height for all three boxes.
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _InfoBox(
                            icon: Icons.apartment,
                            label: 'Where',
                            value:
                                ReportService.buildingLabel(report.buildingId),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _InfoBox(
                            icon: Icons.schedule,
                            label: 'When',
                            // Date on one line, time on the next.
                            value: '${ReportCard.formatDate(when)}\n'
                                '${DateFormat('h:mm a').format(when)}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _InfoBox(
                            icon: Icons.sell_outlined,
                            label: 'Category',
                            value: report.category,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    report.description.isEmpty
                        ? 'No description'
                        : report.description,
                    style: text.bodyLarge?.copyWith(
                      color: report.description.isEmpty
                          ? colors.textTertiary
                          : colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _MapPreview(report: report),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _ActionBar(
        child: isOwner
            ? _ownerButton(report)
            : Row(
                children: [
                  IconButton.outlined(
                    tooltip: isSaved ? 'Remove from saved' : 'Save',
                    onPressed: () => _toggleSaved(report),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(52, 52),
                      foregroundColor:
                          isSaved ? colors.brand : colors.textPrimary,
                      side: BorderSide(color: colors.borderStrong),
                    ),
                    icon:
                        Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _opening ? null : () => _message(report),
                      icon: _opening
                          ? const _ButtonSpinner()
                          : const Icon(Icons.chat_bubble_outline),
                      label: Text(found ? 'Message finder' : 'Message owner'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// Owner: "Mark as recovered", or a disabled "Recovered" when it is done.
  Widget _ownerButton(Report report) {
    final recovered = report.status == ReportStatus.recovered;
    return FilledButton.icon(
      onPressed: (recovered || _updating) ? null : () => _markRecovered(report),
      icon: _updating
          ? const _ButtonSpinner()
          : Icon(recovered ? Icons.check : Icons.task_alt),
      label: Text(recovered ? 'Recovered' : 'Mark as recovered'),
    );
  }
}

/// White bar at the bottom of the screen that holds the main buttons.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: child,
        ),
      ),
    );
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}

/// Shown while the app has no connection and the reports come from the
/// copy saved on the phone.
class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 20, color: colors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'You are offline. This is the copy saved on your phone, '
              'so messaging and updates may not work.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _YourReportTag extends StatelessWidget {
  const _YourReportTag();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.brandSubtle,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Your report',
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: colors.textBrand),
      ),
    );
  }
}

/// One of the three boxes under the title: Where, When, Category.
class _InfoBox extends StatelessWidget {
  const _InfoBox({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: colors.textBrand),
          const SizedBox(height: 8),
          Text(label,
              style: text.bodySmall?.copyWith(color: colors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall,
          ),
        ],
      ),
    );
  }
}

/// Small, fixed campus map centred on the report's building (F7).
/// Tapping it opens the full map at that building.
class _MapPreview extends StatelessWidget {
  const _MapPreview({required this.report});

  final Report report;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final id = report.buildingId;
    final found = report.type == ReportType.found;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/map?building=$id'),
        child: Column(
          children: [
            SizedBox(
              height: 170,
              child: CampusMap(
                focusBuildingId: id,
                zoom: 1.2,
                interactive: false,
                highlights: {
                  id: found ? MapHighlight.found : MapHighlight.lost,
                },
                pins: [
                  CampusMapPin(
                    buildingId: id,
                    // Sit just above the building number.
                    offset: const Offset(0, -12),
                    child: MapPinMarker(
                      color: found ? colors.found : colors.lost,
                      icon: found ? Icons.inventory_2_outlined : Icons.search,
                      size: 34,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Row(
                children: [
                  Icon(Icons.location_on_outlined, color: colors.textBrand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ReportService.buildingLabel(id),
                            style: text.titleSmall),
                        Text(
                          'Open the campus map',
                          style: text.bodySmall
                              ?.copyWith(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: colors.textSecondary),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}