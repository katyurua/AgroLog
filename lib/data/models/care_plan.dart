import 'sync_entity.dart';

/// 植物打卡方案 (Care Plan for quick one-tap check-in)
class CarePlan implements SyncEntity {
  @override
  final String id;
  final String plantId;
  final String title;
  final String inputType; // 'macro_fertilizer' | 'micro_fertilizer' | 'growth_regulator' | 'pesticide'
  final String inputId;
  final String inputNameSnapshot; // 冗余名称，便于快速展示
  final double dosageAmount; // 预设用量/倍率/ppm
  final String dosageUnit; // 'g' | 'kg' | 'ml' | 'L' | 'ratio' | 'ppm'
  final double? waterVolumeLiters; // 兑水量 (L)，使用倍率或 ppm 时必填/参考
  final int intervalDays; // 打卡周期 (天)，如每 7 天一次
  final int? lastExecutedAt; // 上次打卡时间 (UTC epoch ms)
  final bool enabled;
  final String notes;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const CarePlan({
    required this.id,
    required this.plantId,
    required this.title,
    required this.inputType,
    required this.inputId,
    this.inputNameSnapshot = '',
    required this.dosageAmount,
    required this.dosageUnit,
    this.waterVolumeLiters,
    this.intervalDays = 7,
    this.lastExecutedAt,
    this.enabled = true,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'care_plan';

  DateTime? get nextDueDate {
    if (!enabled) return null;
    if (lastExecutedAt == null) return DateTime.now();
    return DateTime.fromMillisecondsSinceEpoch(lastExecutedAt!)
        .add(Duration(days: intervalDays));
  }

  bool get isDueNow {
    final due = nextDueDate;
    if (due == null) return false;
    return !due.isAfter(DateTime.now());
  }

  CarePlan copyWith({
    String? plantId,
    String? title,
    String? inputType,
    String? inputId,
    String? inputNameSnapshot,
    double? dosageAmount,
    String? dosageUnit,
    double? waterVolumeLiters,
    int? intervalDays,
    int? lastExecutedAt,
    bool? enabled,
    String? notes,
    int? updatedAt,
    int? deletedAt,
  }) {
    return CarePlan(
      id: id,
      plantId: plantId ?? this.plantId,
      title: title ?? this.title,
      inputType: inputType ?? this.inputType,
      inputId: inputId ?? this.inputId,
      inputNameSnapshot: inputNameSnapshot ?? this.inputNameSnapshot,
      dosageAmount: dosageAmount ?? this.dosageAmount,
      dosageUnit: dosageUnit ?? this.dosageUnit,
      waterVolumeLiters: waterVolumeLiters ?? this.waterVolumeLiters,
      intervalDays: intervalDays ?? this.intervalDays,
      lastExecutedAt: lastExecutedAt ?? this.lastExecutedAt,
      enabled: enabled ?? this.enabled,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'plant_id': plantId,
        'title': title,
        'input_type': inputType,
        'input_id': inputId,
        'input_name_snapshot': inputNameSnapshot,
        'dosage_amount': dosageAmount,
        'dosage_unit': dosageUnit,
        'water_volume_liters': waterVolumeLiters,
        'interval_days': intervalDays,
        'last_executed_at': lastExecutedAt,
        'enabled': enabled ? 1 : 0,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory CarePlan.fromDbMap(Map<String, dynamic> map) {
    return CarePlan(
      id: map['id'] as String,
      plantId: map['plant_id'] as String,
      title: map['title'] as String,
      inputType: map['input_type'] as String,
      inputId: map['input_id'] as String,
      inputNameSnapshot: map['input_name_snapshot'] as String? ?? '',
      dosageAmount: (map['dosage_amount'] as num).toDouble(),
      dosageUnit: map['dosage_unit'] as String,
      waterVolumeLiters: (map['water_volume_liters'] as num?)?.toDouble(),
      intervalDays: map['interval_days'] as int? ?? 7,
      lastExecutedAt: map['last_executed_at'] as int?,
      enabled: (map['enabled'] as int? ?? 1) == 1,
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

  factory CarePlan.fromJson(Map<String, dynamic> json) =>
      CarePlan.fromDbMap(json);
}
