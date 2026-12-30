import '../constants/nutrient_elements.dart';

/// Result of nutrient calculation for one or more fertilization logs,
/// keeping macronutrient and secondary/micronutrient totals strictly separated.
class NutrientSummary {
  final double totalFertilizerG;
  final double macroFertilizerG;
  final double microFertilizerG;
  final double nG;
  final double p2o5G;
  final double k2oG;
  final double pElementalG;
  final double kElementalG;
  final Map<String, double> microElementsG;

  const NutrientSummary({
    this.totalFertilizerG = 0,
    this.macroFertilizerG = 0,
    this.microFertilizerG = 0,
    this.nG = 0,
    this.p2o5G = 0,
    this.k2oG = 0,
    this.pElementalG = 0,
    this.kElementalG = 0,
    this.microElementsG = const {},
  });

  double get microElementsTotalG =>
      microElementsG.values.fold(0.0, (a, b) => a + b);

  static String normalizeElementSymbol(String raw) {
    final trimmed = raw.trim();
    return NutrientConstants.findBySymbol(trimmed)?.symbol ?? trimmed;
  }

  NutrientSummary operator +(NutrientSummary other) {
    final mergedMicro = <String, double>{};
    for (final entry in microElementsG.entries) {
      if (!entry.value.isFinite) continue;
      final key = normalizeElementSymbol(entry.key);
      mergedMicro[key] = (mergedMicro[key] ?? 0) + entry.value;
    }
    for (final entry in other.microElementsG.entries) {
      if (!entry.value.isFinite) continue;
      final key = normalizeElementSymbol(entry.key);
      mergedMicro[key] = (mergedMicro[key] ?? 0) + entry.value;
    }
    return NutrientSummary(
      totalFertilizerG: totalFertilizerG + other.totalFertilizerG,
      macroFertilizerG: macroFertilizerG + other.macroFertilizerG,
      microFertilizerG: microFertilizerG + other.microFertilizerG,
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

  static bool _isValidPositive(double v) => v.isFinite && v > 0;

  static double _clampPercent(double v) {
    if (!v.isFinite) return 0.0;
    return v.clamp(0.0, 100.0);
  }

  static double resolveMassGrams({
    required double amount,
    required String unit,
    double densityGPerMl = 1.0,
    double? waterLiters,
  }) {
    if (!_isValidPositive(amount)) return 0.0;
    final safeDensity =
        _isValidPositive(densityGPerMl) ? densityGPerMl : 1.0;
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
        if (waterLiters == null || !_isValidPositive(waterLiters)) {
          return 0.0;
        }
        final mlOrG = (waterLiters * 1000.0) / amount;
        return mlOrG * safeDensity;
      case 'ppm':
        if (waterLiters == null || !_isValidPositive(waterLiters)) {
          return 0.0;
        }
        return (amount * waterLiters) / 1000.0;
      default:
        return amount;
    }
  }

  static NutrientSummary calculateMacro({
    required double massGrams,
    required double nPercent,
    required double p2o5Percent,
    required double k2oPercent,
    Map<String, double> extraMicroPercent = const {},
  }) {
    if (!_isValidPositive(massGrams)) return const NutrientSummary();
    final nG = massGrams * (_clampPercent(nPercent) / 100.0);
    final p2o5G = massGrams * (_clampPercent(p2o5Percent) / 100.0);
    final k2oG = massGrams * (_clampPercent(k2oPercent) / 100.0);
    final pElemG = p2o5G * NutrientConstants.p2o5ToP;
    final kElemG = k2oG * NutrientConstants.k2oToK;

    final microG = <String, double>{};
    for (final entry in extraMicroPercent.entries) {
      if (_isValidPositive(entry.value)) {
        final key = NutrientSummary.normalizeElementSymbol(entry.key);
        final val = massGrams * (_clampPercent(entry.value) / 100.0);
        microG[key] = (microG[key] ?? 0.0) + val;
      }
    }

    return NutrientSummary(
      totalFertilizerG: massGrams,
      macroFertilizerG: massGrams,
      microFertilizerG: 0,
      nG: nG,
      p2o5G: p2o5G,
      k2oG: k2oG,
      pElementalG: pElemG,
      kElementalG: kElemG,
      microElementsG: microG,
    );
  }

  static NutrientSummary calculateMicro({
    required double massGrams,
    required Map<String, double> elementPercents,
    double nPercent = 0.0,
    double p2o5Percent = 0.0,
    double k2oPercent = 0.0,
  }) {
    if (!_isValidPositive(massGrams)) return const NutrientSummary();
    final nG = massGrams * (_clampPercent(nPercent) / 100.0);
    final p2o5G = massGrams * (_clampPercent(p2o5Percent) / 100.0);
    final k2oG = massGrams * (_clampPercent(k2oPercent) / 100.0);
    final microG = <String, double>{};
    for (final entry in elementPercents.entries) {
      if (_isValidPositive(entry.value)) {
        final key = NutrientSummary.normalizeElementSymbol(entry.key);
        final val = massGrams * (_clampPercent(entry.value) / 100.0);
        microG[key] = (microG[key] ?? 0.0) + val;
      }
    }
    return NutrientSummary(
      totalFertilizerG: massGrams,
      macroFertilizerG: 0,
      microFertilizerG: massGrams,
      nG: nG,
      p2o5G: p2o5G,
      k2oG: k2oG,
      pElementalG: p2o5G * NutrientConstants.p2o5ToP,
      kElementalG: k2oG * NutrientConstants.k2oToK,
      microElementsG: microG,
    );
  }

  static ({double productMlOrG, double approxPpm}) fromDilutionRatio({
    required double waterLiters,
    required double dilutionRatio,
  }) {
    if (!_isValidPositive(waterLiters) || !_isValidPositive(dilutionRatio)) {
      return (productMlOrG: 0.0, approxPpm: 0.0);
    }
    final productMlOrG = (waterLiters * 1000.0) / dilutionRatio;
    final approxPpm = 1000000.0 / dilutionRatio;
    return (productMlOrG: productMlOrG, approxPpm: approxPpm);
  }

  static ({double productGrams, double equivalentRatio}) fromTargetPpm({
    required double waterLiters,
    required double targetPpm,
  }) {
    if (!_isValidPositive(waterLiters) || !_isValidPositive(targetPpm)) {
      return (productGrams: 0.0, equivalentRatio: 0.0);
    }
    final productGrams = (targetPpm * waterLiters) / 1000.0;
    final equivalentRatio = 1000000.0 / targetPpm;
    return (productGrams: productGrams, equivalentRatio: equivalentRatio);
  }
}
