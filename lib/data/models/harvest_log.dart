import 'sync_entity.dart';

/// 采收记录 (Harvest Log - bonus feature integrated with PHI safety)
class HarvestLog implements SyncEntity {
  @override
  final String id;
  final String plantId;
  final int harvestedAt;
  final double quantity;
  final String unit; // 'g' | 'kg' | '个' | '穗' | '把'
  final String qualityGrade; // 'A' | 'B' | 'C'
  final String notes;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const HarvestLog({
    required this.id,
    required this.plantId,
    required this.harvestedAt,
    required this.quantity,
    this.unit = 'kg',
    this.qualityGrade = 'A',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'harvest_log';

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'plant_id': plantId,
        'harvested_at': harvestedAt,
        'quantity': quantity,
        'unit': unit,
        'quality_grade': qualityGrade,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory HarvestLog.fromDbMap(Map<String, dynamic> map) {
    return HarvestLog(
      id: map['id'] as String,
      plantId: map['plant_id'] as String,
      harvestedAt: map['harvested_at'] as int,
      quantity: (map['quantity'] as num).toDouble(),
      unit: map['unit'] as String? ?? 'kg',
      qualityGrade: map['quality_grade'] as String? ?? 'A',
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

  factory HarvestLog.fromJson(Map<String, dynamic> json) =>
      HarvestLog.fromDbMap(json);
}
