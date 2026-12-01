import '../constants/nutrient_elements.dart';

/// Result of nutrient calculation for one or more fertilization logs.
class NutrientSummary {
  final double totalFertilizerG;
  final double nG;
  final double p2o5G;
  final double k2oG;
  final double pElementalG;
  final double kElementalG;
  final Map<String, double> microElementsG;

  const NutrientSummary({
    this.totalFertilizerG = 0,
    this.nG = 0,
    this.p2o5G = 0,
    this.k2oG = 0,
    this.pElementalG = 0,
    this.kElementalG = 0,
    this.microElementsG = const {},
  });

  NutrientSummary operator +(NutrientSummary other) {
    final mergedMicro = Map<String, double>.from(microElementsG);
    for (final entry in other.microElementsG.entries) {
      mergedMicro[entry.key] = (mergedMicro[entry.key] ?? 0) + entry.value;
    }
    return NutrientSummary(
      totalFertilizerG: totalFertilizerG + other.totalFertilizerG,
      nG: nG + other.nG,
      p2o5G: p2o5G + other.p2o5G,
      k2oG: k2oG + other.k2oG,
      pElementalG: pElementalG + other.pElementalG,
      kElementalG: kElementalG + other.kElementalG,
      microElementsG: mergedMicro,
    );
  }
}

class NutrientCalculator {
  NutrientCalculator._();

  /// Convert user-entered amount + unit into grams (massG).
  ///
  /// Supported [unit]:
  /// - 'g': grams directly
  /// - 'kg': kilograms * 1000
  /// - 'mg': milligrams / 1000
  /// - 'ml': milliliters * [densityGPerMl]
  /// - 'L': liters * 1000 * [densityGPerMl]
  /// - 'ratio' (or '倍'): dilution ratio (e.g. 1000 means 1:1000), requires [waterLiters]
  /// - 'ppm': mg/L, requires [waterLiters]
  static double resolveMassGrams({
    required double amount,
    required String unit,
    double densityGPerMl = 1.0,
    double? waterLiters,
  }) {
    if (amount <= 0) return 0.0;
    final safeDensity = densityGPerMl > 0 ? densityGPerMl : 1.0;
    switch (unit.toLowerCase()) {
      case 'g':
        return amount;
      case 'kg':
        return amount * 1000.0;
      case 'mg':
        return amount / 1000.0;
      case 'ml':
        return amount * safeDensity;
      case 'l':
        return amount * 1000.0 * safeDensity;
      case 'ratio':
      case '倍':
      case 'dilution':
        final liters = (waterLiters ?? 0) > 0 ? waterLiters! : 1.0;
        // 1:amount dilution in liters -> (liters * 1000 ml) / amount
        final mlOrG = (liters * 1000.0) / amount;
        return mlOrG * safeDensity;
      case 'ppm':
        final liters = (waterLiters ?? 0) > 0 ? waterLiters! : 1.0;
        // 1 ppm = 1 mg/L -> total mg = amount * liters -> g = mg / 1000
        return (amount * liters) / 1000.0;
      default:
        return amount;
    }
  }

  /// Calculate NPK and elemental P/K from a macronutrient fertilizer application.
  static NutrientSummary calculateMacro({
    required double massGrams,
    required double nPercent,
    required double p2o5Percent,
    required double k2oPercent,
    Map<String, double> extraMicroPercent = const {},
  }) {
    if (massGrams <= 0) return const NutrientSummary();
    final nG = massGrams * (nPercent.clamp(0.0, 100.0) / 100.0);
    final p2o5G = massGrams * (p2o5Percent.clamp(0.0, 100.0) / 100.0);
    final k2oG = massGrams * (k2oPercent.clamp(0.0, 100.0) / 100.0);
    final pElemG = p2o5G * NutrientConstants.p2o5ToP;
    final kElemG = k2oG * NutrientConstants.k2oToK;

    final microG = <String, double>{};
    for (final entry in extraMicroPercent.entries) {
      if (entry.value > 0) {
        microG[entry.key] = massGrams * (entry.value.clamp(0.0, 100.0) / 100.0);
      }
    }

    return NutrientSummary(
      totalFertilizerG: massGrams,
      nG: nG,
      p2o5G: p2o5G,
      k2oG: k2oG,
      pElementalG: pElemG,
      kElementalG: kElemG,
      microElementsG: microG,
    );
  }

  /// Calculate secondary & micronutrient amounts from a micro-fertilizer application.
  static NutrientSummary calculateMicro({
    required double massGrams,
    required Map<String, double> elementPercents,
  }) {
    if (massGrams <= 0) return const NutrientSummary();
    final microG = <String, double>{};
    for (final entry in elementPercents.entries) {
      if (entry.value > 0) {
        microG[entry.key] = massGrams * (entry.value.clamp(0.0, 100.0) / 100.0);
      }
    }
    return NutrientSummary(
      totalFertilizerG: massGrams,
      microElementsG: microG,
    );
  }

  /// Dilution calculator: given water volume (L) and dilution ratio (e.g. 1000 for 1:1000),
  /// returns required product amount in ml (or g if density=1) and approximate ppm.
  static ({double productMlOrG, double approxPpm}) fromDilutionRatio({
    required double waterLiters,
    required double dilutionRatio,
  }) {
    if (waterLiters <= 0 || dilutionRatio <= 0) {
      return (productMlOrG: 0.0, approxPpm: 0.0);
    }
    final productMlOrG = (waterLiters * 1000.0) / dilutionRatio;
    final approxPpm = 1000000.0 / dilutionRatio;
    return (productMlOrG: productMlOrG, approxPpm: approxPpm);
  }

  /// PPM calculator: given water volume (L) and target ppm (mg/L),
  /// returns required product mass in grams (or ml for density=1) and equivalent dilution ratio.
  static ({double productGrams, double equivalentRatio}) fromTargetPpm({
    required double waterLiters,
    required double targetPpm,
  }) {
    if (waterLiters <= 0 || targetPpm <= 0) {
      return (productGrams: 0.0, equivalentRatio: 0.0);
    }
    final productGrams = (targetPpm * waterLiters) / 1000.0;
    final equivalentRatio = 1000000.0 / targetPpm;
    return (productGrams: productGrams, equivalentRatio: equivalentRatio);
  }
}
