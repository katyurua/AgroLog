import 'sync_entity.dart';

/// 农药 (Pesticide)
class Pesticide implements SyncEntity {
  @override
  final String id;
  final String name;
  final String category; // insecticide | fungicide | acaricide | herbicide | biological
  final String activeIngredient;
  final String targetPests; // 防治对象
  final String resistanceGroup; // 抗性机制编码 (IRAC / FRAC / HRAC)
  final String defaultDosageMode; // 'ratio' (倍率) | 'ppm'
  final double defaultDosageValue;
  final int safetyIntervalDays; // 安全间隔期 PHI (天)
  final int usageIntervalDays; // 施药间隔期 (天)
  final String notes;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const Pesticide({
    required this.id,
    required this.name,
    this.category = 'insecticide',
    this.activeIngredient = '',
    this.targetPests = '',
    this.resistanceGroup = '',
    this.defaultDosageMode = 'ratio',
    required this.defaultDosageValue,
    this.safetyIntervalDays = 7,
    this.usageIntervalDays = 7,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'pesticide';

  String get defaultDosageLabel => defaultDosageMode == 'ppm'
      ? '${defaultDosageValue.toStringAsFixed(1)} ppm'
      : '1:${defaultDosageValue.toStringAsFixed(0)} 倍';

  Pesticide copyWith({
    String? name,
    String? category,
    String? activeIngredient,
    String? targetPests,
    String? resistanceGroup,
    String? defaultDosageMode,
    double? defaultDosageValue,
    int? safetyIntervalDays,
    int? usageIntervalDays,
    String? notes,
    int? updatedAt,
    int? deletedAt,
  }) {
    return Pesticide(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      activeIngredient: activeIngredient ?? this.activeIngredient,
      targetPests: targetPests ?? this.targetPests,
      resistanceGroup: resistanceGroup ?? this.resistanceGroup,
      defaultDosageMode: defaultDosageMode ?? this.defaultDosageMode,
      defaultDosageValue: defaultDosageValue ?? this.defaultDosageValue,
      safetyIntervalDays: safetyIntervalDays ?? this.safetyIntervalDays,
      usageIntervalDays: usageIntervalDays ?? this.usageIntervalDays,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'name': name,
        'category': category,
        'active_ingredient': activeIngredient,
        'target_pests': targetPests,
        'resistance_group': resistanceGroup,
        'default_dosage_mode': defaultDosageMode,
        'default_dosage_value': defaultDosageValue,
        'safety_interval_days': safetyIntervalDays,
        'usage_interval_days': usageIntervalDays,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory Pesticide.fromDbMap(Map<String, dynamic> map) {
    return Pesticide(
      id: map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String? ?? 'insecticide',
      activeIngredient: map['active_ingredient'] as String? ?? '',
      targetPests: map['target_pests'] as String? ?? '',
      resistanceGroup: map['resistance_group'] as String? ?? '',
      defaultDosageMode: map['default_dosage_mode'] as String? ?? 'ratio',
      defaultDosageValue: (map['default_dosage_value'] as num).toDouble(),
      safetyIntervalDays: map['safety_interval_days'] as int? ?? 7,
      usageIntervalDays: map['usage_interval_days'] as int? ?? 7,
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

  factory Pesticide.fromJson(Map<String, dynamic> json) =>
      Pesticide.fromDbMap(json);
}
