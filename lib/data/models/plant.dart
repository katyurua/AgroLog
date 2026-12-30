import 'sync_entity.dart';

/// 植物/作物 (Plant / Crop)
class Plant implements SyncEntity {
  @override
  final String id;
  final String name;
  final String variety; // 品种/学名
  final String environment; // pot (盆栽) | garden_bed (花坛/菜畦) | greenhouse (温室) | orchard (果园) | field (大田)
  final String location; // 具体位置/地块编号
  final int plantedDate; // 定植/播种日期 (UTC epoch ms)
  final String growthStage; // seedling | vegetative | flowering | fruiting | dormant | harvested
  final int quantity; // 株数
  final double? areaSqm; // 面积 (平方米)
  final int? expectedHarvestDays; // 预计生长期 (天)
  final String status; // active | dormant | harvested | archived
  final String notes;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const Plant({
    required this.id,
    required this.name,
    this.variety = '',
    this.environment = 'garden_bed',
    this.location = '',
    required this.plantedDate,
    this.growthStage = 'vegetative',
    this.quantity = 1,
    this.areaSqm,
    this.expectedHarvestDays,
    this.status = 'active',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'plant';

  int get daysSincePlanted {
    final diff = DateTime.now().millisecondsSinceEpoch - plantedDate;
    return diff > 0 ? (diff ~/ Duration.millisecondsPerDay) : 0;
  }

  static const Object _unset = Object();

  Plant copyWith({
    String? name,
    String? variety,
    String? environment,
    String? location,
    int? plantedDate,
    String? growthStage,
    int? quantity,
    Object? areaSqm = _unset,
    Object? expectedHarvestDays = _unset,
    String? status,
    String? notes,
    int? updatedAt,
    Object? deletedAt = _unset,
  }) {
    return Plant(
      id: id,
      name: name ?? this.name,
      variety: variety ?? this.variety,
      environment: environment ?? this.environment,
      location: location ?? this.location,
      plantedDate: plantedDate ?? this.plantedDate,
      growthStage: growthStage ?? this.growthStage,
      quantity: quantity ?? this.quantity,
      areaSqm: identical(areaSqm, _unset) ? this.areaSqm : areaSqm as double?,
      expectedHarvestDays: identical(expectedHarvestDays, _unset)
          ? this.expectedHarvestDays
          : expectedHarvestDays as int?,
      status: status ?? this.status,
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
        'variety': variety,
        'environment': environment,
        'location': location,
        'planted_date': plantedDate,
        'growth_stage': growthStage,
        'quantity': quantity,
        'area_sqm': areaSqm,
        'expected_harvest_days': expectedHarvestDays,
        'status': status,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory Plant.fromDbMap(Map<String, dynamic> map) {
    return Plant(
      id: map['id'] as String,
      name: map['name'] as String,
      variety: map['variety'] as String? ?? '',
      environment: map['environment'] as String? ?? 'garden_bed',
      location: map['location'] as String? ?? '',
      plantedDate: map['planted_date'] as int,
      growthStage: map['growth_stage'] as String? ?? 'vegetative',
      quantity: map['quantity'] as int? ?? 1,
      areaSqm: (map['area_sqm'] as num?)?.toDouble(),
      expectedHarvestDays: map['expected_harvest_days'] as int?,
      status: map['status'] as String? ?? 'active',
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

  factory Plant.fromJson(Map<String, dynamic> json) => Plant.fromDbMap(json);
}
