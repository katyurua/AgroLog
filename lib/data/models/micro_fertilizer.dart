import 'dart:convert';
import 'sync_entity.dart';

/// 中微量元素肥料 (Secondary & Micronutrient Fertilizer)
class MicroFertilizer implements SyncEntity {
  @override
  final String id;
  final String name;
  final String brand;
  final String form; // chelate_edta | chelate_eddha | sulfate | liquid | foliar | granular
  final Map<String, double> elementPercents; // e.g. {'Ca': 15.0, 'B': 2.0, 'Fe': 13.0}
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

  String get elementsSummary => elementPercents.entries
      .map((e) => '${e.key} ${e.value.toStringAsFixed(2)}%')
      .join(', ');

  MicroFertilizer copyWith({
    String? name,
    String? brand,
    String? form,
    Map<String, double>? elementPercents,
    double? densityGPerMl,
    double? defaultDilutionRatio,
    String? notes,
    int? updatedAt,
    int? deletedAt,
  }) {
    return MicroFertilizer(
      id: id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      form: form ?? this.form,
      elementPercents: elementPercents ?? this.elementPercents,
      densityGPerMl: densityGPerMl ?? this.densityGPerMl,
      defaultDilutionRatio: defaultDilutionRatio ?? this.defaultDilutionRatio,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'name': name,
        'brand': brand,
        'form': form,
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
    final decoded = (jsonDecode(raw) as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, (v as num).toDouble()),
    );
    return MicroFertilizer(
      id: map['id'] as String,
      name: map['name'] as String,
      brand: map['brand'] as String? ?? '',
      form: map['form'] as String? ?? 'chelate_edta',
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
