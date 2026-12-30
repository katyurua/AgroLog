import 'dart:convert';
import 'sync_entity.dart';

/// 独立打卡方案 (Independent Care Plan targeting one or multiple plants)
/// Supports 3 modes:
/// - 'interval': recurring every N days
/// - 'target_amount': target total amount + deadline
/// - 'target_count': target total count + deadline
class CarePlan implements SyncEntity {
  @override
  final String id;
  final List<String> plantIds; // 可关联多个植物/作物
  final String title;
  final String inputType; // 'macro_fertilizer' | 'micro_fertilizer' | 'growth_regulator' | 'pesticide'
  final String inputId;
  final String inputNameSnapshot;
  final double dosageAmount;
  final String dosageUnit; // 'g' | 'kg' | 'ml' | 'L' | 'ratio' | 'ppm'
  final double? waterVolumeLiters;
  final String planMode; // 'interval' | 'target_amount' | 'target_count'
  final int intervalDays;
  final double? targetTotalAmount;
  final double completedAmount;
  final int? targetCount;
  final int completedCount;
  final int? deadlineAt; // UTC epoch ms
  final int sortOrder;
  final int? lastExecutedAt; // UTC epoch ms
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
    required this.plantIds,
    required this.title,
    required this.inputType,
    required this.inputId,
    this.inputNameSnapshot = '',
    required this.dosageAmount,
    required this.dosageUnit,
    this.waterVolumeLiters,
    this.planMode = 'interval',
    this.intervalDays = 7,
    this.targetTotalAmount,
    this.completedAmount = 0.0,
    this.targetCount,
    this.completedCount = 0,
    this.deadlineAt,
    this.sortOrder = 0,
    this.lastExecutedAt,
    this.enabled = true,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'care_plan';

  bool targetsPlant(String plantId) => plantIds.contains(plantId);

  bool get isCompleted {
    if (planMode == 'target_amount') {
      return targetTotalAmount != null && completedAmount >= targetTotalAmount!;
    }
    if (planMode == 'target_count') {
      return targetCount != null && completedCount >= targetCount!;
    }
    return false;
  }

  bool get isOverdue {
    if (!enabled || isCompleted || deadlineAt == null) return false;
    if (planMode != 'target_amount' && planMode != 'target_count') return false;
    final now = DateTime.now();
    final todayStart =
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    return deadlineAt! < todayStart;
  }

  DateTime? get nextDueDate {
    if (!enabled || planMode != 'interval') return null;
    if (lastExecutedAt == null) return DateTime.now();
    return DateTime.fromMillisecondsSinceEpoch(lastExecutedAt!)
        .add(Duration(days: intervalDays));
  }

  bool get isDueNow {
    if (!enabled) return false;
    if (planMode == 'target_amount' || planMode == 'target_count') {
      return !isCompleted;
    }
    final due = nextDueDate;
    if (due == null) return false;
    return !due.isAfter(DateTime.now());
  }

  String get progressSummary {
    switch (planMode) {
      case 'target_amount':
        final target = targetTotalAmount?.toStringAsFixed(1) ?? '-';
        return '总量 ${completedAmount.toStringAsFixed(1)}/$target $dosageUnit';
      case 'target_count':
        return '次数 $completedCount/${targetCount ?? '-'} 次';
      default:
        return '每 $intervalDays 天';
    }
  }

  static const Object _unset = Object();

