/// Built-in secondary & micronutrient elements and agricultural conversion constants.
class NutrientElementDef {
  final String symbol;
  final String nameZh;
  final String nameEn;
  final bool isSecondary; // true = 中量元素, false = 微量元素
  final String defaultUnit;

  const NutrientElementDef({
    required this.symbol,
    required this.nameZh,
    required this.nameEn,
    required this.isSecondary,
    this.defaultUnit = '%',
  });

  String get displayName => '$symbol ($nameZh)';
}

class NutrientConstants {
  NutrientConstants._();

  /// P2O5 -> P elemental conversion factor: (2 * 30.97376) / (2 * 30.97376 + 5 * 15.999)
  static const double p2o5ToP = 0.43642;

  /// K2O -> K elemental conversion factor: (2 * 39.0983) / (2 * 39.0983 + 15.999)
  static const double k2oToK = 0.83015;

  /// CaO -> Ca elemental conversion factor: 40.078 / (40.078 + 15.999)
  static const double caoToCa = 0.71469;

  /// MgO -> Mg elemental conversion factor: 24.305 / (24.305 + 15.999)
  static const double mgoToMg = 0.60304;

  static const List<NutrientElementDef> builtInMicroElements = [
    // 中量元素 (Secondary Nutrients)
    NutrientElementDef(symbol: 'Ca', nameZh: '钙', nameEn: 'Calcium', isSecondary: true),
    NutrientElementDef(symbol: 'Mg', nameZh: '镁', nameEn: 'Magnesium', isSecondary: true),
    NutrientElementDef(symbol: 'S', nameZh: '硫', nameEn: 'Sulfur', isSecondary: true),
    NutrientElementDef(symbol: 'Si', nameZh: '硅', nameEn: 'Silicon', isSecondary: true),

    // 微量元素 (Micronutrients)
    NutrientElementDef(symbol: 'Fe', nameZh: '铁', nameEn: 'Iron', isSecondary: false),
    NutrientElementDef(symbol: 'Mn', nameZh: '锰', nameEn: 'Manganese', isSecondary: false),
    NutrientElementDef(symbol: 'Zn', nameZh: '锌', nameEn: 'Zinc', isSecondary: false),
    NutrientElementDef(symbol: 'Cu', nameZh: '铜', nameEn: 'Copper', isSecondary: false),
    NutrientElementDef(symbol: 'B', nameZh: '硼', nameEn: 'Boron', isSecondary: false),
    NutrientElementDef(symbol: 'Mo', nameZh: '钼', nameEn: 'Molybdenum', isSecondary: false),
    NutrientElementDef(symbol: 'Cl', nameZh: '氯', nameEn: 'Chlorine', isSecondary: false),
    NutrientElementDef(symbol: 'Ni', nameZh: '镍', nameEn: 'Nickel', isSecondary: false),
    NutrientElementDef(symbol: 'Co', nameZh: '钴', nameEn: 'Cobalt', isSecondary: false),
    NutrientElementDef(symbol: 'Se', nameZh: '硒', nameEn: 'Selenium', isSecondary: false),
  ];

  static NutrientElementDef? findBySymbol(String symbol) {
    for (final e in builtInMicroElements) {
      if (e.symbol.toLowerCase() == symbol.toLowerCase()) {
        return e;
      }
    }
    return null;
  }
}
