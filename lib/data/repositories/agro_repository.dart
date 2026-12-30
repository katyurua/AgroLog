import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';
import '../../core/utils/nutrient_calculator.dart';
import '../db/database_helper.dart';
import '../models/application_log.dart';
import '../models/care_plan.dart';
import '../models/growth_regulator.dart';
import '../models/harvest_log.dart';
import '../models/macro_fertilizer.dart';
import '../models/micro_fertilizer.dart';
import '../models/pesticide.dart';
import '../models/photo_log.dart';
import '../models/plant.dart';
import '../models/sync_entity.dart';

class MonthlyNutrientPoint {
  final String monthKey; // e.g. '2026-01'
  final String label; // e.g. '1月'
  final NutrientSummary summary;

  const MonthlyNutrientPoint({
    required this.monthKey,
    required this.label,
    required this.summary,
  });
}

class AnnualPlantTotal {
  final String plantId;
  final String plantName;
  final NutrientSummary summary;

  const AnnualPlantTotal({
    required this.plantId,
    required this.plantName,
    required this.summary,
  });
}

class AgroRepository {
  final DatabaseHelper _dbHelper;
  final Uuid _uuid = const Uuid();

  AgroRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<Database> get _db => _dbHelper.database;

  String newId() => _uuid.v4();
  int nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;

  // ---------------- Settings (Local Only) ----------------