  CarePlan copyWith({
    List<String>? plantIds,
    String? title,
    String? inputType,
    String? inputId,
    String? inputNameSnapshot,
    double? dosageAmount,
    String? dosageUnit,
    Object? waterVolumeLiters = _unset,
    String? planMode,
    int? intervalDays,
    Object? targetTotalAmount = _unset,
    double? completedAmount,
    Object? targetCount = _unset,
    int? completedCount,
    Object? deadlineAt = _unset,
    int? sortOrder,
    Object? lastExecutedAt = _unset,
    bool? enabled,
    String? notes,
    int? updatedAt,
    Object? deletedAt = _unset,
  }) {
    return CarePlan(
      id: id,
      plantIds: plantIds ?? this.plantIds,
      title: title ?? this.title,
      inputType: inputType ?? this.inputType,
      inputId: inputId ?? this.inputId,
      inputNameSnapshot: inputNameSnapshot ?? this.inputNameSnapshot,
      dosageAmount: dosageAmount ?? this.dosageAmount,
      dosageUnit: dosageUnit ?? this.dosageUnit,
      waterVolumeLiters: identical(waterVolumeLiters, _unset)
          ? this.waterVolumeLiters
          : waterVolumeLiters as double?,
      planMode: planMode ?? this.planMode,
      intervalDays: intervalDays ?? this.intervalDays,
      targetTotalAmount: identical(targetTotalAmount, _unset)
          ? this.targetTotalAmount
          : targetTotalAmount as double?,
      completedAmount: completedAmount ?? this.completedAmount,
      targetCount: identical(targetCount, _unset)
          ? this.targetCount
          : targetCount as int?,
      completedCount: completedCount ?? this.completedCount,
      deadlineAt: identical(deadlineAt, _unset)
          ? this.deadlineAt
          : deadlineAt as int?,
      sortOrder: sortOrder ?? this.sortOrder,
      lastExecutedAt: identical(lastExecutedAt, _unset)
          ? this.lastExecutedAt
          : lastExecutedAt as int?,
      enabled: enabled ?? this.enabled,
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
        'plant_id': plantIds.isNotEmpty ? plantIds.first : '',
        'plant_ids_json': jsonEncode(plantIds),
        'title': title,
        'input_type': inputType,
        'input_id': inputId,
        'input_name_snapshot': inputNameSnapshot,
        'dosage_amount': dosageAmount,
        'dosage_unit': dosageUnit,
        'water_volume_liters': waterVolumeLiters,
        'plan_mode': planMode,
        'interval_days': intervalDays,
        'target_total_amount': targetTotalAmount,
        'completed_amount': completedAmount,
        'target_count': targetCount,
        'completed_count': completedCount,
        'deadline_at': deadlineAt,
        'sort_order': sortOrder,
        'last_executed_at': lastExecutedAt,
        'enabled': enabled ? 1 : 0,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory CarePlan.fromDbMap(Map<String, dynamic> map) {
    List<String> parsedIds = [];
    final rawJson = map['plant_ids_json'] as String?;
    if (rawJson != null && rawJson.isNotEmpty) {
      try {
        parsedIds = (jsonDecode(rawJson) as List<dynamic>)
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
      } catch (_) {}
    }
    if (parsedIds.isEmpty) {
      final legacyId = map['plant_id'] as String? ?? '';
      if (legacyId.isNotEmpty) {
        parsedIds = [legacyId];
      }
    }

    return CarePlan(
      id: map['id'] as String,
      plantIds: parsedIds,
      title: map['title'] as String,
      inputType: map['input_type'] as String,
      inputId: map['input_id'] as String,
      inputNameSnapshot: map['input_name_snapshot'] as String? ?? '',
      dosageAmount: (map['dosage_amount'] as num).toDouble(),
      dosageUnit: map['dosage_unit'] as String,
      waterVolumeLiters: (map['water_volume_liters'] as num?)?.toDouble(),
      planMode: map['plan_mode'] as String? ?? 'interval',
      intervalDays: map['interval_days'] as int? ?? 7,
      targetTotalAmount: (map['target_total_amount'] as num?)?.toDouble(),
      completedAmount: (map['completed_amount'] as num?)?.toDouble() ?? 0.0,
      targetCount: map['target_count'] as int?,
      completedCount: map['completed_count'] as int? ?? 0,
      deadlineAt: map['deadline_at'] as int?,
      sortOrder: map['sort_order'] as int? ?? 0,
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
