import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/models/report.dart';
import 'package:laqait/providers/reports_provider.dart';
import 'package:laqait/providers/saved_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReportsProvider (local demo data)', () {
    late ReportsProvider provider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      provider = ReportsProvider(service: FakeReportService());
      await provider.loadReports();
    });

    test('loads found and lost reports', () {
      expect(provider.isLoading, isFalse);
      expect(provider.error, isNull);
      expect(provider.found, isNotEmpty);
      expect(provider.lost, isNotEmpty);
      expect(provider.found.every((r) => r.type == ReportType.found), isTrue);
      expect(provider.lost.every((r) => r.type == ReportType.lost), isTrue);
    });

    test('text search looks at the title (any case)', () {
      final titles = provider.search(query: 'AIRPODS').map((r) => r.title);
      expect(titles, contains('Black AirPods case'));
    });

    test('category and building filters work together', () {
      final keys = provider.search(category: 'Keys');
      expect(keys, isNotEmpty);
      expect(keys.every((r) => r.category == 'Keys'), isTrue);

      final keysIn22 = provider.search(category: 'Keys', buildingId: '22');
      expect(keysIn22, isNotEmpty);
      expect(
          keysIn22.every((r) => r.category == 'Keys' && r.buildingId == '22'),
          isTrue);
    });

    test('date filter keeps only reports from that day', () {
      final today = DateTime.now();
      final results = provider.search(onDate: today);
      expect(results, isNotEmpty);
      expect(results.every((r) => r.occurredAt.day == today.day), isTrue);
    });

    test('no match returns an empty list (empty state)', () {
      expect(provider.search(query: 'umbrella'), isEmpty);
    });

    test('markRecovered changes the status', () async {
      final id = provider.found.first.id;
      await provider.markRecovered(id);
      expect(provider.byId(id)!.status, ReportStatus.recovered);
    });

    test('text search also looks at the description', () {
      final ids = provider.search(query: 'prayer room').map((r) => r.id);
      expect(ids, ['r5']);
    });

    test('spaces around the search text are ignored', () {
      final ids = provider.search(query: '  airpods  ').map((r) => r.id);
      expect(ids, ['r1']);
    });

    test('text, category, building and date filters work together', () {
      // Two "Casio calculator" reports in Building 6: found today (r6)
      // and lost yesterday (r8).
      final both = provider.search(
          query: 'calculator', category: 'Electronics', buildingId: '6');
      expect(both.map((r) => r.id), unorderedEquals(['r6', 'r8']));

      final today = provider.search(
        query: 'calculator',
        category: 'Electronics',
        buildingId: '6',
        onDate: DateTime.now(),
      );
      expect(today.map((r) => r.id), ['r6']);
    });

    test('filters that do not fit together give no results', () {
      expect(provider.search(query: 'calculator', category: 'Keys'), isEmpty);
      expect(provider.search(category: 'Bags', buildingId: '22'), isEmpty);
      expect(
        provider.search(query: 'airpods', onDate: DateTime(2020, 1, 1)),
        isEmpty,
      );
    });
  });

  // The basic offline cases (saved copy shown, error when nothing is
  // saved) are in report_service_test.dart. These check what the Search
  // and Saved Reports screens rely on.
  group('ReportsProvider offline, as the screens see it', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('a failed refresh keeps the list on screen', () async {
      final service = FakeReportService();
      final provider = ReportsProvider(service: service);
      await provider.loadReports();
      final count = provider.reports.length;
      final updated = provider.lastUpdated;

      service.offline = true;
      await provider.loadReports();
      expect(provider.isLoading, isFalse);
      expect(provider.error, isNull);
      expect(provider.isOffline, isTrue);
      expect(provider.reports.length, count);
      // The time still says when the list really came from the server.
      expect(provider.lastUpdated, updated);
    });

    test('lastUpdated is the time the offline copy was saved', () async {
      final savedAt = DateTime.utc(2026, 12, 1, 8, 30);
      SharedPreferences.setMockInitialValues({
        'reports_cache_v1': jsonEncode({
          'saved_at': savedAt.toIso8601String(),
          'reports': [for (final r in sampleReports()) r.toMap()],
        }),
      });
      final provider =
          ReportsProvider(service: FakeReportService()..offline = true);
      await provider.loadReports();
      expect(provider.isOffline, isTrue);
      expect(provider.lastUpdated, savedAt.toLocal());
    });

    test('search works on the offline copy', () async {
      final service = FakeReportService();
      await ReportsProvider(service: service).loadReports(); // fills cache

      service.offline = true;
      final provider = ReportsProvider(service: service);
      await provider.loadReports();
      expect(provider.isOffline, isTrue);
      final keys = provider.search(category: 'Keys');
      expect(keys.map((r) => r.id), unorderedEquals(['r3', 'r9']));
    });
  });

  group('SavedProvider (shared_preferences)', () {
    test('toggle saves, persists and removes an id', () async {
      SharedPreferences.setMockInitialValues({});
      final saved = SavedProvider();
      await saved.load();

      await saved.toggle('r1');
      expect(saved.isSaved('r1'), isTrue);

      // A new provider reads the same id back from the phone storage.
      final reopened = SavedProvider();
      await reopened.load();
      expect(reopened.isSaved('r1'), isTrue);

      await saved.toggle('r1');
      expect(saved.isSaved('r1'), isFalse);
    });
  });
}
