import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/services/building_service.dart';
import 'package:laqait/widgets/campus_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads every building from assets/buildings.json', () async {
    final buildings = await BuildingService.loadAll();
    expect(buildings, isNotEmpty);
    expect(buildings.map((b) => b.id), containsAll(['22', 'library', '76']));
  });

  test('find() returns the building or null', () async {
    final buildings = await BuildingService.loadAll();
    expect(BuildingService.find(buildings, '22')?.name, 'Building 22');
    expect(BuildingService.find(buildings, 'nope'), isNull);
  });

  test('building ids are unique', () async {
    final buildings = await BuildingService.loadAll();
    final ids = buildings.map((b) => b.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('every building has a positive number; the library is number 8',
      () async {
    final buildings = await BuildingService.loadAll();
    for (final b in buildings) {
      expect(b.number, greaterThan(0), reason: b.name);
    }
    final library = BuildingService.find(buildings, 'library');
    expect(library, isNotNull);
    expect(library!.number, 8);
    expect(library.name, 'Library');
  });

  test('find() returns null for an unknown id or an empty list', () async {
    final buildings = await BuildingService.loadAll();
    expect(BuildingService.find(buildings, '999'), isNull);
    expect(BuildingService.find(buildings, ''), isNull);
    expect(BuildingService.find(const [], '22'), isNull);
  });

  test('every building can be found and tapped on the campus map', () async {
    final map = await CampusMapData.load();
    for (final b in await BuildingService.loadAll()) {
      final center = map.centerOf(b.id);
      expect(center, isNotNull, reason: '${b.name} has no centre on the map');
      // Tapping the centre must select the same building (map picker).
      expect(map.buildingAt(center!), b.id, reason: b.name);
    }
  });
}