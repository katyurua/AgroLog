import 'package:agro_log/core/constants/nutrient_elements.dart';
import 'package:agro_log/core/utils/nutrient_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NutrientCalculator', () {
    test('calculates NPK and elemental P/K accurately from 20-20-20 fertilizer',
        () {
      final res = NutrientCalculator.calculateMacro(
        massGrams: 100.0,
        nPercent: 20.0,
        p2o5Percent: 20.0,
        k2oPercent: 20.0,
      );

      expect(res.totalFertilizerG, closeTo(100.0, 1e-6));
      expect(res.nG, closeTo(20.0, 1e-6));
      expect(res.p2o5G, closeTo(20.0, 1e-6));
      expect(res.k2oG, closeTo(20.0, 1e-6));
      expect(res.pElementalG, closeTo(20.0 * NutrientConstants.p2o5ToP, 1e-5));
      expect(res.kElementalG, closeTo(20.0 * NutrientConstants.k2oToK, 1e-5));
    });

    test('resolves mass grams from dilution ratio, ppm, and liquid ml', () {
      // 1:1000 dilution in 10L water -> 10 ml * density 1.2 = 12 g
      final fromRatio = NutrientCalculator.resolveMassGrams(
        amount: 1000,
        unit: 'ratio',
        densityGPerMl: 1.2,
        waterLiters: 10,
      );
      expect(fromRatio, closeTo(12.0, 1e-6));

      // 50 ppm in 20L water -> 50 * 20 / 1000 = 1.0 g
      final fromPpm = NutrientCalculator.resolveMassGrams(
        amount: 50,
        unit: 'ppm',
        waterLiters: 20,
      );
      expect(fromPpm, closeTo(1.0, 1e-6));

      // 25 ml liquid with density 1.15 -> 28.75 g
      final fromMl = NutrientCalculator.resolveMassGrams(
        amount: 25,
        unit: 'ml',
        densityGPerMl: 1.15,
      );
      expect(fromMl, closeTo(28.75, 1e-6));
    });

    test('calculates secondary & micronutrient totals accurately', () {
      final res = NutrientCalculator.calculateMicro(
        massGrams: 50.0,
        elementPercents: {'Ca': 15.0, 'B': 2.0, 'Fe': 6.0},
      );
      expect(res.microElementsG['Ca'], closeTo(7.5, 1e-6));
      expect(res.microElementsG['B'], closeTo(1.0, 1e-6));
      expect(res.microElementsG['Fe'], closeTo(3.0, 1e-6));

      final caNitrate = NutrientCalculator.calculateMicro(
        massGrams: 100.0,
        elementPercents: {'Ca': 19.0},
        nPercent: 15.5,
      );
      expect(caNitrate.nG, closeTo(15.5, 1e-6));
      expect(caNitrate.microElementsG['Ca'], closeTo(19.0, 1e-6));
      expect(caNitrate.microFertilizerG, closeTo(100.0, 1e-6));
    });

    test('dilution and PPM tank mix helpers are consistent', () {
      final ratioRes = NutrientCalculator.fromDilutionRatio(
          waterLiters: 15, dilutionRatio: 1000);
      expect(ratioRes.productMlOrG, closeTo(15.0, 1e-6));
      expect(ratioRes.approxPpm, closeTo(1000.0, 1e-6));

      final ppmRes =
          NutrientCalculator.fromTargetPpm(waterLiters: 10, targetPpm: 100);
      expect(ppmRes.productGrams, closeTo(1.0, 1e-6));
      expect(ppmRes.equivalentRatio, closeTo(10000.0, 1e-6));
    });

    test('guards against NaN, Infinity, missing waterLiters, and symbol casing',
        () {
      expect(
        NutrientCalculator.resolveMassGrams(amount: double.nan, unit: 'g'),
        0.0,
      );
      expect(
        NutrientCalculator.resolveMassGrams(amount: double.infinity, unit: 'kg'),
        0.0,
      );
      expect(
        NutrientCalculator.resolveMassGrams(amount: 1000, unit: 'ratio'),
        0.0,
      );
      expect(
        NutrientCalculator.resolveMassGrams(
          amount: 50,
          unit: 'ppm',
          waterLiters: 0,
        ),
        0.0,
      );
      final a = NutrientCalculator.calculateMicro(
        massGrams: 10,
        elementPercents: {'ca': 10},
      );
      final b = NutrientCalculator.calculateMicro(
        massGrams: 10,
        elementPercents: {'Ca': 20},
      );
      final merged = a + b;
      expect(merged.microElementsG.length, 1);
      expect(merged.microElementsG['Ca'], closeTo(3.0, 1e-6));
    });
  });
}
