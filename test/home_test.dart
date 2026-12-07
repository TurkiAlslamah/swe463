import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/models/report.dart';
import 'package:laqait/screens/home_screen.dart';

import 'fakes.dart';

Report found(String id, DateTime at,
        {ReportStatus status = ReportStatus.active, String building = '22'}) =>
    Report(
      id: id,
      type: ReportType.found,
      title: 'Item $id',
      description: '',
      category: 'Other',
      buildingId: building,
      occurredAt: at,
      status: status,
      ownerId: 'u2',
    );

void main() {
  final now = DateTime(2026, 12, 8, 15);

  group('Home headline', () {
    test('counts open found reports from today', () {
      final reports = [
        found('a', DateTime(2026, 12, 8, 9)),
        found('b', DateTime(2026, 12, 8, 1)),
        found('c', DateTime(2026, 12, 7, 23)), // yesterday
        found('d', DateTime(2026, 12, 8, 10), status: ReportStatus.recovered),
      ];
      expect(HomeScreen.headline(reports, now),
          ('2 things were found', 'on campus today'));
    });

    test('uses the singular for one item', () {
      expect(HomeScreen.headline([found('a', DateTime(2026, 12, 8, 9))], now),
          ('1 thing was found', 'on campus today'));
    });

    test('falls back to this week, then to a prompt', () {
      expect(HomeScreen.headline([found('a', DateTime(2026, 12, 3))], now),
          ('1 thing was found', 'on campus this week'));
      expect(HomeScreen.headline([found('a', DateTime(2026, 11, 20))], now),
          ('Lost something?', "Post it and we'll keep watch"));
      expect(HomeScreen.headline(const [], now).$1, 'Lost something?');
    });
  });

  test('busiest building has the most open reports', () {
    final groups = <String, List<Report>>{};
    for (final r in sampleReports()) {
      if (r.status == ReportStatus.active) {
        groups.putIfAbsent(r.buildingId, () => []).add(r);
      }
    }
    expect(groups['22']!.length, 2);
    expect(HomeScreen.busiestBuilding(groups), anyOf('22', '6'));
    expect(HomeScreen.busiestBuilding(const {}), isNull);
  });
}
