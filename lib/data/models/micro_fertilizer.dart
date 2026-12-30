import 'dart:convert';
import 'sync_entity.dart';

/// 中微量元素肥料 (Secondary & Micronutrient Fertilizer)
/// Also supports optional N-P2O5-K2O percentages (e.g. Calcium Nitrate with N + Ca).
class MicroFertilizer implements SyncEntity {
  @override
  final String id;
  final String name;
  final String brand;
  final String form; // chelate_edta | chelate_eddha | sulfate | liquid | foliar | granular
  final double nPercent;
  final double p2o5Percent;
  final double k2oPercent;
  final Map<String, double> elementPercents; // e.g. {'Ca': 19.0, 'B': 2.0, 'Fe': 13.0}
  final double densityGPerMl;
  final double? defaultDilutionRatio;
  final String notes;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const MicroFertilizer({
    required this.id,
    required this.name,
    this.brand = '',
    this.form = 'chelate_edta',
    this.nPercent = 0.0,
    this.p2o5Percent = 0.0,
    this.k2oPercent = 0.0,
    required this.elementPercents,
    this.densityGPerMl = 1.0,
    this.defaultDilutionRatio,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'micro_fertilizer';

  bool get hasNpk => nPercent > 0 || p2o5Percent > 0 || k2oPercent > 0;

  String get npkLabel =>
      '${nPercent.toStringAsFixed(1)}-${p2o5Percent.toStringAsFixed(1)}-${k2oPercent.toStringAsFixed(1)}';

  String get elementsSummary {
    final microStr = elementPercents.entries
        .map((e) => '${e.key} ${e.value.toStringAsFixed(2)}%')
        .join(', ');
    if (hasNpk) {
      return 'NPK $npkLabel | $microStr';
    }
    return microStr;
  }

  static const Object _unset = Object();

  MicroFertilizer copyWith({
    String? name,
    String? brand,
    String? form,
    double? nPercent,
    double? p2o5Percent,
    double? k2oPercent,
    Map<String, double>? elementPercents,
    double? densityGPerMl,
    Object? defaultDilutionRatio = _unset,
    String? notes,
    int? updatedAt,
    Object? deletedAt = _unset,
  }) {
    return MicroFertilizer(
      id: id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      form: form ?? this.form,
      nPercent: nPercent ?? this.nPercent,
      p2o5Percent: p2o5Percent ?? this.p2o5Percent,
      k2oPercent: k2oPercent ?? this.k2oPercent,
      elementPercents: elementPercents ?? this.elementPercents,
      densityGPerMl: densityGPerMl ?? this.densityGPerMl,
      defaultDilutionRatio: identical(defaultDilutionRatio, _unset)
          ? this.defaultDilutionRatio
          : defaultDilutionRatio as double?,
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
        'elements_json': jsonEncode(elementPercents),
        'density_g_per_ml': densityGPerMl,
        'default_dilution_ratio': defaultDilutionRatio,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory MicroFertilizer.fromDbMap(Map<String, dynamic> map) {
    final raw = map['elements_json'] as String? ?? '{}';
    final decoded = <String, double>{};
    try {
      final rawObj = jsonDecode(raw);
      if (rawObj is Map) {
        for (final entry in rawObj.entries) {
          final v = entry.value;
          if (v is num && v.isFinite) {
            decoded[entry.key.toString()] = v.toDouble();
          }
        }
      }
    } catch (_) {}
    return MicroFertilizer(
      id: map['id'] as String,
      name: map['name'] as String,
      brand: map['brand'] as String? ?? '',
      form: map['form'] as String? ?? 'chelate_edta',
      nPercent: (map['n_percent'] as num?)?.toDouble() ?? 0.0,
      p2o5Percent: (map['p2o5_percent'] as num?)?.toDouble() ?? 0.0,
      k2oPercent: (map['k2o_percent'] as num?)?.toDouble() ?? 0.0,
      elementPercents: decoded,
      densityGPerMl: (map['density_g_per_ml'] as num?)?.toDouble() ?? 1.0,
      defaultDilutionRatio: (map['default_dilution_ratio'] as num?)?.toDouble(),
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

  factory MicroFertilizer.fromJson(Map<String, dynamic> json) =>
      MicroFertilizer.fromDbMap(json);
}
