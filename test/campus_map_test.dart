import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/services/building_service.dart';
import 'package:laqait/widgets/campus_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CampusMapData (OpenStreetMap asset)', () {
    late CampusMapData map;

    setUpAll(() async => map = await CampusMapData.load());

    test('loads the campus layers', () {
      expect(map.size.width, greaterThan(1000));
      expect(map.buildings.length, greaterThan(300));
      expect(map.trees, isNotEmpty);
      expect(map.labels.map((l) => l.text), contains('Library'));
    });

    test('every building in buildings.json is on the map', () async {
      final buildings = await BuildingService.loadAll();
      for (final b in buildings) {
        expect(map.centerOf(b.id), isNotNull, reason: b.name);
      }
    });

    test('tapping a building returns its id', () {
      for (final id in ['22', 'library', '59']) {
        expect(map.buildingAt(map.centerOf(id)!), id);
      }
      expect(map.buildingAt(const Offset(1, 1)), isNull);
    });
  });
}
