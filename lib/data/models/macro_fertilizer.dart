import 'dart:convert';
import 'sync_entity.dart';

/// 大量元素肥料 (Macronutrient Fertilizer)
class MacroFertilizer implements SyncEntity {
  @override
  final String id;
  final String name;
  final String brand;
  final String form; // water_soluble | granular | liquid | organic | slow_release
  final double nPercent; // N %
  final double p2o5Percent; // P2O5 %
  final double k2oPercent; // K2O %
  final double densityGPerMl; // 液体比重 g/ml，固体默认 1.0
  final double? defaultDilutionRatio; // 默认稀释倍率，例如 1000 表示 1:1000
  final String? defaultUnit; // g, kg, ml, L, ratio, ppm
  final double? pricePerKg; // 参考单价 (元/kg)
  final double? phReference; // 参考 pH
  final double? ecReference; // 1g/L 参考 EC (mS/cm)
  final Map<String, double> extraMicroPercent; // 可选附带的中微量元素 %
  final String notes;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const MacroFertilizer({
    required this.id,
    required this.name,
    this.brand = '',
    this.form = 'water_soluble',
    required this.nPercent,
    required this.p2o5Percent,
    required this.k2oPercent,
    this.densityGPerMl = 1.0,
    this.defaultDilutionRatio,
    this.defaultUnit = 'g',
    this.pricePerKg,
    this.phReference,
    this.ecReference,
    this.extraMicroPercent = const {},
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'macro_fertilizer';

  String get npkLabel =>
      '${nPercent.toStringAsFixed(1)}-${p2o5Percent.toStringAsFixed(1)}-${k2oPercent.toStringAsFixed(1)}';

  static const Object _unset = Object();

  MacroFertilizer copyWith({
    String? name,
    String? brand,
    String? form,
    double? nPercent,
    double? p2o5Percent,
    double? k2oPercent,
    double? densityGPerMl,
    Object? defaultDilutionRatio = _unset,
    Object? defaultUnit = _unset,
    Object? pricePerKg = _unset,
    Object? phReference = _unset,
    Object? ecReference = _unset,
    Map<String, double>? extraMicroPercent,
    String? notes,
    int? updatedAt,
    Object? deletedAt = _unset,
  }) {
    return MacroFertilizer(
      id: id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      form: form ?? this.form,
      nPercent: nPercent ?? this.nPercent,
      p2o5Percent: p2o5Percent ?? this.p2o5Percent,
      k2oPercent: k2oPercent ?? this.k2oPercent,
      densityGPerMl: densityGPerMl ?? this.densityGPerMl,
      defaultDilutionRatio: identical(defaultDilutionRatio, _unset)
          ? this.defaultDilutionRatio
          : defaultDilutionRatio as double?,
      defaultUnit: identical(defaultUnit, _unset)
          ? this.defaultUnit
          : defaultUnit as String?,
      pricePerKg: identical(pricePerKg, _unset)
          ? this.pricePerKg
          : pricePerKg as double?,
      phReference: identical(phReference, _unset)
          ? this.phReference
          : phReference as double?,
      ecReference: identical(ecReference, _unset)
          ? this.ecReference
          : ecReference as double?,
      extraMicroPercent: extraMicroPercent ?? this.extraMicroPercent,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, _unset)
          ? this.deletedAt
          : deletedAt as int?,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'name': name,
        'brand': brand,
        'form': form,
        'n_percent': nPercent,
        'p2o5_percent': p2o5Percent,
        'k2o_percent': k2oPercent,
        'density_g_per_ml': densityGPerMl,
        'default_dilution_ratio': defaultDilutionRatio,
        'default_unit': defaultUnit,
        'price_per_kg': pricePerKg,
        'ph_reference': phReference,
        'ec_reference': ecReference,
        'extra_micro_json': jsonEncode(extraMicroPercent),
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory MacroFertilizer.fromDbMap(Map<String, dynamic> map) {
    final extraRaw = map['extra_micro_json'] as String? ?? '{}';
    final decoded = <String, double>{};
    try {
      final rawObj = jsonDecode(extraRaw);
      if (rawObj is Map) {
        for (final entry in rawObj.entries) {
          final v = entry.value;
          if (v is num && v.isFinite) {
            decoded[entry.key.toString()] = v.toDouble();
          }
        }
      }
    } catch (_) {}
    return MacroFertilizer(
      id: map['id'] as String,
      name: map['name'] as String,
      brand: map['brand'] as String? ?? '',
      form: map['form'] as String? ?? 'water_soluble',
      nPercent: (map['n_percent'] as num).toDouble(),
      p2o5Percent: (map['p2o5_percent'] as num).toDouble(),
      k2oPercent: (map['k2o_percent'] as num).toDouble(),
      densityGPerMl: (map['density_g_per_ml'] as num?)?.toDouble() ?? 1.0,
      defaultDilutionRatio: (map['default_dilution_ratio'] as num?)?.toDouble(),
      defaultUnit: map['default_unit'] as String?,
      pricePerKg: (map['price_per_kg'] as num?)?.toDouble(),
      phReference: (map['ph_reference'] as num?)?.toDouble(),
      ecReference: (map['ec_reference'] as num?)?.toDouble(),
      extraMicroPercent: decoded,
      notes: map['notes'] as String? ?? '',
      createdAt: map['created_at'] as int,
      updatedAt: map['updated_at'] as int,
      deletedAt: map['deleted_at'] as int?,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'type_': syncType,
        ...toDbMap(),
      };

  factory MacroFertilizer.fromJson(Map<String, dynamic> json) =>
      MacroFertilizer.fromDbMap(json);
}
