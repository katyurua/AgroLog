import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import '../core/utils/app_logger.dart';
import '../core/utils/nutrient_calculator.dart';
import '../data/db/database_helper.dart';
import '../data/models/application_log.dart';
import '../data/models/care_plan.dart';
import '../data/models/growth_regulator.dart';
import '../data/models/harvest_log.dart';
import '../data/models/macro_fertilizer.dart';
import '../data/models/micro_fertilizer.dart';
import '../data/models/pesticide.dart';
import '../data/models/photo_log.dart';
import '../data/models/plant.dart';
import '../data/repositories/agro_repository.dart';

/// Generates and cleans up realistic preset farming & gardening test data.
/// Tracks created entity IDs in `app_settings` (`demo_registry`) so one-click
/// deletion only removes preset data without affecting user-created records.
class DemoDataService {
  static const _registryKey = 'demo_registry';
  final AgroRepository _repo;

  DemoDataService(this._repo);

  Future<bool> hasDemoData() async {
    final raw = await _repo.getSetting(_registryKey);
    if (raw == null || raw.isEmpty) return false;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final ids = map['ids'] as Map<String, dynamic>? ?? {};
    return ids.values.any((list) => (list as List).isNotEmpty);
  }

  Future<void> seedDemoData() async {
    if (await hasDemoData()) {
      await clearDemoData();
    }

    final now = _repo.nowMs();
    final nowDt = DateTime.now();
    final tracked = <String, List<String>>{
      'macro_fertilizer': [],
      'micro_fertilizer': [],
      'growth_regulator': [],
      'pesticide': [],
      'plant': [],
      'care_plan': [],
      'application_log': [],
      'photo_log': [],
      'harvest_log': [],
    };
    final trackedFiles = <String>[];

    // 1. Macro Fertilizers
    final f1 = MacroFertilizer(
      id: _repo.newId(),
      name: '[测试] 花多多1号均衡肥',
      brand: 'Peters',
      form: 'water_soluble',
      nPercent: 20,
      p2o5Percent: 20,
      k2oPercent: 20,
      notes: '生长期通用水溶肥',
      createdAt: now,
      updatedAt: now,
    );
    final f2 = MacroFertilizer(
      id: _repo.newId(),
      name: '[测试] 磷酸二氢钾',
      brand: '通用农资',
      form: 'water_soluble',
      nPercent: 0,
      p2o5Percent: 52,
      k2oPercent: 34,
      notes: '促花保果高磷钾肥',
      createdAt: now,
      updatedAt: now,
    );
    final f3 = MacroFertilizer(
      id: _repo.newId(),
      name: '[测试] 高氮复合肥',
      brand: '示范肥业',
      form: 'granular',
      nPercent: 30,
      p2o5Percent: 10,
      k2oPercent: 10,
      createdAt: now,
      updatedAt: now,
    );
    for (final f in [f1, f2, f3]) {
      await _repo.saveMacroFertilizer(f);
      tracked['macro_fertilizer']!.add(f.id);
    }

    // 2. Micro Fertilizers
    final m1 = MicroFertilizer(
      id: _repo.newId(),
      name: '[测试] 螯合钙镁硼液肥',
      brand: '园艺实验室',
      form: 'liquid',
      densityGPerMl: 1.25,
      elementPercents: const {'Ca': 12.0, 'Mg': 3.0, 'B': 1.5},
      createdAt: now,
      updatedAt: now,
    );
    final m2 = MicroFertilizer(
      id: _repo.newId(),
      name: '[测试] EDTA 铁锰锌微肥',
      brand: '园艺实验室',
      form: 'chelate_edta',
      elementPercents: const {'Fe': 6.0, 'Mn': 2.0, 'Zn': 2.0, 'Cu': 0.5},
      createdAt: now,
      updatedAt: now,
    );
    for (final m in [m1, m2]) {
      await _repo.saveMicroFertilizer(m);
      tracked['micro_fertilizer']!.add(m.id);
    }

    // 3. Growth Regulator
    final g1 = GrowthRegulator(
      id: _repo.newId(),
      name: '[测试] 芸苔素内酯',
      activeIngredient: '0.01% 24-表芸苔素内酯',
      defaultDosageMode: 'ppm',
      defaultDosageValue: 0.1,
      safetyIntervalDays: 3,
      usageIntervalDays: 14,
      createdAt: now,
      updatedAt: now,
    );
    await _repo.saveGrowthRegulator(g1);
    tracked['growth_regulator']!.add(g1.id);

    // 4. Pesticides
    final p1 = Pesticide(
      id: _repo.newId(),
      name: '[测试] 吡虫啉可湿性粉剂',
      category: 'insecticide',
      activeIngredient: '10% 吡虫啉',
      targetPests: '蚜虫、粉虱',
      resistanceGroup: 'IRAC 4A',
      defaultDosageMode: 'ratio',
      defaultDosageValue: 1500,
      safetyIntervalDays: 7,
      usageIntervalDays: 10,
      createdAt: now,
      updatedAt: now,
    );
    await _repo.savePesticide(p1);
    tracked['pesticide']!.add(p1.id);

    // 5. Plants
    final plant1 = Plant(
      id: _repo.newId(),
      name: '[测试] 阳台蓝莓 (绿宝石)',
      variety: 'Emerald',
      environment: 'pot',
      location: '南阳台 A1 盆',
      plantedDate: DateTime(nowDt.year, 1, 15).millisecondsSinceEpoch,
      growthStage: 'fruiting',
      quantity: 3,
      createdAt: now,
      updatedAt: now,
    );
    final plant2 = Plant(
      id: _repo.newId(),
      name: '[测试] 菜畦樱桃番茄',
      variety: '千禧',
      environment: 'garden_bed',
      location: '东区 2 号畦',
      plantedDate: DateTime(nowDt.year, 2, 10).millisecondsSinceEpoch,
      growthStage: 'flowering',
      quantity: 12,
      areaSqm: 6.0,
      createdAt: now,
      updatedAt: now,
    );
    final plant3 = Plant(
      id: _repo.newId(),
      name: '[测试] 大田富士苹果',
      variety: '红富士',
      environment: 'orchard',
      location: '北坡 3 排',
      plantedDate: DateTime(nowDt.year - 2, 3, 20).millisecondsSinceEpoch,
      growthStage: 'vegetative',
      quantity: 20,
      areaSqm: 120.0,
      createdAt: now,
      updatedAt: now,
    );
    for (final pl in [plant1, plant2, plant3]) {
      await _repo.savePlant(pl);
      tracked['plant']!.add(pl.id);
    }

    // 6. Care Plans
    final cp1 = CarePlan(
      id: _repo.newId(),
      plantIds: [plant1.id, plant2.id],
      title: '蓝莓生长期均衡追肥',
      inputType: 'macro_fertilizer',
      inputId: f1.id,
      inputNameSnapshot: f1.name,
      dosageAmount: 15,
      dosageUnit: 'g',
      intervalDays: 7,
      lastExecutedAt:
          nowDt.subtract(const Duration(days: 8)).millisecondsSinceEpoch,
      createdAt: now,
      updatedAt: now,
    );
    final cp2 = CarePlan(
      id: _repo.newId(),
      plantIds: [plant2.id],
      title: '番茄花果期补钙镁硼',
      inputType: 'micro_fertilizer',
      inputId: m1.id,
      inputNameSnapshot: m1.name,
      dosageAmount: 10,
      dosageUnit: 'ml',
      intervalDays: 10,
      lastExecutedAt:
          nowDt.subtract(const Duration(days: 4)).millisecondsSinceEpoch,
      createdAt: now,
      updatedAt: now,
    );
    for (final cp in [cp1, cp2]) {
      await _repo.saveCarePlan(cp);
      tracked['care_plan']!.add(cp.id);
    }

    // 7. Application Logs across multiple months of current year
    final logSpecs = <({
      String plantId,
      String type,
      String inputId,
      String name,
      double amount,
      String unit,
      double density,
      int monthOffset,
      int? phiDays,
    })>[
      (
        plantId: plant1.id,
        type: 'macro_fertilizer',
        inputId: f3.id,
        name: f3.name,
        amount: 20,
        unit: 'g',
        density: 1.0,
        monthOffset: 3,
        phiDays: null,
      ),
      (
        plantId: plant1.id,
        type: 'macro_fertilizer',
        inputId: f1.id,
        name: f1.name,
        amount: 25,
        unit: 'g',
        density: 1.0,
        monthOffset: 2,
        phiDays: null,
      ),
      (
        plantId: plant1.id,
        type: 'macro_fertilizer',
        inputId: f2.id,
        name: f2.name,
        amount: 15,
        unit: 'g',
        density: 1.0,
        monthOffset: 1,
        phiDays: null,
      ),
      (
        plantId: plant1.id,
        type: 'micro_fertilizer',
        inputId: m1.id,
        name: m1.name,
        amount: 12,
        unit: 'ml',
        density: m1.densityGPerMl,
        monthOffset: 1,
        phiDays: null,
      ),
      (
        plantId: plant1.id,
        type: 'micro_fertilizer',
        inputId: m2.id,
        name: m2.name,
        amount: 8,
        unit: 'g',
        density: 1.0,
        monthOffset: 0,
        phiDays: null,
      ),
      (
        plantId: plant2.id,
        type: 'macro_fertilizer',
        inputId: f1.id,
        name: f1.name,
        amount: 40,
        unit: 'g',
        density: 1.0,
        monthOffset: 2,
        phiDays: null,
      ),
      (
        plantId: plant2.id,
        type: 'macro_fertilizer',
        inputId: f2.id,
        name: f2.name,
        amount: 30,
        unit: 'g',
        density: 1.0,
        monthOffset: 0,
        phiDays: null,
      ),
      (
        plantId: plant2.id,
        type: 'pesticide',
        inputId: p1.id,
        name: p1.name,
        amount: 1500,
        unit: 'ratio',
        density: 1.0,
        monthOffset: 0,
        phiDays: p1.safetyIntervalDays,
      ),
      (
        plantId: plant3.id,
        type: 'macro_fertilizer',
        inputId: f3.id,
        name: f3.name,
        amount: 180,
        unit: 'g',
        density: 1.0,
        monthOffset: 1,
        phiDays: null,
      ),
    ];

    for (final spec in logSpecs) {
      final appliedDt = DateTime(
        nowDt.year,
        (nowDt.month - spec.monthOffset).clamp(1, 12),
        12,
      );
      final massG = NutrientCalculator.resolveMassGrams(
        amount: spec.amount,
        unit: spec.unit,
        densityGPerMl: spec.density,
        waterLiters: spec.unit == 'ratio' ? 10.0 : null,
      );
      final log = ApplicationLog(
        id: _repo.newId(),
        plantId: spec.plantId,
        inputType: spec.type,
        inputId: spec.inputId,
        inputNameSnapshot: spec.name,
        amount: spec.amount,
        unit: spec.unit,
        waterVolumeLiters: spec.unit == 'ratio' ? 10.0 : null,
        resolvedMassGrams: massG,
        appliedAt: appliedDt.millisecondsSinceEpoch,
        safeHarvestDate: spec.phiDays != null
            ? nowDt
                .add(Duration(days: spec.phiDays!))
                .millisecondsSinceEpoch
            : null,
        source: 'manual',
        notes: '预制测试数据',
        createdAt: now,
        updatedAt: now,
      );
      await _repo.saveApplicationLog(log);
      tracked['application_log']!.add(log.id);
    }

    // 8. Harvest Log
    final harvest = HarvestLog(
      id: _repo.newId(),
      plantId: plant1.id,
      harvestedAt: nowDt.subtract(const Duration(days: 3)).millisecondsSinceEpoch,
      quantity: 1.25,
      unit: 'kg',
      qualityGrade: 'A',
      notes: '预制采收测试',
      createdAt: now,
      updatedAt: now,
    );
    await _repo.saveHarvestLog(harvest);
    tracked['harvest_log']!.add(harvest.id);

    // 9. Sample WebP Photo Logs
    final imagesDir = await DatabaseHelper.instance.getImagesDir();
    final photoSpecs = [
      (
        plantId: plant1.id,
        caption: '[测试] 蓝莓春季开花坐果观察',
        tags: ['开花', '坐果'],
        r: 46,
        g: 125,
        b: 50,
        daysAgo: 15,
      ),
      (
        plantId: plant3.id,
        caption: '[测试] 苹果秋末落叶记录',
        tags: ['落叶'],
        r: 230,
        g: 110,
        b: 30,
        daysAgo: 5,
      ),
    ];

    for (final ps in photoSpecs) {
      final fname = '${_repo.newId()}.webp';
      final fpath = p.join(imagesDir, fname);
      final bytes = await Isolate.run(() {
        final canvas = img.Image(width: 320, height: 240, numChannels: 4);
        for (int y = 0; y < 240; y++) {
          for (int x = 0; x < 320; x++) {
            canvas.setPixelRgba(
              x,
              y,
              (ps.r + (x ~/ 8)) & 0xff,
              (ps.g + (y ~/ 8)) & 0xff,
              ps.b,
              255,
            );
          }
        }
        return img.encodeWebP(canvas, lossless: false, quality: 80);
      });
      await File(fpath).writeAsBytes(bytes, flush: true);
      trackedFiles.add(fname);
      final photo = PhotoLog(
        id: _repo.newId(),
        plantId: ps.plantId,
        loggedAt:
            nowDt.subtract(Duration(days: ps.daysAgo)).millisecondsSinceEpoch,
        caption: ps.caption,
        tags: ps.tags,
        imageFilename: fname,
        imageHash: sha256.convert(bytes).toString(),
        imageWidth: 320,
        imageHeight: 240,
        createdAt: now,
        updatedAt: now,
      );
      await _repo.savePhotoLog(photo);
      tracked['photo_log']!.add(photo.id);
    }

    await _repo.setSetting(
      _registryKey,
      jsonEncode({'ids': tracked, 'files': trackedFiles}),
    );
    AppLogger.instance.info('DemoData', '已生成全套预制测试数据');
  }

