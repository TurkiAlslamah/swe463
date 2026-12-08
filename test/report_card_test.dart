import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/models/report.dart';
import 'package:laqait/theme/app_theme.dart';
import 'package:laqait/widgets/report_card.dart';

void main() {
  Report report(ReportType type, {String building = '22'}) => Report(
        id: 'r1',
        type: type,
        title: 'Black AirPods case',
        description: 'Found on a desk in room 120.',
        category: 'Electronics',
        buildingId: building,
        occurredAt: DateTime.now(),
        status: ReportStatus.active,
        ownerId: 'u2',
      );

  Future<void> pumpCard(WidgetTester tester, ReportCard card) {
    return tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: ListView(children: [card])),
    ));
  }

  testWidgets('shows the title, building and date', (tester) async {
    await pumpCard(tester, ReportCard(report: report(ReportType.found)));

    expect(find.text('Black AirPods case'), findsOneWidget);
    expect(find.text('Building 22 · Today'), findsOneWidget);
  });

  testWidgets('the library is shown by its name', (tester) async {
    await pumpCard(
      tester,
      ReportCard(report: report(ReportType.lost, building: 'library')),
    );

    expect(find.textContaining('Library'), findsOneWidget);
  });

  testWidgets('showType adds a Found or Lost tag', (tester) async {
    await pumpCard(
      tester,
      ReportCard(report: report(ReportType.found), showType: true),
    );
    expect(find.text('Found'), findsOneWidget);
    expect(find.text('Lost'), findsNothing);

    await pumpCard(
      tester,
      ReportCard(report: report(ReportType.lost), showType: true),
    );
    expect(find.text('Lost'), findsOneWidget);
    expect(find.text('Found'), findsNothing);
  });

  testWidgets('no tag when showType is false', (tester) async {
    await pumpCard(tester, ReportCard(report: report(ReportType.found)));

    expect(find.text('Found'), findsNothing);
    expect(find.text('Lost'), findsNothing);
  });

  testWidgets('tapping the card calls onTap', (tester) async {
    var taps = 0;
    await pumpCard(
      tester,
      ReportCard(report: report(ReportType.found), onTap: () => taps++),
    );

    await tester.tap(find.text('Black AirPods case'));
    expect(taps, 1);
  });

  test('formatDate says Today, Yesterday or a short date', () {
    final now = DateTime.now();
    expect(ReportCard.formatDate(now), 'Today');
    expect(ReportCard.formatDate(now.subtract(const Duration(days: 1))),
        'Yesterday');
    expect(ReportCard.formatDate(DateTime(2024, 11, 3)), 'Nov 3');
  });
}