  Future<String?> getSetting(String key) async {
    final db = await _db;
    final rows =
        await db.query('app_settings', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await _db;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeSetting(String key) async {
    final db = await _db;
    await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
  }

  // ---------------- Macro Fertilizers ----------------

  Future<List<MacroFertilizer>> getMacroFertilizers({
    bool includeDeleted = false,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'macro_fertilizers',
      where: includeDeleted ? null : 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(MacroFertilizer.fromDbMap).toList();
  }

  Future<void> saveMacroFertilizer(MacroFertilizer item) async {
    final db = await _db;
    await db.insert('macro_fertilizers', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteMacroFertilizer(String id) async {
    await _softDelete('macro_fertilizers', id);
  }

  // ---------------- Micro Fertilizers ----------------

  Future<List<MicroFertilizer>> getMicroFertilizers({
    bool includeDeleted = false,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'micro_fertilizers',
      where: includeDeleted ? null : 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(MicroFertilizer.fromDbMap).toList();
  }

  Future<void> saveMicroFertilizer(MicroFertilizer item) async {
    final db = await _db;
    await db.insert('micro_fertilizers', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteMicroFertilizer(String id) async {
    await _softDelete('micro_fertilizers', id);
  }

  // ---------------- Growth Regulators ----------------

  Future<List<GrowthRegulator>> getGrowthRegulators() async {
    final db = await _db;
    final rows = await db.query(
      'growth_regulators',
      where: 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(GrowthRegulator.fromDbMap).toList();
  }

  Future<void> saveGrowthRegulator(GrowthRegulator item) async {
    final db = await _db;
    await db.insert('growth_regulators', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteGrowthRegulator(String id) async {
    await _softDelete('growth_regulators', id);
  }

  // ---------------- Pesticides ----------------

  Future<List<Pesticide>> getPesticides() async {
    final db = await _db;
    final rows = await db.query(
      'pesticides',
      where: 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(Pesticide.fromDbMap).toList();
  }

  Future<void> savePesticide(Pesticide item) async {
    final db = await _db;
    await db.insert('pesticides', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deletePesticide(String id) async {
    await _softDelete('pesticides', id);
  }

  // ---------------- Plants ----------------

  Future<List<Plant>> getPlants() async {
    final db = await _db;
    final rows = await db.query(
      'plants',
      where: 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(Plant.fromDbMap).toList();
  }

  Future<void> savePlant(Plant item) async {
    final db = await _db;
    await db.insert('plants', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deletePlant(String id) async {
    await _softDelete('plants', id);
  }

  // ---------------- Care Plans ----------------

  Future<List<CarePlan>> getCarePlans({String? plantId}) async {
    final db = await _db;
    final rows = await db.query(
      'care_plans',
      where: 'deleted_at IS NULL',
      orderBy: 'sort_order ASC, updated_at DESC',
    );
    final list = rows.map(CarePlan.fromDbMap).toList();
    if (plantId != null) {
      return list.where((c) => c.targetsPlant(plantId)).toList();
    }
    return list;
  }

  Future<void> saveCarePlan(CarePlan item) async {
    final db = await _db;
    await db.insert('care_plans', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteCarePlan(String id) async {
    await _softDelete('care_plans', id);
  }

  // ---------------- Application Logs ----------------

  Future<List<ApplicationLog>> getApplicationLogs({
    String? plantId,
    int? startMs,
    int? endMs,
  }) async {
    final db = await _db;
    final whereParts = <String>['deleted_at IS NULL'];
    final args = <Object?>[];
    if (plantId != null) {
      whereParts.add('plant_id = ?');
      args.add(plantId);
    }
    if (startMs != null) {
      whereParts.add('applied_at >= ?');
      args.add(startMs);
    }
    if (endMs != null) {
      whereParts.add('applied_at <= ?');
      args.add(endMs);
    }
    final rows = await db.query(
      'application_logs',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'applied_at DESC',
    );
    return rows.map(ApplicationLog.fromDbMap).toList();
  }

  Future<void> saveApplicationLog(ApplicationLog item) async {
    final db = await _db;
    await db.insert('application_logs', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteApplicationLog(String id) async {
    await _softDelete('application_logs', id);
  }

  Future<String?> getMostRecentlyFertilizedPlantId() async {
    final db = await _db;
    final rows = await db.query(
      'application_logs',
      columns: ['plant_id'],
      where:
          "deleted_at IS NULL AND (input_type = 'macro_fertilizer' OR input_type = 'micro_fertilizer')",
      orderBy: 'applied_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['plant_id'] as String?;
  }

  // ---------------- Photo Logs ----------------

  Future<List<PhotoLog>> getPhotoLogs({
    String? plantId,
    String? tag,
  }) async {
    final db = await _db;
    final whereParts = <String>['deleted_at IS NULL'];
    final args = <Object?>[];
    if (plantId != null) {
      whereParts.add('plant_id = ?');
      args.add(plantId);
    }
    final rows = await db.query(
      'photo_logs',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'logged_at DESC',
    );
    var list = rows.map(PhotoLog.fromDbMap).toList();
    if (tag != null && tag.isNotEmpty) {
      list = list.where((p) => p.tags.contains(tag)).toList();
    }
    return list;
  }

  Future<void> savePhotoLog(PhotoLog item) async {
    final db = await _db;
    await db.insert('photo_logs', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deletePhotoLog(String id) async {
    await _softDelete('photo_logs', id);
  }

  // ---------------- Harvest Logs ----------------

  Future<List<HarvestLog>> getHarvestLogs({String? plantId}) async {
    final db = await _db;
    final rows = await db.query(
      'harvest_logs',
      where: plantId != null
          ? 'deleted_at IS NULL AND plant_id = ?'
          : 'deleted_at IS NULL',
      whereArgs: plantId != null ? [plantId] : null,
      orderBy: 'harvested_at DESC',
    );
    return rows.map(HarvestLog.fromDbMap).toList();
  }

  Future<void> saveHarvestLog(HarvestLog item) async {
    final db = await _db;
    await db.insert('harvest_logs', item.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteHarvestLog(String id) async {
    await _softDelete('harvest_logs', id);
  }

  // ---------------- Nutrient Aggregation ----------------

  NutrientSummary _summarizeLogs(
    List<ApplicationLog> logs,
    Map<String, MacroFertilizer> macros,
    Map<String, MicroFertilizer> micros,
  ) {
    var total = const NutrientSummary();
    for (final log in logs) {
      if (log.inputType == 'macro_fertilizer') {
        final fert = macros[log.inputId];
        if (fert != null) {
          total = total +
              NutrientCalculator.calculateMacro(
                massGrams: log.resolvedMassGrams,
                nPercent: fert.nPercent,
                p2o5Percent: fert.p2o5Percent,
                k2oPercent: fert.k2oPercent,
                extraMicroPercent: fert.extraMicroPercent,
              );
        }
      } else if (log.inputType == 'micro_fertilizer') {
        final fert = micros[log.inputId];
        if (fert != null) {
          total = total +
              NutrientCalculator.calculateMicro(
                massGrams: log.resolvedMassGrams,
                elementPercents: fert.elementPercents,
                nPercent: fert.nPercent,
                p2o5Percent: fert.p2o5Percent,
                k2oPercent: fert.k2oPercent,
              );
        }
      }
    }
    return total;
  }

  Future<NutrientSummary> computeNutrientSummary({
    required String? plantId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final startMs = DateTime(startDate.year, startDate.month, startDate.day)
        .millisecondsSinceEpoch;
    final endMs =
        DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999)
            .millisecondsSinceEpoch;

    final logs = await getApplicationLogs(
      plantId: plantId,
      startMs: startMs,
      endMs: endMs,
    );
    final macros = {
      for (final m in await getMacroFertilizers(includeDeleted: true)) m.id: m
    };
    final micros = {
      for (final m in await getMicroFertilizers(includeDeleted: true)) m.id: m
    };
    return _summarizeLogs(logs, macros, micros);
  }

  Future<List<MonthlyNutrientPoint>> computeMonthlyNutrientTrend({
    required String? plantId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final startMs = DateTime(startDate.year, startDate.month, startDate.day)
        .millisecondsSinceEpoch;
    final endMs =
        DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999)
            .millisecondsSinceEpoch;

    final logs = await getApplicationLogs(
      plantId: plantId,
      startMs: startMs,
      endMs: endMs,
    );
    final macros = {
      for (final m in await getMacroFertilizers(includeDeleted: true)) m.id: m
    };
    final micros = {
      for (final m in await getMicroFertilizers(includeDeleted: true)) m.id: m
    };

    final grouped = <String, List<ApplicationLog>>{};
    var cursor = DateTime(startDate.year, startDate.month, 1);
    final endMonth = DateTime(endDate.year, endDate.month, 1);
    while (!cursor.isAfter(endMonth)) {
      final key =
          '${cursor.year}-${cursor.month.toString().padLeft(2, '0')}';
      grouped[key] = [];
      cursor = DateTime(cursor.year, cursor.month + 1, 1);
    }

    for (final log in logs) {
      final dt = DateTime.fromMillisecondsSinceEpoch(log.appliedAt);
      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      grouped.putIfAbsent(key, () => []).add(log);
    }

    final keys = grouped.keys.toList()..sort();
    return keys.map((key) {
      final monthNum = int.tryParse(key.split('-').last) ?? 1;
      return MonthlyNutrientPoint(
        monthKey: key,
        label: '$monthNum月',
        summary: _summarizeLogs(grouped[key]!, macros, micros),
      );
    }).toList();
  }

  Future<List<AnnualPlantTotal>> computeAnnualPlantTotals(int year) async {
    final startMs = DateTime(year, 1, 1).millisecondsSinceEpoch;
    final endMs =
        DateTime(year, 12, 31, 23, 59, 59, 999).millisecondsSinceEpoch;

    final plants = await getPlants();
    final plantNames = {for (final p in plants) p.id: p.name};
    final logs = await getApplicationLogs(startMs: startMs, endMs: endMs);
    final macros = {
      for (final m in await getMacroFertilizers(includeDeleted: true)) m.id: m
    };
    final micros = {
      for (final m in await getMicroFertilizers(includeDeleted: true)) m.id: m
    };

    final byPlant = <String, List<ApplicationLog>>{};
    for (final log in logs) {
      if (log.isFertilizer) {
        byPlant.putIfAbsent(log.plantId, () => []).add(log);
      }
    }

    final result = byPlant.entries.map((entry) {
      return AnnualPlantTotal(
        plantId: entry.key,
        plantName: plantNames[entry.key] ?? '未知植物',
        summary: _summarizeLogs(entry.value, macros, micros),
      );
    }).toList();

    result.sort((a, b) =>
        b.summary.totalFertilizerG.compareTo(a.summary.totalFertilizerG));
    return result;
  }

  // ---------------- Sync Helpers ----------------

  Future<void> _softDelete(String table, String id) async {
    final db = await _db;
    final now = nowMs();
    await db.update(
      table,
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<SyncEntity>> getAllSyncEntities() async {
    final db = await _db;
    final result = <SyncEntity>[];

    for (final row in await db.query('macro_fertilizers')) {
      result.add(MacroFertilizer.fromDbMap(row));
    }
    for (final row in await db.query('micro_fertilizers')) {
      result.add(MicroFertilizer.fromDbMap(row));
    }
    for (final row in await db.query('growth_regulators')) {
      result.add(GrowthRegulator.fromDbMap(row));
    }
    for (final row in await db.query('pesticides')) {
      result.add(Pesticide.fromDbMap(row));
    }
    for (final row in await db.query('plants')) {
      result.add(Plant.fromDbMap(row));
    }
    for (final row in await db.query('care_plans')) {
      result.add(CarePlan.fromDbMap(row));
    }
    for (final row in await db.query('application_logs')) {
      result.add(ApplicationLog.fromDbMap(row));
    }
    for (final row in await db.query('photo_logs')) {
      result.add(PhotoLog.fromDbMap(row));
    }
    for (final row in await db.query('harvest_logs')) {
      result.add(HarvestLog.fromDbMap(row));
    }
    return result;
  }

  Future<void> upsertFromSyncJson(Map<String, dynamic> json) async {
    final db = await _db;
    final type = json['type_'] as String?;
    switch (type) {
      case 'macro_fertilizer':
        await db.insert('macro_fertilizers', MacroFertilizer.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 'micro_fertilizer':
        await db.insert('micro_fertilizers', MicroFertilizer.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 'growth_regulator':
        await db.insert('growth_regulators', GrowthRegulator.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 'pesticide':
        await db.insert('pesticides', Pesticide.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 'plant':
        await db.insert('plants', Plant.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 'care_plan':
        await db.insert('care_plans', CarePlan.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 'application_log':
        await db.insert('application_logs', ApplicationLog.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 'photo_log':
        await db.insert('photo_logs', PhotoLog.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 'harvest_log':
        await db.insert('harvest_logs', HarvestLog.fromJson(json).toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
    }
  }

  Future<Map<String, Map<String, dynamic>>> getSyncStateMap() async {
    final db = await _db;
    final rows = await db.query('sync_state');
    return {for (final r in rows) r['item_id'] as String: r};
  }

  Future<void> upsertSyncState({
    required String itemId,
    required String itemType,
    required String remoteEtag,
    required int remoteUpdatedAt,
    required int localUpdatedAt,
  }) async {
    final db = await _db;
    await db.insert(
      'sync_state',
      {
        'item_id': itemId,
        'item_type': itemType,
        'remote_etag': remoteEtag,
        'remote_updated_at': remoteUpdatedAt,
        'local_updated_at': localUpdatedAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String> exportAllToJson() async {
    final entities = await getAllSyncEntities();
    return const JsonEncoder.withIndent('  ')
        .convert(entities.map((e) => e.toJson()).toList());
  }
}