  Future<void> clearDemoData() async {
    final raw = await _repo.getSetting(_registryKey);
    if (raw == null || raw.isEmpty) return;

    final map = jsonDecode(raw) as Map<String, dynamic>;
    final ids = map['ids'] as Map<String, dynamic>? ?? {};
    final files = (map['files'] as List<dynamic>? ?? []).cast<String>();

    for (final id in (ids['harvest_log'] as List? ?? [])) {
      await _repo.deleteHarvestLog(id as String);
    }
    for (final id in (ids['photo_log'] as List? ?? [])) {
      await _repo.deletePhotoLog(id as String);
    }
    for (final id in (ids['application_log'] as List? ?? [])) {
      await _repo.deleteApplicationLog(id as String);
    }
    for (final id in (ids['care_plan'] as List? ?? [])) {
      await _repo.deleteCarePlan(id as String);
    }
    for (final id in (ids['plant'] as List? ?? [])) {
      await _repo.deletePlant(id as String);
    }
    for (final id in (ids['pesticide'] as List? ?? [])) {
      await _repo.deletePesticide(id as String);
    }
    for (final id in (ids['growth_regulator'] as List? ?? [])) {
      await _repo.deleteGrowthRegulator(id as String);
    }
    for (final id in (ids['micro_fertilizer'] as List? ?? [])) {
      await _repo.deleteMicroFertilizer(id as String);
    }
    for (final id in (ids['macro_fertilizer'] as List? ?? [])) {
      await _repo.deleteMacroFertilizer(id as String);
    }

    final imagesDir = await DatabaseHelper.instance.getImagesDir();
    for (final fname in files) {
      final f = File(p.join(imagesDir, fname));
      if (await f.exists()) {
        await f.delete().catchError((_) => f);
      }
    }

    await _repo.removeSetting(_registryKey);
    AppLogger.instance.info('DemoData', '已一键清除所有预制测试数据');
  }
}
