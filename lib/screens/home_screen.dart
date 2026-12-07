import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/report.dart';
import '../providers/notifications_provider.dart';
import '../providers/reports_provider.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../widgets/campus_map.dart';
import '../widgets/empty_state.dart';
import '../widgets/report_card.dart';
import '../widgets/report_list_skeleton.dart';

/// Frame 06 - Home (F3): what was found today, a campus map preview with
/// open reports, and the most recent reports with a Lost / Found filter.
/// Shows the loading, empty, error and offline states.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  /// Headline from today's data, split in two lines like the design.
  static (String, String) headline(List<Report> reports, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final week = today.subtract(const Duration(days: 6));
    int foundSince(DateTime from) => reports
        .where((r) =>
            r.type == ReportType.found &&
            r.status == ReportStatus.active &&
            !r.occurredAt.isBefore(from))
        .length;

    String things(int n) =>
        n == 1 ? '1 thing was found' : '$n things were found';

    final todayCount = foundSince(today);
    if (todayCount > 0) return (things(todayCount), 'on campus today');
    final weekCount = foundSince(week);
    if (weekCount > 0) return (things(weekCount), 'on campus this week');
    return ('Lost something?', "Post it and we'll keep watch");
  }

  /// Building with the most open reports, for the map preview.
  static String? busiestBuilding(Map<String, List<Report>> groups) {
    String? best;
    for (final e in groups.entries) {
      if (best == null || e.value.length > groups[best]!.length) best = e.key;
    }
    return best;
  }

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// null shows lost and found reports.
  ReportType? _filter;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportsProvider>();
    final unread = context.watch<NotificationsProvider>().unreadCount;
    final reports = provider.reports;

    final recent = [
      for (final r in reports)
        if (_filter == null || r.type == _filter) r,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    final groups = <String, List<Report>>{};
    for (final r in reports) {
      if (r.status == ReportStatus.active) {
        groups.putIfAbsent(r.buildingId, () => []).add(r);
      }
    }

    final (line1, line2) = HomeScreen.headline(reports, DateTime.now());

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: provider.loadReports,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _Header(
                unread: unread,
                line1: line1,
                line2: line2,
              ),
            ),
            if (provider.isOffline && reports.isNotEmpty)
              SliverToBoxAdapter(
                child: _OfflineBanner(
                  savedAt: provider.lastUpdated,
                  onRetry: provider.loadReports,
                ),
              ),
            SliverToBoxAdapter(
              child: _SectionTitle(
                title: 'On the map',
                action: 'Open map',
                onAction: () => context.push('/map'),
              ),
            ),
            SliverToBoxAdapter(child: _MapPreview(groups: groups)),
            SliverToBoxAdapter(
              child: _SectionTitle(
                title: 'Recent on campus',
                action: 'See all',
                onAction: () => context.go('/search'),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final (label, type) in const [
                      ('All', null),
                      ('Lost', ReportType.lost),
                      ('Found', ReportType.found),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _filter == type,
                        onSelected: (_) => setState(() => _filter = type),
                      ),
                  ],
                ),
              ),
            ),
            ..._recentList(context, provider, recent),
            const SliverPadding(padding: EdgeInsets.only(bottom: 16)),
          ],
        ),
      ),
    );
  }

  List<Widget> _recentList(
      BuildContext context, ReportsProvider provider, List<Report> recent) {
    // Loading (first load, nothing saved on the phone yet)
    if (provider.isLoading && provider.reports.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: SizedBox(height: 330, child: ReportListSkeleton(count: 3)),
        ),
      ];
    }

    // Error with nothing to show
    if (provider.error != null && provider.reports.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.cloud_off,
            message: provider.error!,
            actionLabel: 'Retry',
            onAction: provider.loadReports,
          ),
        ),
      ];
    }

    // Empty
    if (recent.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.inbox,
            message: switch (_filter) {
              ReportType.found => 'No found reports yet',
              ReportType.lost => 'No lost reports yet',
              null => 'Nothing reported yet',
            },
            actionLabel: 'Post report',
            onAction: () => context.go('/report'),
          ),
        ),
      ];
    }

    return [
      SliverList.builder(
        itemCount: recent.length,
        itemBuilder: (context, i) => ReportCard(
          report: recent[i],
          showType: true,
          onTap: () => context.push('/reports/${recent[i].id}'),
        ),
      ),
    ];
  }
}

