import 'package:agro_log/data/models/application_log.dart';
import 'package:agro_log/data/models/care_plan.dart';
import 'package:agro_log/data/models/plant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CarePlan & nullable copyWith', () {
    test('target_amount completion and overdue detection work accurately', () {
      final now = DateTime.now();
      final yesterdayMs =
          DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1)).millisecondsSinceEpoch;
      final plan = CarePlan(
        id: 'cp-1',
        plantIds: const ['p-1'],
        title: '追肥计划',
        inputType: 'macro_fertilizer',
        inputId: 'm-1',
        dosageAmount: 10,
        dosageUnit: 'g',
        planMode: 'target_amount',
        targetTotalAmount: 30,
        completedAmount: 20,
        deadlineAt: yesterdayMs,
        createdAt: 1,
        updatedAt: 1,
      );

      expect(plan.isCompleted, isFalse);
      expect(plan.isOverdue, isTrue);
      expect(plan.isDueNow, isTrue);

      final done = plan.copyWith(completedAmount: 30);
      expect(done.isCompleted, isTrue);
      expect(done.isOverdue, isFalse);
      expect(done.isDueNow, isFalse);

      // Verify sentinel copyWith can explicitly clear nullable fields to null
      final cleared = done.copyWith(deadlineAt: null, lastExecutedAt: null);
      expect(cleared.deadlineAt, isNull);
      expect(cleared.lastExecutedAt, isNull);
    });

    test('Plant and ApplicationLog copyWith can clear nullable fields', () {
      final plant = Plant(
        id: 'p-1',
        name: '番茄',
        plantedDate: 1000,
        areaSqm: 2.5,
        expectedHarvestDays: 90,
        deletedAt: 5000,
        createdAt: 1,
        updatedAt: 1,
      );
      final restored = plant.copyWith(
        areaSqm: null,
        expectedHarvestDays: null,
        deletedAt: null,
      );
      expect(restored.areaSqm, isNull);
      expect(restored.expectedHarvestDays, isNull);
      expect(restored.deletedAt, isNull);

      final log = ApplicationLog(
        id: 'l-1',
        plantId: 'p-1',
        carePlanId: 'cp-1',
        inputType: 'macro_fertilizer',
        inputId: 'm-1',
        amount: 10,
        unit: 'g',
        waterVolumeLiters: 5,
        resolvedMassGrams: 10,
        appliedAt: 2000,
        safeHarvestDate: 9000,
        createdAt: 1,
        updatedAt: 1,
      );
      final logCleared = log.copyWith(
        carePlanId: null,
        waterVolumeLiters: null,
        safeHarvestDate: null,
      );
      expect(logCleared.carePlanId, isNull);
      expect(logCleared.waterVolumeLiters, isNull);
      expect(logCleared.safeHarvestDate, isNull);
    });
  });
}
