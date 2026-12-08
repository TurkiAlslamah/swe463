import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/building.dart';
import '../services/building_service.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../widgets/campus_map.dart';
import '../widgets/empty_state.dart';

/// Frame 06 - pick the building on the real campus map (F7).
/// Returns the chosen building id to New Report with context.pop(id).
///
/// Only buildings from assets/buildings.json can be picked. They have a
/// small dot on the map, and they can also be found with the search list.
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late Future<List<Building>> _buildings = BuildingService.loadAll();

  /// The building the user picked (null until they pick one).
  Building? _selected;

  /// The building the map is centred on. It only changes when a building is
  /// picked from the search list, so tapping the map does not move it.
  String? _focusId;

  void _retry() => setState(() => _buildings = BuildingService.loadAll());

  /// Called with the id of the building tapped on the map.
  void _onMapTap(List<Building> buildings, String id) {
    final building = BuildingService.find(buildings, id);
    if (building == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('${ReportService.buildingLabel(id)} is not in the '
              'Laqait list. Pick a building with a dot, or search.'),
        ));
      return;
    }
    setState(() => _selected = building);
  }

  /// Opens the search sheet and selects the building chosen there.
  Future<void> _openSearch(List<Building> buildings) async {
    final picked = await showModalBottomSheet<Building>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BuildingSearchSheet(buildings: buildings),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selected = picked;
      _focusId = picked.id;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pick a building')),
      body: FutureBuilder<List<Building>>(
        future: _buildings,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.apartment,
              message: 'Could not load the building list',
              actionLabel: 'Retry',
              onAction: _retry,
            );
          }
          final buildings = snapshot.data ?? const <Building>[];
          if (buildings.isEmpty) {
            return const EmptyState(
              icon: Icons.apartment,
              message: 'No buildings found',
            );
          }
          return _pickerBody(buildings);
        },
      ),
    );
  }

  Widget _pickerBody(List<Building> buildings) {
    final colors = AppColors.of(context);
    final selectedId = _selected?.id;

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: CampusMap(
                  focusBuildingId: _focusId,
                  zoom: _focusId == null ? 1 : 1.6,
                  highlights: {
                    if (selectedId != null) selectedId: MapHighlight.brand,
                  },
                  pins: [
                    // A small dot on every building that can be picked.
                    for (final b in buildings)
                      if (b.id != selectedId)
                        CampusMapPin(
                          buildingId: b.id,
                          offset: const Offset(0, -14),
                          anchor: Alignment.center,
                          child: _BuildingDot(
                            onTap: () => _onMapTap(buildings, b.id),
                          ),
                        ),
                    // A big pin on the picked building.
                    if (selectedId != null)
                      CampusMapPin(
                        buildingId: selectedId,
                        offset: const Offset(0, -12),
                        child: MapPinMarker(
                          color: colors.brand,
                          icon: Icons.place,
                          size: 38,
                        ),
                      ),
                  ],
                  onBuildingTap: (id) => _onMapTap(buildings, id),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: 12,
                child: _SearchButton(onTap: () => _openSearch(buildings)),
              ),
            ],
          ),
        ),
        _SelectionPanel(
          building: _selected,
          onConfirm: () => context.pop(_selected!.id),
        ),
      ],
    );
  }
}

/// Small round marker for a building that can be picked.
/// The transparent padding makes it easier to tap.
class _BuildingDot extends StatelessWidget {
  const _BuildingDot({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: colors.brand,
            shape: BoxShape.circle,
            border: Border.all(color: colors.surface, width: 2),
          ),
        ),
      ),
    );
  }
}

/// Looks like a search field at the top of the map; opens the search sheet.
class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.surface,
      shape: StadiumBorder(side: BorderSide(color: colors.borderStrong)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.search, color: colors.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Search buildings by name or number',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: colors.textTertiary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom card: the picked building and the "Use this building" button.
class _SelectionPanel extends StatelessWidget {
  const _SelectionPanel({required this.building, required this.onConfirm});

  final Building? building;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final b = building;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor:
                        b == null ? colors.surfaceMuted : colors.brandSubtle,
                    child: Icon(
                      b == null ? Icons.touch_app_outlined : Icons.place,
                      color: b == null ? colors.textSecondary : colors.brand,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b?.name ?? 'No building picked yet',
                          style: text.titleMedium,
                        ),
                        Text(
                          b == null
                              ? 'Tap a building on the map, or search.'
                              : 'Building number ${b.number}',
                          style: text.bodySmall
                              ?.copyWith(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: b == null ? null : onConfirm,
                child: const Text('Use this building'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with a search field and the list of buildings.
/// Closes with the building the user tapped.
class _BuildingSearchSheet extends StatefulWidget {
  const _BuildingSearchSheet({required this.buildings});

  final List<Building> buildings;

  @override
  State<_BuildingSearchSheet> createState() => _BuildingSearchSheetState();
}

class _BuildingSearchSheetState extends State<_BuildingSearchSheet> {
  String _query = '';

  /// Buildings whose name or number contains the search text.
  List<Building> get _matches {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.buildings;
    return [
      for (final b in widget.buildings)
        if (b.name.toLowerCase().contains(q) || '${b.number}'.contains(q)) b,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final matches = _matches;

    // Move the sheet up when the keyboard is open, and use 70% of the
    // space the keyboard leaves free.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SizedBox(
        height: (screenHeight - keyboard) * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: TextField(
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Building name or number',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            Expanded(
              child: matches.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off,
                      message: 'No building matches "${_query.trim()}"',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: matches.length,
                      itemBuilder: (context, i) {
                        final b = matches[i];
                        return ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 20),
                          leading: CircleAvatar(
                            backgroundColor: colors.surfaceMuted,
                            child: Text(
                              '${b.number}',
                              style: text.labelMedium
                                  ?.copyWith(color: colors.textPrimary),
                            ),
                          ),
                          title: Text(b.name),
                          trailing: Icon(Icons.chevron_right,
                              color: colors.textTertiary),
                          onTap: () => Navigator.pop(context, b),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}