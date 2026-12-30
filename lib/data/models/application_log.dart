import 'sync_entity.dart';

/// 施肥与用药记录 (Application Log - supports both one-tap check-in & manual entry)
class ApplicationLog implements SyncEntity {
  @override
  final String id;
  final String plantId;
  final String? carePlanId; // 若通过打卡方案生成则关联，否则为 null (手动记录/补录)
  final String inputType; // 'macro_fertilizer' | 'micro_fertilizer' | 'growth_regulator' | 'pesticide'
  final String inputId;
  final String inputNameSnapshot;
  final double amount;
  final String unit; // 'g' | 'kg' | 'ml' | 'L' | 'ratio' | 'ppm'
  final double? waterVolumeLiters;
  final double resolvedMassGrams; // 折算后的投入品净质量 (g)
  final int appliedAt; // 实际施用日期时间 (UTC epoch ms)
  final int? safeHarvestDate; // 自动计算的安全采收日期 (UTC epoch ms，农药/调节剂)
  final String source; // 'check_in' | 'manual'
  final String notes;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const ApplicationLog({
    required this.id,
    required this.plantId,
    this.carePlanId,
    required this.inputType,
    required this.inputId,
    this.inputNameSnapshot = '',
    required this.amount,
    required this.unit,
    this.waterVolumeLiters,
    required this.resolvedMassGrams,
    required this.appliedAt,
    this.safeHarvestDate,
    this.source = 'manual',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'application_log';

  bool get isFertilizer =>
      inputType == 'macro_fertilizer' || inputType == 'micro_fertilizer';

  bool get isInPhiPeriod {
    if (safeHarvestDate == null) return false;
    return DateTime.now().millisecondsSinceEpoch < safeHarvestDate!;
  }

  static const Object _unset = Object();

  ApplicationLog copyWith({
    String? plantId,
    Object? carePlanId = _unset,
    String? inputType,
    String? inputId,
    String? inputNameSnapshot,
    double? amount,
    String? unit,
    Object? waterVolumeLiters = _unset,
    double? resolvedMassGrams,
    int? appliedAt,
    Object? safeHarvestDate = _unset,
    String? source,
    String? notes,
    int? updatedAt,
    Object? deletedAt = _unset,
  }) {
    return ApplicationLog(
      id: id,
      plantId: plantId ?? this.plantId,
      carePlanId: identical(carePlanId, _unset)
          ? this.carePlanId
          : carePlanId as String?,
      inputType: inputType ?? this.inputType,
      inputId: inputId ?? this.inputId,
      inputNameSnapshot: inputNameSnapshot ?? this.inputNameSnapshot,
      amount: amount ?? this.amount,
      unit: unit ?? this.unit,
      waterVolumeLiters: identical(waterVolumeLiters, _unset)
          ? this.waterVolumeLiters
          : waterVolumeLiters as double?,
      resolvedMassGrams: resolvedMassGrams ?? this.resolvedMassGrams,
      appliedAt: appliedAt ?? this.appliedAt,
      safeHarvestDate: identical(safeHarvestDate, _unset)
          ? this.safeHarvestDate
          : safeHarvestDate as int?,
      source: source ?? this.source,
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
        'plant_id': plantId,
        'care_plan_id': carePlanId,
        'input_type': inputType,
        'input_id': inputId,
        'input_name_snapshot': inputNameSnapshot,
        'amount': amount,
        'unit': unit,
        'water_volume_liters': waterVolumeLiters,
        'resolved_mass_grams': resolvedMassGrams,
        'applied_at': appliedAt,
        'safe_harvest_date': safeHarvestDate,
        'source': source,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory ApplicationLog.fromDbMap(Map<String, dynamic> map) {
    return ApplicationLog(
      id: map['id'] as String,
      plantId: map['plant_id'] as String,
      carePlanId: map['care_plan_id'] as String?,
      inputType: map['input_type'] as String,
      inputId: map['input_id'] as String,
      inputNameSnapshot: map['input_name_snapshot'] as String? ?? '',
      amount: (map['amount'] as num).toDouble(),
      unit: map['unit'] as String,
      waterVolumeLiters: (map['water_volume_liters'] as num?)?.toDouble(),
      resolvedMassGrams: (map['resolved_mass_grams'] as num).toDouble(),
      appliedAt: map['applied_at'] as int,
      safeHarvestDate: map['safe_harvest_date'] as int?,
      source: map['source'] as String? ?? 'manual',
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

  factory ApplicationLog.fromJson(Map<String, dynamic> json) =>
      ApplicationLog.fromDbMap(json);
}
