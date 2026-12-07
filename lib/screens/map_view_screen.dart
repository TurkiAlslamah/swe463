import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/report.dart';
import '../providers/reports_provider.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../widgets/campus_map.dart';
import '../widgets/report_card.dart';

/// Full campus map (F7): one pin per building that has open reports.
/// Tapping a pin or a building lists the reports posted there.
class MapViewScreen extends StatefulWidget {
  const MapViewScreen({super.key, this.focusBuildingId});

  final String? focusBuildingId;

  @override
  State<MapViewScreen> createState() => _MapViewScreenState();
}

class _MapViewScreenState extends State<MapViewScreen> {
  /// null shows both lost and found reports.
  ReportType? _type;

  Map<String, List<Report>> _byBuilding(List<Report> reports) {
    final map = <String, List<Report>>{};
    for (final r in reports) {
      if (r.status != ReportStatus.active) continue;
      if (_type != null && r.type != _type) continue;
      map.putIfAbsent(r.buildingId, () => []).add(r);
    }
    return map;
  }

  MapHighlight _kind(List<Report> items) {
    final lost = items.every((r) => r.type == ReportType.lost);
    final found = items.every((r) => r.type == ReportType.found);
    if (lost) return MapHighlight.lost;
    if (found) return MapHighlight.found;
    return MapHighlight.brand;
  }

  void _openBuilding(String buildingId, List<Report> items) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _BuildingSheet(
        title: ReportService.buildingLabel(buildingId),
        reports: items,
        onOpen: (report) {
          Navigator.pop(sheetContext);
          context.push('/reports/${report.id}');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportsProvider>();
    final colors = AppColors.of(context);
    final groups = _byBuilding(provider.reports);

    Color colorOf(MapHighlight kind) => switch (kind) {
          MapHighlight.lost => colors.lost,
          MapHighlight.found => colors.found,
          MapHighlight.brand => colors.brand,
        };

    return Scaffold(
      appBar: AppBar(title: const Text('Campus map')),
      body: Stack(
        children: [
          Positioned.fill(
            child: CampusMap(
              focusBuildingId: widget.focusBuildingId,
              zoom: widget.focusBuildingId == null ? 1 : 1.6,
              highlights: {
                for (final e in groups.entries) e.key: _kind(e.value),
              },
              pins: [
                for (final e in groups.entries)
                  CampusMapPin(
                    buildingId: e.key,
                    // Sit just above the building number.
                    offset: const Offset(0, -12),
                    child: GestureDetector(
                      onTap: () => _openBuilding(e.key, e.value),
                      child: MapPinMarker(
                        color: colorOf(_kind(e.value)),
                        label: '${e.value.length}',
                        size: 34,
                      ),
                    ),
                  ),
              ],
              onBuildingTap: (id) => _openBuilding(id, groups[id] ?? const []),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: 12,
            child: Center(
              child: Material(
                color: colors.surface,
                elevation: 2,
                shape: const StadiumBorder(),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: SegmentedButton<ReportType?>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: null, label: Text('All')),
                      ButtonSegment(
                          value: ReportType.lost, label: Text('Lost')),
                      ButtonSegment(
                          value: ReportType.found, label: Text('Found')),
                    ],
                    selected: {_type},
                    onSelectionChanged: (s) => setState(() => _type = s.first),
                  ),
                ),
              ),
            ),
          ),
          if (provider.isLoading)
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(),
            ),
          if (provider.error != null && provider.reports.isEmpty)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: _MapNotice(
                icon: Icons.cloud_off,
                text: provider.error!,
                actionLabel: 'Retry',
                onAction: provider.loadReports,
              ),
            )
          else if (!provider.isLoading && groups.isEmpty)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: _MapNotice(
                icon: Icons.inbox,
                text: _type == null
                    ? 'No open reports on campus right now'
                    : 'No open ${_type!.name} reports right now',
              ),
            ),
        ],
      ),
    );
  }
}

class _BuildingSheet extends StatelessWidget {
  const _BuildingSheet({
    required this.title,
    required this.reports,
    required this.onOpen,
  });

  final String title;
  final List<Report> reports;
  final ValueChanged<Report> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(title, style: text.titleLarge),
          ),
          if (reports.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: Text('No open reports in this building',
                  style: text.bodyMedium),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: reports.length,
                itemBuilder: (context, i) => ReportCard(
                  report: reports[i],
                  showType: true,
                  onTap: () => onOpen(reports[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MapNotice extends StatelessWidget {
  const _MapNotice({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.surface,
      elevation: 2,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(icon, color: colors.textSecondary),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
            if (actionLabel != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
      ),
    );
  }
}
