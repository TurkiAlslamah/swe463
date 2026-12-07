import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/models/report.dart';
import 'package:laqait/providers/reports_provider.dart';
import 'package:laqait/services/report_cache.dart';
import 'package:laqait/services/report_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

Report _draft() => Report(
      id: '',
      type: ReportType.found,
      title: 'Blue umbrella',
      description: 'Left in room 101',
      category: 'Other',
      buildingId: '22',
      occurredAt: DateTime(2026, 10, 15, 10, 30),
      status: ReportStatus.active,
      ownerId: 'u1',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Report model', () {
    test('survives a toMap / fromMap round trip', () {
      final r = _draft().copyWith(id: 'abc');
      final back = Report.fromMap(r.toMap());
      expect(back.id, 'abc');
      expect(back.type, ReportType.found);
      expect(back.title, 'Blue umbrella');
      expect(back.buildingId, '22');
      expect(back.occurredAt, r.occurredAt);
      expect(back.status, ReportStatus.active);
    });

    test('reads Supabase UTC times as local time', () {
      final r = Report.fromMap({
        'id': 'x',
        'type': 'lost',
        'title': 'Keys',
        'description': null,
        'category': 'Keys',
        'building_id': '59',
        'photo_url': null,
        'occurred_at': '2026-10-15T07:30:00+00:00',
        'status': 'active',
        'owner_id': 'u9',
      });
      expect(r.occurredAt.isUtc, isFalse);
      expect(r.occurredAt.toUtc(), DateTime.utc(2026, 10, 15, 7, 30));
      expect(r.description, '');
    });

    test('describe() keeps ReportFailure messages', () {
      expect(ReportService.describe(const ReportFailure('Oops')), 'Oops');
      expect(ReportService.describe(Exception('x')), contains('No connection'));
    });
  });

  group('ReportCache', () {
    test('saves and reads back the same reports', () async {
      final cache = ReportCache();
      expect(await cache.load(), isNull);

      await cache.save(sampleReports());
      final saved = await cache.load();
      expect(saved, isNotNull);
      expect(saved!.reports.length, sampleReports().length);
      expect(saved.reports.first.title, 'Black AirPods case');
      expect(DateTime.now().difference(saved.savedAt).inMinutes, 0);

      await cache.clear();
      expect(await cache.load(), isNull);
    });

    test('a broken saved copy is ignored', () async {
      SharedPreferences.setMockInitialValues({'reports_cache_v1': '{oops'});
      expect(await ReportCache().load(), isNull);
    });
  });

  group('ReportsProvider offline and live updates', () {
    test('shows the saved copy when the server cannot be reached', () async {
      final service = FakeReportService();
      await ReportsProvider(service: service).loadReports(); // fills cache

      service.offline = true;
      final provider = ReportsProvider(service: service);
      await provider.loadReports();
      expect(provider.error, isNull);
      expect(provider.isOffline, isTrue);
      expect(provider.lastUpdated, isNotNull);
      expect(provider.reports, isNotEmpty);

      service.offline = false;
      await provider.loadReports();
      expect(provider.isOffline, isFalse);
    });

    test('shows an error when offline with nothing saved', () async {
      final provider =
          ReportsProvider(service: FakeReportService()..offline = true);
      await provider.loadReports();
      expect(provider.reports, isEmpty);
      expect(provider.isOffline, isFalse);
      expect(provider.error, contains('No connection'));
    });

    test('a report posted on another phone appears at once', () async {
      final service = FakeReportService();
      final provider = ReportsProvider(service: service)..setUser(me);
      await provider.loadReports();
      expect(service.isListening, isTrue);

      service.push(_draft().copyWith(id: 'new1'));
      expect(provider.byId('new1')?.title, 'Blue umbrella');

      service
          .push(_draft().copyWith(id: 'new1', status: ReportStatus.recovered));
      expect(provider.byId('new1')?.status, ReportStatus.recovered);
      expect(provider.reports.where((r) => r.id == 'new1').length, 1);
    });

    test('signing out clears reports and stops listening', () async {
      final service = FakeReportService();
      final provider = ReportsProvider(service: service)..setUser(me);
      await provider.loadReports();
      expect(provider.mine, isNotEmpty);

      provider.setUser(null);
      expect(provider.reports, isEmpty);
      expect(service.isListening, isFalse);
      expect(await ReportCache().load(), isNull);
    });

    test('a new report goes first and offline posting fails', () async {
      final service = FakeReportService();
      final provider = ReportsProvider(service: service);
      await provider.loadReports();

      final saved = await provider
          .addReport(_draft().copyWith(id: '').copyWithDate(DateTime.now()));
      expect(provider.reports.first.id, saved.id);

      service.offline = true;
      expect(() => provider.addReport(_draft()), throwsA(isA<ReportFailure>()));
    });
  });
}

extension on Report {
  Report copyWithDate(DateTime when) => Report(
        id: id,
        type: type,
        title: title,
        description: description,
        category: category,
        buildingId: buildingId,
        occurredAt: when,
        status: status,
        ownerId: ownerId,
      );
}
