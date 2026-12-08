import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/report.dart';
import '../providers/reports_provider.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../widgets/empty_state.dart';
import '../widgets/report_card.dart';
import '../widgets/report_list_skeleton.dart';

/// Search tab (F3): find reports by text, Lost / Found, category, building
/// and date.
///
/// The filtering is done on the phone by [ReportsProvider.search], so it
/// also works on the copy of the reports saved for offline use.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _search = TextEditingController();
  String _query = '';
  ReportType? _type; // null means Lost and Found
  String? _category;
  String? _building;
  DateTime? _date;

  bool get _hasFilters =>
      _query.trim().isNotEmpty ||
      _type != null ||
      _category != null ||
      _building != null ||
      _date != null;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearText() {
    _search.clear();
    setState(() => _query = '');
  }

  void _clearAll() {
    _search.clear();
    setState(() {
      _query = '';
      _type = null;
      _category = null;
      _building = null;
      _date = null;
    });
  }

  /// Opens a bottom sheet with one row per option. Returns the chosen
  /// option, '' for the "Any ..." row, or null if the sheet was closed.
  Future<String?> _pick({
    required String title,
    required String anyLabel,
    required List<String> options,
    required String? current,
    String Function(String option)? label,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) {
        Widget row(String text, String value, bool selected) => ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(text),
              trailing: selected
                  ? Icon(Icons.check, color: AppColors.of(sheetContext).brand)
                  : null,
              onTap: () => Navigator.pop(sheetContext, value),
            );

        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(title,
                    style: Theme.of(sheetContext).textTheme.titleLarge),
              ),
              row(anyLabel, '', current == null),
              for (final o in options)
                row(label == null ? o : label(o), o, current == o),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickCategory() async {
    final value = await _pick(
      title: 'Category',
      anyLabel: 'Any category',
      options: ReportService.categories,
      current: _category,
    );
    if (value == null || !mounted) return;
    setState(() => _category = value.isEmpty ? null : value);
  }

  /// Only buildings that have at least one report are offered.
  Future<void> _pickBuilding(List<Report> reports) async {
    final ids = {for (final r in reports) r.buildingId}.toList()
      // By building number; "library" has no number, so it comes first.
      ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    final value = await _pick(
      title: 'Building',
      anyLabel: 'Any building',
      options: ids,
      current: _building,
      label: ReportService.buildingLabel,
    );
    if (value == null || !mounted) return;
    setState(() => _building = value.isEmpty ? null : value);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final value = await showDatePicker(
      context: context,
      helpText: 'Lost or found on',
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: now,
      initialDate: _date ?? now,
    );
    if (value == null || !mounted) return;
    setState(() => _date = value);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportsProvider>();
    final text = Theme.of(context).textTheme;
    final results = provider
        .search(
          query: _query,
          category: _category,
          buildingId: _building,
          onDate: _date,
        )
        .where((r) => _type == null || r.type == _type)
        .toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Text('Search', style: text.headlineMedium),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Search lost and found items',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear text',
                          icon: const Icon(Icons.close),
                          onPressed: _clearText,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildFilterChips(provider.reports),
            if (provider.isOffline)
              _OfflineNote(
                savedAt: provider.lastUpdated,
                retrying: provider.isLoading,
                onRetry: provider.loadReports,
              ),
            if (provider.reports.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Text(
                        !_hasFilters
                            ? 'Latest reports'
                            : results.length == 1
                                ? '1 result'
                                : '${results.length} results',
                        style: text.titleMedium,
                      ),
                      const Spacer(),
                      if (_hasFilters)
                        TextButton(
                          onPressed: _clearAll,
                          child: const Text('Clear all'),
                        ),
                    ],
                  ),
                ),
              ),
            Expanded(child: _buildResults(provider, results)),
          ],
        ),
      ),
    );
  }

  /// One scrolling row: All / Lost / Found, then category, building, date.
  Widget _buildFilterChips(List<Report> reports) {
    final colors = AppColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _typeChip('All', null),
          _typeChip('Lost', ReportType.lost),
          _typeChip('Found', ReportType.found),
          Container(
            width: 1,
            height: 24,
            margin: const EdgeInsets.only(right: 8),
            color: colors.borderStrong,
          ),
          _filterChip(
            icon: Icons.sell_outlined,
            label: 'Category',
            value: _category,
            onTap: _pickCategory,
            onClear: () => setState(() => _category = null),
          ),
          _filterChip(
            icon: Icons.location_on_outlined,
            label: 'Building',
            value: _building == null
                ? null
                : ReportService.buildingLabel(_building!),
            onTap: () => _pickBuilding(reports),
            onClear: () => setState(() => _building = null),
          ),
          _filterChip(
            icon: Icons.calendar_today_outlined,
            label: 'Date',
            value: _date == null ? null : DateFormat('MMM d').format(_date!),
            onTap: _pickDate,
            onClear: () => setState(() => _date = null),
          ),
        ],
      ),
    );
  }

  Widget _typeChip(String label, ReportType? type) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _type == type,
        onSelected: (_) => setState(() => _type = type),
      ),
    );
  }

  /// A chip that opens a picker. Once a value is chosen the chip turns
  /// dark, shows the value and gets an x button that clears it.
  Widget _filterChip({
    required IconData icon,
    required String label,
    required String? value,
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) {
    final colors = AppColors.of(context);
    final selected = value != null;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        avatar: Icon(
          icon,
          size: 18,
          color: selected ? colors.onInverse : colors.textSecondary,
        ),
        label: Text(value ?? label),
        selected: selected,
        onSelected: (_) => onTap(),
        onDeleted: selected ? onClear : null,
        deleteIconColor: colors.onInverse,
        deleteButtonTooltipMessage: 'Clear $label',
      ),
    );
  }

  Widget _buildResults(ReportsProvider provider, List<Report> results) {
    // First load: grey cards.
    if (provider.isLoading && provider.reports.isEmpty) {
      return const ReportListSkeleton();
    }
    // Could not load and nothing saved on the phone.
    if (provider.error != null && provider.reports.isEmpty) {
      return _pullToRefresh(
        provider,
        EmptyState(
          icon: Icons.cloud_off,
          message: provider.error!,
          actionLabel: 'Retry',
          onAction: provider.loadReports,
        ),
      );
    }
    // Nobody has posted anything yet.
    if (provider.reports.isEmpty) {
      return _pullToRefresh(
        provider,
        EmptyState(
          icon: Icons.inventory_2_outlined,
          message: 'No reports yet',
          actionLabel: 'Post a report',
          onAction: () => context.go('/report'),
        ),
      );
    }
    // The filters hide every report.
    if (results.isEmpty) {
      return _pullToRefresh(
        provider,
        EmptyState(
          icon: Icons.search_off,
          message: 'No reports match your search',
          actionLabel: 'Clear filters',
          onAction: _clearAll,
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: provider.loadReports,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        itemCount: results.length,
        itemBuilder: (context, i) => ReportCard(
          report: results[i],
          showType: true,
          onTap: () => context.push('/reports/${results[i].id}'),
        ),
      ),
    );
  }

  /// Puts [child] in a scroll view so pull to refresh works on every state.
  Widget _pullToRefresh(ReportsProvider provider, Widget child) {
    return RefreshIndicator(
      onRefresh: provider.loadReports,
      child: LayoutBuilder(
        builder: (context, constraints) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown above the results while the list is the copy saved on the phone
/// (the server could not be reached).
class _OfflineNote extends StatelessWidget {
  const _OfflineNote({
    required this.savedAt,
    required this.retrying,
    required this.onRetry,
  });

  final DateTime? savedAt;
  final bool retrying;
  final VoidCallback onRetry;

  /// "10:32 AM" for today, otherwise "Dec 5, 10:32 AM".
  static String _time(DateTime d) {
    final now = DateTime.now();
    final today =
        d.year == now.year && d.month == now.month && d.day == now.day;
    return today
        ? DateFormat('h:mm a').format(d)
        : DateFormat('MMM d, h:mm a').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final time = savedAt;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(
        color: colors.accentSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 20, color: colors.textAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              time == null
                  ? 'Offline. Showing reports saved on this phone.'
                  : 'Offline. Showing reports saved at ${_time(time)}.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.textPrimary,
                  ),
            ),
          ),
          TextButton(
            onPressed: retrying ? null : onRetry,
            child: Text(retrying ? 'Retrying' : 'Retry'),
          ),
        ],
      ),
    );
  }
}