/// Clay header: logo, campus, bell, headline, and the search field that
/// sits on its bottom edge.
class _Header extends StatelessWidget {
  const _Header({
    required this.unread,
    required this.line1,
    required this.line2,
  });

  final int unread;
  final String line1;
  final String line2;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        Positioned.fill(
          bottom: 28,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.brand,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, top + 12, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.location_on, size: 34, color: colors.onBrand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Laqait',
                            style: text.titleMedium
                                ?.copyWith(color: colors.onBrand)),
                        Text('KFUPM, Dhahran',
                            style: text.bodySmall?.copyWith(
                                color: colors.onBrand.withValues(alpha: 0.8))),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Notifications',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.12),
                    ),
                    onPressed: () => context.push('/notifications'),
                    icon: Badge(
                      isLabelVisible: unread > 0,
                      label: Text('$unread'),
                      backgroundColor: colors.accent,
                      child: Icon(Icons.notifications_outlined,
                          color: colors.onBrand),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '$line1\n'),
                    TextSpan(
                      text: line2,
                      style: TextStyle(
                          color: colors.onBrand.withValues(alpha: 0.72)),
                    ),
                  ]),
                  style: text.headlineMedium?.copyWith(color: colors.onBrand),
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _SearchField(onTap: () => context.go('/search')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      label: 'Search reports',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
              child: Row(
                children: [
                  Icon(Icons.search, color: colors.textSecondary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Search lost and found items',
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(color: colors.textTertiary),
                    ),
                  ),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colors.brandSubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.tune, color: colors.textBrand),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(foregroundColor: colors.textBrand),
            child: Text(action),
          ),
        ],
      ),
    );
  }
}

/// Campus map card centred on the building with the most open reports.
/// Tapping it opens the full map there.
class _MapPreview extends StatelessWidget {
  const _MapPreview({required this.groups});

  final Map<String, List<Report>> groups;

  MapHighlight _kind(List<Report> items) {
    if (items.every((r) => r.type == ReportType.lost)) return MapHighlight.lost;
    if (items.every((r) => r.type == ReportType.found)) {
      return MapHighlight.found;
    }
    return MapHighlight.brand;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final focus = HomeScreen.busiestBuilding(groups);

    Color colorOf(MapHighlight kind) => switch (kind) {
          MapHighlight.lost => colors.lost,
          MapHighlight.found => colors.found,
          MapHighlight.brand => colors.brand,
        };

    final count = focus == null ? 0 : groups[focus]!.length;
    final caption = focus == null
        ? 'No open reports right now'
        : '$count open ${count == 1 ? 'report' : 'reports'} in '
            '${ReportService.buildingLabel(focus)}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: CampusMap(
                focusBuildingId: focus,
                zoom: 0.9,
                interactive: false,
                showAttribution: false,
                highlights: {
                  for (final e in groups.entries) e.key: _kind(e.value),
                },
                pins: [
                  for (final e in groups.entries)
                    CampusMapPin(
                      buildingId: e.key,
                      offset: const Offset(0, -12),
                      child: MapPinMarker(
                        color: colorOf(_kind(e.value)),
                        label: '${e.value.length}',
                        size: 30,
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              left: 12,
              bottom: 12,
              right: 12,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: ShapeDecoration(
                    color: colors.surface,
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 16, color: colors.textBrand),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(caption,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // One tap target over the whole card.
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () => context
                      .push(focus == null ? '/map' : '/map?building=$focus'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.savedAt, required this.onRetry});

  final DateTime? savedAt;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final at = savedAt;
    final when = at == null
        ? ''
        : ' from ${DateFormat(_sameDay(at) ? 'h:mm a' : 'MMM d, h:mm a').format(at)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color: colors.errorSubtle,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(Icons.cloud_off, size: 18, color: colors.textError),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "You're offline. Showing reports saved$when.",
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: colors.textError),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  static bool _sameDay(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }
}
