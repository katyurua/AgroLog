import 'sync_entity.dart';

/// 生长调节剂 (Plant Growth Regulator)
class GrowthRegulator implements SyncEntity {
  @override
  final String id;
  final String name;
  final String activeIngredient;
  final String defaultDosageMode; // 'ratio' (倍率) | 'ppm'
  final double defaultDosageValue; // 例如 1000 (1:1000倍) 或 50 (50 ppm)
  final int safetyIntervalDays; // 安全间隔期 PHI (天)
  final int usageIntervalDays; // 建议使用间隔 (天)
  final int? maxApplicationsPerSeason; // 单季最大使用次数
  final String notes;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const GrowthRegulator({
    required this.id,
    required this.name,
    this.activeIngredient = '',
    this.defaultDosageMode = 'ppm',
    required this.defaultDosageValue,
    this.safetyIntervalDays = 7,
    this.usageIntervalDays = 14,
    this.maxApplicationsPerSeason,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'growth_regulator';

  String get defaultDosageLabel => defaultDosageMode == 'ppm'
      ? '${defaultDosageValue.toStringAsFixed(1)} ppm'
      : '1:${defaultDosageValue.toStringAsFixed(0)} 倍';

  GrowthRegulator copyWith({
    String? name,
    String? activeIngredient,
    String? defaultDosageMode,
    double? defaultDosageValue,
    int? safetyIntervalDays,
    int? usageIntervalDays,
    int? maxApplicationsPerSeason,
    String? notes,
    int? updatedAt,
    int? deletedAt,
  }) {
    return GrowthRegulator(
      id: id,
      name: name ?? this.name,
      activeIngredient: activeIngredient ?? this.activeIngredient,
      defaultDosageMode: defaultDosageMode ?? this.defaultDosageMode,
      defaultDosageValue: defaultDosageValue ?? this.defaultDosageValue,
      safetyIntervalDays: safetyIntervalDays ?? this.safetyIntervalDays,
      usageIntervalDays: usageIntervalDays ?? this.usageIntervalDays,
      maxApplicationsPerSeason:
          maxApplicationsPerSeason ?? this.maxApplicationsPerSeason,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'name': name,
        'active_ingredient': activeIngredient,
        'default_dosage_mode': defaultDosageMode,
        'default_dosage_value': defaultDosageValue,
        'safety_interval_days': safetyIntervalDays,
        'usage_interval_days': usageIntervalDays,
        'max_applications_per_season': maxApplicationsPerSeason,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory GrowthRegulator.fromDbMap(Map<String, dynamic> map) {
    return GrowthRegulator(
      id: map['id'] as String,
      name: map['name'] as String,
      activeIngredient: map['active_ingredient'] as String? ?? '',
      defaultDosageMode: map['default_dosage_mode'] as String? ?? 'ppm',
      defaultDosageValue: (map['default_dosage_value'] as num).toDouble(),
      safetyIntervalDays: map['safety_interval_days'] as int? ?? 7,
      usageIntervalDays: map['usage_interval_days'] as int? ?? 14,
      maxApplicationsPerSeason: map['max_applications_per_season'] as int?,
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

  factory GrowthRegulator.fromJson(Map<String, dynamic> json) =>
      GrowthRegulator.fromDbMap(json);
}
