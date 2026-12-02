import 'package:agro_log/data/models/care_plan.dart';
import 'package:agro_log/data/models/macro_fertilizer.dart';
import 'package:agro_log/data/models/photo_log.dart';
import 'package:agro_log/data/models/plant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SyncEntity serialization round-trip', () {
    test('MacroFertilizer toJson/fromJson preserves all fields', () {
      const fert = MacroFertilizer(
        id: 'f-1',
        name: '花多多1号',
        brand: 'Peters',
        nPercent: 20,
        p2o5Percent: 20,
        k2oPercent: 20,
        densityGPerMl: 1.0,
        extraMicroPercent: {'Mg': 0.5, 'Fe': 0.1},
        createdAt: 1700000000000,
        updatedAt: 1700000001000,
      );
      final json = fert.toJson();
      expect(json['type_'], 'macro_fertilizer');
      final restored = MacroFertilizer.fromJson(json);
      expect(restored.id, fert.id);
      expect(restored.name, fert.name);
      expect(restored.extraMicroPercent['Mg'], 0.5);
    });

    test('PhotoLog preserves tags across JSON serialization', () {
      const log = PhotoLog(
        id: 'p-1',
        plantId: 'plant-1',
        loggedAt: 1700000000000,
        caption: '秋季落叶记录',
        tags: ['落叶', '休眠期'],
        imageFilename: 'abc.webp',
        imageWidth: 1280,
        imageHeight: 960,
        createdAt: 1700000000000,
        updatedAt: 1700000000000,
      );
      final restored = PhotoLog.fromJson(log.toJson());
      expect(restored.tags, ['落叶', '休眠期']);
      expect(restored.imageFilename, 'abc.webp');
    });

    test('Plant tombstone soft delete preserves deletedAt', () {
      const plant = Plant(
        id: 'pl-1',
        name: '蓝莓',
        plantedDate: 1700000000000,
        createdAt: 1700000000000,
        updatedAt: 1700000005000,
        deletedAt: 1700000005000,
      );
      final restored = Plant.fromJson(plant.toJson());
      expect(restored.deletedAt, 1700000005000);
    });

    test('CarePlan supports multiple plantIds and legacy plant_id fallback', () {
      const plan = CarePlan(
        id: 'cp-1',
        plantIds: ['p-1', 'p-2'],
        title: '统一追肥',
        inputType: 'macro_fertilizer',
        inputId: 'f-1',
        dosageAmount: 10,
        dosageUnit: 'g',
        createdAt: 1700000000000,
        updatedAt: 1700000000000,
      );
      final restored = CarePlan.fromJson(plan.toJson());
      expect(restored.plantIds, ['p-1', 'p-2']);
      expect(restored.targetsPlant('p-2'), isTrue);

      final legacy = CarePlan.fromDbMap({
        'id': 'cp-legacy',
        'plant_id': 'p-legacy',
        'title': '旧版单植物方案',
        'input_type': 'macro_fertilizer',
        'input_id': 'f-1',
        'dosage_amount': 5.0,
        'dosage_unit': 'g',
        'created_at': 1700000000000,
        'updated_at': 1700000000000,
      });
      expect(legacy.plantIds, ['p-legacy']);
    });
  });
}
