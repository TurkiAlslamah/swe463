import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/models/building.dart';
import 'package:laqait/models/match_notification.dart';
import 'package:laqait/providers/notifications_provider.dart';
import 'package:laqait/screens/notifications_screen.dart';

import 'fakes.dart';

void main() {
  test('loads alerts and counts the unread ones', () async {
    final service = FakeNotificationService(items: [
      matchAlert('n1'),
      matchAlert('n2', read: true),
    ]);
    final notes = NotificationsProvider(service: service)..setUser(me);
    await notes.load();
    expect(notes.items.length, 2);
    expect(notes.unreadCount, 1);
    expect(service.isListening, isTrue);
  });

  test('a new match arrives live and is announced once', () async {
    final service = FakeNotificationService();
    final notes = NotificationsProvider(service: service)..setUser(me);
    await notes.load();
    final announced = <MatchNotification>[];
    notes.arrivals.listen(announced.add);

    service.arrive(matchAlert('n9'));
    await pumpEventQueue();
    expect(notes.unreadCount, 1);
    expect(announced.single.id, 'n9');
  });

  test('mark read is saved, and undone if saving fails', () async {
    final service = FakeNotificationService(items: [
      matchAlert('n1'),
      matchAlert('n2'),
    ]);
    final notes = NotificationsProvider(service: service)..setUser(me);
    await notes.load();

    await notes.markRead('n1');
    expect(notes.unreadCount, 1);
    expect(service.items.firstWhere((n) => n.id == 'n1').isRead, isTrue);

    service.offline = true;
    await notes.markRead('n2');
    expect(notes.unreadCount, 1, reason: 'n2 goes back to unread');

    service.offline = false;
    await notes.markAllRead();
    expect(notes.unreadCount, 0);
  });

  test('load error is kept and sign-out clears the list', () async {
    final service = FakeNotificationService()..offline = true;
    final notes = NotificationsProvider(service: service)..setUser(me);
    await notes.load();
    expect(notes.error, contains('No connection'));

    notes.setUser(null);
    expect(notes.items, isEmpty);
    expect(notes.error, isNull);
    expect(service.isListening, isFalse);
  });

  test('match card distance and date labels', () {
    const a =
        Building(id: '22', number: 22, name: '', lat: 26.3070, lon: 50.1460);
    const b =
        Building(id: '24', number: 24, name: '', lat: 26.3070, lon: 50.1490);
    expect(NotificationsScreen.distanceLabel(a, a), 'Same building');
    expect(NotificationsScreen.distanceLabel(a, b), '300 m apart');
    expect(NotificationsScreen.distanceLabel(a, null), '');

    final day = DateTime(2026, 12, 7, 9);
    expect(NotificationsScreen.daysApart(day, DateTime(2026, 12, 7, 22)),
        'Same day');
    expect(NotificationsScreen.daysApart(day, DateTime(2026, 12, 8, 1)),
        '1 day apart');
    expect(NotificationsScreen.daysApart(day, DateTime(2026, 12, 4)),
        '3 days apart');
  });
}
