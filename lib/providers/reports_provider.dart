import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../models/report.dart';
import '../services/report_cache.dart';
import '../services/report_service.dart';

/// Report lists, filters, loading/posting, error and offline state.
///
/// Every screen reads reports from here, so a change made on one screen
/// (a new report, Mark as recovered, a Realtime update from another phone)
/// shows on all of them at once.
class ReportsProvider extends ChangeNotifier {
  ReportsProvider({ReportService? service, ReportCache? cache})
      : _service = service ?? ReportService(),
        _cache = cache ?? ReportCache();

  final ReportService _service;
  final ReportCache _cache;

  List<Report> _reports = [];
  bool isLoading = false;
  bool isPosting = false;

  /// Set when loading failed and there is nothing saved to show.
  String? error;

  /// True when the server could not be reached and the list comes from the
  /// copy saved on the phone at [lastUpdated].
  bool isOffline = false;
  DateTime? lastUpdated;

  String _userId = '';
  VoidCallback? _stopListening;

  List<Report> get reports => _reports;
  List<Report> get found =>
      _reports.where((r) => r.type == ReportType.found).toList();
  List<Report> get lost =>
      _reports.where((r) => r.type == ReportType.lost).toList();

  /// Reports posted by the signed-in user (My Account).
  List<Report> get mine => _reports.where((r) => r.ownerId == _userId).toList();

  /// Called by main.dart whenever the signed-in user changes. Loads the
  /// reports and listens for live changes; clears everything on sign-out.
  void setUser(String? userId) {
    if ((userId ?? '') == _userId) return;
    _userId = userId ?? '';
    _stopListening?.call();
    _stopListening = null;
    if (userId == null) {
      _reports = [];
      error = null;
      isOffline = false;
      lastUpdated = null;
      _cache.clear();
      notifyListeners();
      return;
    }
    notifyListeners();
    loadReports();
    try {
      _stopListening = _service.listen(_applyChange);
    } catch (_) {
      // No live updates; pull to refresh still works.
    }
  }

  Report? byId(String id) {
    for (final r in _reports) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<void> loadReports() async {
    isLoading = true;
    error = null;
    if (_reports.isEmpty) {
      // Show the saved copy at once while the server answers.
      final saved = await _cache.load();
      if (saved != null && _reports.isEmpty) {
        _reports = saved.reports;
        lastUpdated = saved.savedAt;
      }
    }
    notifyListeners();
    try {
      _reports = await _service.fetchReports();
      isOffline = false;
      lastUpdated = DateTime.now();
      await _cache.save(_reports);
    } catch (e) {
      if (_reports.isEmpty) {
        error = ReportService.describe(e);
      } else {
        isOffline = true;
      }
    }
    isLoading = false;
    notifyListeners();
  }

  /// Posts a report and returns the saved copy (with its real id).
  /// Errors are re-thrown so the New Report screen can show them.
  Future<Report> addReport(Report report, {XFile? photo}) async {
    isPosting = true;
    notifyListeners();
    try {
      final saved = await _service.addReport(report, photo: photo);
      _put(saved);
      return saved;
    } finally {
      isPosting = false;
      notifyListeners();
    }
  }

  Future<void> markRecovered(String id) async {
    await _service.updateStatus(id, ReportStatus.recovered);
    final report = byId(id);
    if (report != null) _put(report.copyWith(status: ReportStatus.recovered));
    notifyListeners();
  }

  /// A report posted or changed on another phone (Supabase Realtime).
  void _applyChange(Report report) {
    _put(report);
    notifyListeners();
  }

  /// Adds or replaces one report, keeping the newest first.
  void _put(Report report) {
    _reports = [
      report,
      for (final r in _reports)
        if (r.id != report.id) r,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  }

  /// Search screen: text query plus optional category, building and date.
  List<Report> search({
    String query = '',
    String? category,
    String? buildingId,
    DateTime? onDate,
  }) {
    final q = query.trim().toLowerCase();
    return _reports.where((r) {
      if (q.isNotEmpty &&
          !r.title.toLowerCase().contains(q) &&
          !r.description.toLowerCase().contains(q)) {
        return false;
      }
      if (category != null && r.category != category) return false;
      if (buildingId != null && r.buildingId != buildingId) return false;
      if (onDate != null &&
          (r.occurredAt.year != onDate.year ||
              r.occurredAt.month != onDate.month ||
              r.occurredAt.day != onDate.day)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  void dispose() {
    _stopListening?.call();
    super.dispose();
  }
}
