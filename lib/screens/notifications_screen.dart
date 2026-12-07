import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/building.dart';
import '../models/match_notification.dart';
import '../models/report.dart';
import '../providers/chat_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/reports_provider.dart';
import '../services/building_service.dart';
import '../services/chat_service.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../widgets/empty_state.dart';
import '../widgets/report_photo.dart';
import 'chats_screen.dart';

/// Frame 12 - Notifications: smart-match alerts for the user's lost
/// reports (F6). New alerts are large cards with "It's mine" / "Not mine";
/// alerts already handled are listed under Earlier.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  /// "Same building" or the straight-line distance between two buildings.
  static String distanceLabel(Building? a, Building? b) {
    if (a == null || b == null) return '';
    if (a.id == b.id) return 'Same building';
    const r = 6371000.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(b.lat - a.lat);
    final dLon = rad(b.lon - a.lon);
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(a.lat)) *
            math.cos(rad(b.lat)) *
            math.pow(math.sin(dLon / 2), 2);
    final metres = 2 * r * math.asin(math.sqrt(h));
    if (metres >= 1000) return '${(metres / 1000).toStringAsFixed(1)} km apart';
    return '${(metres / 50).round() * 50} m apart';
  }

  /// "Same day", "1 day apart", "3 days apart".
  static String daysApart(DateTime a, DateTime b) {
    final days = DateTime(a.year, a.month, a.day)
        .difference(DateTime(b.year, b.month, b.day))
        .inDays
        .abs();
    if (days == 0) return 'Same day';
    return days == 1 ? '1 day apart' : '$days days apart';
  }

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final Future<List<Building>> _buildings = BuildingService.loadAll();
  bool _askedForReports = false;

  Future<void> _itsMine(MatchNotification n, Report found) async {
    final notes = context.read<NotificationsProvider>();
    final chat = context.read<ChatProvider>();
    final messenger = ScaffoldMessenger.of(context);
    notes.markRead(n.id);
    try {
      final id = await chat.startChat(found.id);
      if (mounted) context.push('/chats/$id');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ChatService.describe(e))));
    }
  }

  Future<void> _markAll() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<NotificationsProvider>().markAllRead();
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text('Could not update. ${ReportService.describe(e)}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = context.watch<NotificationsProvider>();
    final reports = context.watch<ReportsProvider>();
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);

    // An alert can arrive before its report: fetch the reports once.
    final missing = notes.items.any((n) =>
        reports.byId(n.lostReportId) == null ||
        reports.byId(n.foundReportId) == null);
    if (missing && !_askedForReports && !reports.isLoading) {
      _askedForReports = true;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => reports.loadReports());
    }

    final fresh = notes.items.where((n) => !n.isRead).toList();
    final earlier = notes.items.where((n) => n.isRead).toList();

    Widget body;
    if (notes.isLoading && notes.items.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (notes.error != null && notes.items.isEmpty) {
      body = EmptyState(
        icon: Icons.cloud_off,
        message: notes.error!,
        actionLabel: 'Retry',
        onAction: notes.load,
      );
    } else if (notes.items.isEmpty) {
      body = ListView(
        children: const [
          SizedBox(height: 120),
          EmptyState(
            icon: Icons.notifications_none,
            message: 'No matches yet',
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Post what you lost. When someone finds something like it, '
              'you will see it here.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    } else {
      body = FutureBuilder<List<Building>>(
        future: _buildings,
        builder: (context, snapshot) {
          final buildings = snapshot.data ?? const <Building>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              if (fresh.isNotEmpty) const _Header('New'),
              for (final n in fresh)
                if (reports.byId(n.lostReportId) case final lost?)
                  if (reports.byId(n.foundReportId) case final found?)
                    _MatchCard(
                      lost: lost,
                      found: found,
                      distance: NotificationsScreen.distanceLabel(
                        BuildingService.find(buildings, lost.buildingId),
                        BuildingService.find(buildings, found.buildingId),
                      ),
                      onMine: () => _itsMine(n, found),
                      onNotMine: () => notes.markRead(n.id),
                      onOpen: () => context.push('/reports/${found.id}'),
                    ),
              if (earlier.isNotEmpty) const _Header('Earlier'),
              for (final n in earlier)
                _MatchRow(
                  found: reports.byId(n.foundReportId),
                  lost: reports.byId(n.lostReportId),
                  when: n.createdAt,
                  onTap: () => context.push('/reports/${n.foundReportId}'),
                ),
              // New alerts whose reports are still loading.
              for (final n in fresh)
                if (reports.byId(n.lostReportId) == null ||
                    reports.byId(n.foundReportId) == null)
                  _MatchRow(
                    found: reports.byId(n.foundReportId),
                    lost: reports.byId(n.lostReportId),
                    when: n.createdAt,
                    unread: true,
                    onTap: () {
                      notes.markRead(n.id);
                      context.push('/reports/${n.foundReportId}');
                    },
                  ),
            ],
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notes.unreadCount > 0)
            IconButton(
              tooltip: 'Mark all as read',
              onPressed: _markAll,
              icon: const Icon(Icons.done_all),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await notes.load();
          await reports.loadReports();
        },
        child: body,
      ),
      backgroundColor: colors.canvas,
      bottomNavigationBar: notes.error != null && notes.items.isNotEmpty
          ? Container(
              color: colors.errorSubtle,
              padding: const EdgeInsets.all(12),
              child: Text('Could not refresh. Pull down to try again.',
                  style: text.bodyMedium?.copyWith(color: colors.textError)),
            )
          : null,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Text(label,
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(color: AppColors.of(context).textSecondary)),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.lost,
    required this.found,
    required this.distance,
    required this.onMine,
    required this.onNotMine,
    required this.onOpen,
  });

  final Report lost;
  final Report found;
  final String distance;
  final VoidCallback onMine;
  final VoidCallback onNotMine;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final where = ReportService.buildingLabel(found.buildingId);

    Widget side(Report r, String caption) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ReportPhoto(
                url: r.photoUrl,
                width: double.infinity,
                height: 110,
                radius: 18,
                iconSize: 32,
              ),
              const SizedBox(height: 8),
              Text(caption,
                  style:
                      text.labelSmall?.copyWith(color: colors.textSecondary)),
              Text(r.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium),
            ],
          ),
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.borderStrong),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Possible match for your report',
                    style:
                        text.labelLarge?.copyWith(color: colors.textSecondary)),
              ),
              IconButton(
                tooltip: 'Not mine',
                onPressed: onNotMine,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  side(lost, 'You lost'),
                  const SizedBox(width: 12),
                  side(found, 'Found in $where'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Reason(icon: Icons.sell_outlined, label: found.category),
              if (distance.isNotEmpty)
                _Reason(icon: Icons.apartment, label: distance),
              _Reason(
                icon: Icons.calendar_today_outlined,
                label: NotificationsScreen.daysApart(
                    lost.occurredAt, found.occurredAt),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onMine,
                    child: const Text("It's mine"),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onNotMine,
                    child: const Text('Not mine'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colors.textSecondary),
          const SizedBox(width: 6),
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: colors.textSecondary)),
        ],
      ),
    );
  }
}

class _MatchRow extends StatelessWidget {
  const _MatchRow({
    required this.found,
    required this.lost,
    required this.when,
    required this.onTap,
    this.unread = false,
  });

  final Report? found;
  final Report? lost;
  final DateTime when;
  final VoidCallback onTap;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final f = found;
    final body = f == null
        ? 'Someone found an item like your ${lost?.title ?? 'lost item'}.'
        : '${f.title} was found in ${ReportService.buildingLabel(f.buildingId)}.';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: colors.accentSubtle,
                  child: Icon(Icons.join_inner, color: colors.textAccent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text('Possible match',
                                  style: text.titleMedium)),
                          Text(ChatsScreen.when(when),
                              style: text.labelSmall
                                  ?.copyWith(color: colors.textSecondary)),
                          if (unread) ...[
                            const SizedBox(width: 6),
                            Icon(Icons.circle, size: 8, color: colors.brand),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(body,
                          style: text.bodyMedium
                              ?.copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
