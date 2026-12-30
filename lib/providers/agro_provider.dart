import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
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
import '../services/demo_data_service.dart';
import '../services/image_service.dart';
import '../services/webdav/sync_engine.dart';
import '../services/webdav/webdav_client.dart';
import '../services/webdav/webdav_server.dart';

class AgroProvider extends ChangeNotifier {
  final AgroRepository repo;
  final LocalWebDavServer webDavServer = LocalWebDavServer();

  bool isLoading = true;
  bool isSyncing = false;
  bool hasDemoData = false;
  int pendingImageTasks = 0;
  Timer? _autoSyncTimer;
  Timer? _periodicSyncTimer;
  String syncStatusMessage = '';
  DateTime? lastSyncTime;

  List<MacroFertilizer> macroFertilizers = [];
  List<MicroFertilizer> microFertilizers = [];
  List<GrowthRegulator> growthRegulators = [];
  List<Pesticide> pesticides = [];
  List<Plant> plants = [];
  List<CarePlan> carePlans = [];
  List<ApplicationLog> applicationLogs = [];
  List<PhotoLog> photoLogs = [];
  List<HarvestLog> harvestLogs = [];

  // Analytics state
  String analyticsMode = 'macro'; // 'macro' | 'micro'
  int analyticsPageSize = 25;
  String analyticsTabKey = ''; // '__ledger__' | '' (all) | plantId
  String? selectedAnalyticsPlantId; // null = 全部植物, default = 最近施肥作物
  bool _hasSavedAnalyticsPlant = false;
  late DateTime chartStartDate;
  late DateTime chartEndDate;
  int annualBoardYear = DateTime.now().year;
  NutrientSummary currentNutrientSummary = const NutrientSummary();
  List<MonthlyNutrientPoint> monthlyTrend = [];
  List<AnnualPlantTotal> annualPlantTotals = [];
  List<ApplicationLog> analyticsRawLogs = [];

  // Appearance & Sync settings
  String themeModeSetting = 'system'; // 'system' | 'light' | 'dark' | 'oled'
  String checkInFeedbackMode = 'overlay'; // 'overlay' | 'inline'
  int autoSyncIntervalSeconds = 60; // 0 = off, 15, 30, 60, 300, 900

  // Image settings
  int imageMaxDimension = 1600;
  int imageQuality = 80;

  // WebDAV Client settings
  String webdavUrl = '';
  String webdavUser = '';
  String webdavPass = '';

  // PC WebDAV Server settings
  bool serverEnabled = false;
  int serverPort = 8080;
  String serverUser = '';
  String serverPass = '';
  List<String> localIps = [];

  AgroProvider({AgroRepository? repository})
      : repo = repository ?? AgroRepository() {
    final now = DateTime.now();
    chartStartDate = DateTime(now.year, 1, 1);
    chartEndDate = now;
  }

  bool get isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  void _scheduleAutoSync() {
    if (!webDavServer.isRunning && webdavUrl.isEmpty) return;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(seconds: 2), () {
      if (!isSyncing) {
        syncNow();
      }
    });
  }

  void _onRemoteServerWrite() {
    // Ignore writes caused by PC's own ongoing syncNow()
    if (isSyncing) return;
    AppLogger.instance.info('WebDAVServer', '检测到远端写入变更，准备自动拉取同步...');
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!isSyncing) {
        syncNow();
      }
    });
  }

  void _restartPeriodicSyncTimer() {
    _periodicSyncTimer?.cancel();
    if (autoSyncIntervalSeconds <= 0) return;
    _periodicSyncTimer = Timer.periodic(
      Duration(seconds: autoSyncIntervalSeconds),
      (_) {
        if (!isSyncing && (webdavUrl.isNotEmpty || webDavServer.isRunning)) {
          syncNow();
        }
      },
    );
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    _periodicSyncTimer?.cancel();
    webDavServer.stop();
    super.dispose();
  }

  Future<void> initialize() async {
    isLoading = true;
    notifyListeners();

    await _loadSettings();
    await refreshAll();

    if (_hasSavedAnalyticsPlant) {
      if (selectedAnalyticsPlantId != null &&
          !plants.any((p) => p.id == selectedAnalyticsPlantId)) {
        selectedAnalyticsPlantId = null;
      }
    } else {
      final recentPlantId = await repo.getMostRecentlyFertilizedPlantId();
      if (recentPlantId != null &&
          plants.any((p) => p.id == recentPlantId)) {
        selectedAnalyticsPlantId = recentPlantId;
      } else if (plants.isNotEmpty) {
        selectedAnalyticsPlantId = plants.first.id;
      }
    }
    await refreshAnalytics();

    if (isDesktop) {
      localIps = await LocalWebDavServer.getLocalIpAddresses();
      if (serverEnabled) {
        await startWebDavServer();
      }
    }
    _restartPeriodicSyncTimer();

    isLoading = false;
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    final now = DateTime.now();
    final startStr = await repo.getSetting('chart_start_date');
    final endStr = await repo.getSetting('chart_end_date');
    final startMs = startStr != null ? int.tryParse(startStr) : null;
    final endMs = endStr != null ? int.tryParse(endStr) : null;
    chartStartDate = startMs != null
        ? DateTime.fromMillisecondsSinceEpoch(startMs)
        : DateTime(now.year, 1, 1);
    chartEndDate = endMs != null
        ? DateTime.fromMillisecondsSinceEpoch(endMs)
        : now;

    analyticsMode = await repo.getSetting('analytics_mode') ?? 'macro';
    analyticsPageSize = int.tryParse(await repo.getSetting('analytics_page_size') ?? '') ?? 25;
    analyticsTabKey = await repo.getSetting('analytics_tab_key') ?? '';
    final savedPlant = await repo.getSetting('analytics_plant_id');
    if (savedPlant != null) {
      _hasSavedAnalyticsPlant = true;
      selectedAnalyticsPlantId = savedPlant.isEmpty ? null : savedPlant;
    }

    themeModeSetting = await repo.getSetting('theme_mode') ?? 'system';
    checkInFeedbackMode = await repo.getSetting('check_in_feedback_mode') ?? 'overlay';
    autoSyncIntervalSeconds =
        int.tryParse(await repo.getSetting('auto_sync_interval_sec') ?? '') ??
            60;

    imageMaxDimension =
        int.tryParse(await repo.getSetting('image_max_dim') ?? '') ?? 1600;
    imageQuality =
        int.tryParse(await repo.getSetting('image_quality') ?? '') ?? 80;

    webdavUrl = await repo.getSetting('webdav_url') ?? '';
    webdavUser = await repo.getSetting('webdav_user') ?? '';
    webdavPass = await repo.getSetting('webdav_pass') ?? '';

    serverEnabled = (await repo.getSetting('server_enabled')) == 'true';
    serverPort =
        int.tryParse(await repo.getSetting('server_port') ?? '') ?? 8080;
    serverUser = await repo.getSetting('server_user') ?? '';
    serverPass = await repo.getSetting('server_pass') ?? '';

    final lastSyncStr = await repo.getSetting('last_sync_time');
    if (lastSyncStr != null) {
      final ms = int.tryParse(lastSyncStr);
      if (ms != null) lastSyncTime = DateTime.fromMillisecondsSinceEpoch(ms);
    }
  }

  Future<void> setThemeMode(String mode) async {
    themeModeSetting = mode;
    await repo.setSetting('theme_mode', mode);
    notifyListeners();
  }

  Future<void> setCheckInFeedbackMode(String mode) async {
    checkInFeedbackMode = mode;
    await repo.setSetting('check_in_feedback_mode', mode);
    notifyListeners();
  }

  Future<void> setAutoSyncInterval(int seconds) async {
    autoSyncIntervalSeconds = seconds;
    await repo.setSetting('auto_sync_interval_sec', seconds.toString());
    _restartPeriodicSyncTimer();
    notifyListeners();
  }

  Future<void> refreshAll() async {
    macroFertilizers = await repo.getMacroFertilizers();
    microFertilizers = await repo.getMicroFertilizers();
    growthRegulators = await repo.getGrowthRegulators();
    pesticides = await repo.getPesticides();
    plants = await repo.getPlants();
    carePlans = await repo.getCarePlans();
    applicationLogs = await repo.getApplicationLogs();
    photoLogs = await repo.getPhotoLogs();
    harvestLogs = await repo.getHarvestLogs();
    hasDemoData = await DemoDataService(repo).hasDemoData();
    if (selectedAnalyticsPlantId != null && !plants.any((p) => p.id == selectedAnalyticsPlantId)) {
      selectedAnalyticsPlantId = null;
    }
    notifyListeners();
  }

  // ---------------- Analytics ----------------

  Future<void> setAnalyticsPageSize(int size) async {
    analyticsPageSize = size;
    await repo.setSetting('analytics_page_size', size.toString());
    notifyListeners();
  }

  Future<void> setAnalyticsTabKey(String key) async {
    analyticsTabKey = key;
    await repo.setSetting('analytics_tab_key', key);
    if (key != '__ledger__') {
      final plantId = key.isEmpty ? null : key;
      await setAnalyticsPlant(plantId);
    } else {
      notifyListeners();
    }
  }

  Future<void> setAnalyticsMode(String mode) async {
    analyticsMode = mode;
    await repo.setSetting('analytics_mode', mode);
    notifyListeners();
  }

  Future<void> setAnalyticsPlant(String? plantId) async {
    selectedAnalyticsPlantId = plantId;
    _hasSavedAnalyticsPlant = true;
    await repo.setSetting('analytics_plant_id', plantId ?? '');
    await refreshAnalytics();
  }

  Future<void> setAnnualBoardYear(int year) async {
    annualBoardYear = year;
    annualPlantTotals = await repo.computeAnnualPlantTotals(annualBoardYear);
    notifyListeners();
  }

  Future<void> setAnalyticsDateRange(DateTime start, DateTime end) async {
    chartStartDate = start;
    chartEndDate = end;
    await repo.setSetting(
        'chart_start_date', start.millisecondsSinceEpoch.toString());
    await repo.setSetting(
        'chart_end_date', end.millisecondsSinceEpoch.toString());
    await refreshAnalytics();
  }

  Future<void> resetAnalyticsDateRangeToYtd() async {
    final now = DateTime.now();
    chartStartDate = DateTime(now.year, 1, 1);
    chartEndDate = now;
    await repo.removeSetting('chart_start_date');
    await repo.removeSetting('chart_end_date');
    await refreshAnalytics();
  }

  Future<void> refreshAnalytics() async {
    final bundle = await repo.computeAnalyticsBundle(
      plantId: selectedAnalyticsPlantId,
      startDate: chartStartDate,
      endDate: chartEndDate,
      annualBoardYear: annualBoardYear,
    );
    currentNutrientSummary = bundle.summary;
    monthlyTrend = bundle.monthlyTrend;
    annualPlantTotals = bundle.annualPlantTotals;
    analyticsRawLogs = bundle.rawLogs;
    AppLogger.instance.info(
      'Analytics',
      '刷新统计: plantId=$selectedAnalyticsPlantId, range=${chartStartDate.toIso8601String().substring(0, 10)}~${chartEndDate.toIso8601String().substring(0, 10)}, rawLogs=${analyticsRawLogs.length}, totalLogs=${applicationLogs.length}, macroG=${currentNutrientSummary.macroFertilizerG.toStringAsFixed(2)}, microG=${currentNutrientSummary.microFertilizerG.toStringAsFixed(2)}',
    );
    notifyListeners();
  }

  // ---------------- Inputs CRUD ----------------

  Future<void> saveMacroFertilizer(MacroFertilizer item) async {
    await repo.saveMacroFertilizer(item);
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  Future<void> deleteMacroFertilizer(String id) async {
    await repo.deleteMacroFertilizer(id);
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  Future<void> saveMicroFertilizer(MicroFertilizer item) async {
    await repo.saveMicroFertilizer(item);
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  Future<void> deleteMicroFertilizer(String id) async {
    await repo.deleteMicroFertilizer(id);
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  Future<void> saveGrowthRegulator(GrowthRegulator item) async {
    await repo.saveGrowthRegulator(item);
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> deleteGrowthRegulator(String id) async {
    await repo.deleteGrowthRegulator(id);
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> savePesticide(Pesticide item) async {
    await repo.savePesticide(item);
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> deletePesticide(String id) async {
    await repo.deletePesticide(id);
    await refreshAll();
    _scheduleAutoSync();
  }

  // ---------------- Plants & Care Plans ----------------

  Future<void> savePlant(Plant item) async {
    await repo.savePlant(item);
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> deletePlant(String id) async {
    await repo.deletePlant(id);
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  Future<void> saveCarePlan(CarePlan plan) async {
    await repo.saveCarePlan(plan);
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> reorderCarePlans(List<CarePlan> ordered) async {
    final now = repo.nowMs();
    for (int i = 0; i < ordered.length; i++) {
      final updated = ordered[i].copyWith(sortOrder: i, updatedAt: now);
      await repo.saveCarePlan(updated);
    }
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> deleteCarePlan(String id) async {
    await repo.deleteCarePlan(id);
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> executeCarePlan(CarePlan plan, {DateTime? executedAt}) async {
    final nowDt = executedAt ?? DateTime.now();
    final targetIds = plan.plantIds
        .where((id) => plants.any((p) => p.id == id))
        .toList();
    if (targetIds.isEmpty) {
      AppLogger.instance.warn(
        'CarePlan',
        '打卡方案跳过: planId=${plan.id}, title=${plan.title}, 无有效关联植物',
      );
      return;
    }
    for (final pid in targetIds) {
      await recordApplication(
        plantId: pid,
        carePlanId: plan.id,
        inputType: plan.inputType,
        inputId: plan.inputId,
        amount: plan.dosageAmount,
        unit: plan.dosageUnit,
        waterVolumeLiters: plan.waterVolumeLiters,
        appliedAt: nowDt,
        source: 'check_in',
        notes: '打卡方案: ${plan.title}',
        skipRefresh: true,
        updateSelectedPlant: false,
      );
    }
    final amountDelta = plan.dosageAmount * targetIds.length;
    await repo.saveCarePlan(plan.copyWith(
      completedAmount: plan.completedAmount + amountDelta,
      completedCount: plan.completedCount + 1,
      lastExecutedAt: nowDt.millisecondsSinceEpoch,
      updatedAt: repo.nowMs(),
    ));
    AppLogger.instance.info(
      'CarePlan',
      '打卡完成: planId=${plan.id}, title=${plan.title}, plants=${targetIds.length}, delta=$amountDelta ${plan.dosageUnit}',
    );
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  Future<void> recordApplication({
    required String plantId,
    String? carePlanId,
    required String inputType,
    required String inputId,
    required double amount,
    required String unit,
    double? waterVolumeLiters,
    required DateTime appliedAt,
    String source = 'manual',
    String notes = '',
    bool skipRefresh = false,
    bool updateSelectedPlant = true,
  }) async {
    String nameSnapshot = '';
    double density = 1.0;
    int? phiDays;

    switch (inputType) {
      case 'macro_fertilizer':
        final f = macroFertilizers.where((e) => e.id == inputId).firstOrNull;
        nameSnapshot = f?.name ?? '未知大量元素肥';
        density = f?.densityGPerMl ?? 1.0;
        break;
      case 'micro_fertilizer':
        final f = microFertilizers.where((e) => e.id == inputId).firstOrNull;
        nameSnapshot = f?.name ?? '未知中微量元素肥';
        density = f?.densityGPerMl ?? 1.0;
        break;
      case 'growth_regulator':
        final g = growthRegulators.where((e) => e.id == inputId).firstOrNull;
        nameSnapshot = g?.name ?? '未知生长调节剂';
        phiDays = g?.safetyIntervalDays;
        break;
      case 'pesticide':
        final p = pesticides.where((e) => e.id == inputId).firstOrNull;
        nameSnapshot = p?.name ?? '未知农药';
        phiDays = p?.safetyIntervalDays;
        break;
    }

    final resolvedMassG = NutrientCalculator.resolveMassGrams(
      amount: amount,
      unit: unit,
      densityGPerMl: density,
      waterLiters: waterVolumeLiters,
    );

    final int? safeHarvestMs = (phiDays != null && phiDays > 0)
        ? appliedAt.add(Duration(days: phiDays)).millisecondsSinceEpoch
        : null;

    final now = repo.nowMs();
    final log = ApplicationLog(
      id: repo.newId(),
      plantId: plantId,
      carePlanId: carePlanId,
      inputType: inputType,
      inputId: inputId,
      inputNameSnapshot: nameSnapshot,
      amount: amount,
      unit: unit,
      waterVolumeLiters: waterVolumeLiters,
      resolvedMassGrams: resolvedMassG,
      appliedAt: appliedAt.millisecondsSinceEpoch,
      safeHarvestDate: safeHarvestMs,
      source: source,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );

    await repo.saveApplicationLog(log);
    AppLogger.instance.info(
      'ApplicationLog',
      '保存记录: id=${log.id}, plant=$plantId, type=$inputType, name=$nameSnapshot, amount=$amount $unit, massG=${resolvedMassG.toStringAsFixed(3)}, appliedAt=${appliedAt.toIso8601String()}',
    );
    if (updateSelectedPlant && log.isFertilizer) {
      selectedAnalyticsPlantId = plantId;
    }
    if (!skipRefresh) {
      await refreshAll();
      await refreshAnalytics();
      _scheduleAutoSync();
    }
  }

  Future<void> deleteApplicationLog(String id) async {
    final target = applicationLogs.where((l) => l.id == id).firstOrNull;
    await repo.deleteApplicationLog(id);
    if (target?.carePlanId != null) {
      final plan =
          carePlans.where((c) => c.id == target!.carePlanId).firstOrNull;
      if (plan != null) {
        final rolledAmount =
            (plan.completedAmount - target!.amount).clamp(0.0, double.infinity);
        final rolledCount = plan.completedCount > 0 ? plan.completedCount - 1 : 0;
        await repo.saveCarePlan(plan.copyWith(
          completedAmount: rolledAmount,
          completedCount: rolledCount,
          updatedAt: repo.nowMs(),
        ));
        AppLogger.instance.info(
          'CarePlan',
          '回滚打卡进度: planId=${plan.id}, removedLog=${target.id}, amount=$rolledAmount, count=$rolledCount',
        );
      }
    }
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  // ---------------- Photo Logs (Non-blocking WebP) ----------------

  void addPhotoLogNonBlocking({
    required String sourceImagePath,
    required String caption,
    required DateTime loggedAt,
    required List<String> tags,
    String? plantId,
  }) {
    pendingImageTasks++;
    notifyListeners();

    () async {
      try {
        final processed = await ImageService.processAndSaveWebp(
          sourcePath: sourceImagePath,
          maxDimension: imageMaxDimension,
          quality: imageQuality,
        );
        final now = repo.nowMs();
        final photoLog = PhotoLog(
          id: repo.newId(),
          plantId: plantId,
          loggedAt: loggedAt.millisecondsSinceEpoch,
          caption: caption,
          tags: tags,
          imageFilename: processed.filename,
          imageHash: processed.sha256Hash,
          imageWidth: processed.width,
          imageHeight: processed.height,
          createdAt: now,
          updatedAt: now,
        );
        await repo.savePhotoLog(photoLog);
        await refreshAll();
        _scheduleAutoSync();
      } catch (e, st) {
        AppLogger.instance.error('PhotoLog', '后台处理图像失败', e, st);
      } finally {
        pendingImageTasks = (pendingImageTasks - 1).clamp(0, 999);
        notifyListeners();
      }
    }();
  }

  Future<void> updatePhotoLog(PhotoLog updated) async {
    await repo.savePhotoLog(updated.copyWith(updatedAt: repo.nowMs()));
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> deletePhotoLog(String id) async {
    await repo.deletePhotoLog(id);
    await refreshAll();
    _scheduleAutoSync();
  }

  // ---------------- Harvest Logs ----------------

  Future<void> saveHarvestLog(HarvestLog log) async {
    await repo.saveHarvestLog(log);
    await refreshAll();
    _scheduleAutoSync();
  }

  Future<void> deleteHarvestLog(String id) async {
    await repo.deleteHarvestLog(id);
    await refreshAll();
    _scheduleAutoSync();
  }

  DateTime? activeSafeHarvestDateForPlant(String plantId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    int maxSafe = 0;
    for (final log in applicationLogs) {
      if (log.plantId == plantId &&
          log.safeHarvestDate != null &&
          log.safeHarvestDate! > nowMs &&
          log.safeHarvestDate! > maxSafe) {
        maxSafe = log.safeHarvestDate!;
      }
    }
    return maxSafe > 0 ? DateTime.fromMillisecondsSinceEpoch(maxSafe) : null;
  }


  Future<void> generateDemoData() async {
    await DemoDataService(repo).seedDemoData();
    await refreshAll();
    final recentId = await repo.getMostRecentlyFertilizedPlantId();
    if (recentId != null && plants.any((p) => p.id == recentId)) {
      selectedAnalyticsPlantId = recentId;
    }
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  Future<void> clearDemoData() async {
    await DemoDataService(repo).clearDemoData();
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  // ---------------- Tank Mix (Batch Recording) ----------------

  Future<int> recordTankMix({
    required List<String> plantIds,
    required List<({String inputType, String inputId, double amount, String unit})> items,
    required double waterVolumeLiters,
    required DateTime appliedAt,
    String notes = '',
  }) async {
    if (plantIds.isEmpty || items.isEmpty) return 0;
    final mixNote = notes.isEmpty ? '混配记录 (${items.length} 种投入品)' : '混配记录: $notes';
    int count = 0;
    for (final pid in plantIds) {
      for (final item in items) {
        if (!item.amount.isFinite || item.amount <= 0) continue;
        await recordApplication(
          plantId: pid,
          inputType: item.inputType,
          inputId: item.inputId,
          amount: item.amount,
          unit: item.unit,
          waterVolumeLiters: waterVolumeLiters,
          appliedAt: appliedAt,
          source: 'tank_mix',
          notes: mixNote,
          skipRefresh: true,
          updateSelectedPlant: false,
        );
        count++;
      }
    }
    AppLogger.instance.info(
      'TankMix',
      '批量混配保存完成: plants=${plantIds.length}, items=${items.length}, logs=$count, water=${waterVolumeLiters}L',
    );
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
    return count;
  }

  // ---------------- Backup Import & Recycle Bin ----------------

  Future<({int imported, int skipped})> importBackupJson(String jsonStr) async {
    final result = await repo.importAllFromJson(jsonStr);
    AppLogger.instance.info(
      'Backup',
      '导入 JSON 备份完成: imported=${result.imported}, skipped=${result.skipped}',
    );
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
    return result;
  }

  Future<List<DeletedRecordEntry>> getDeletedRecords() =>
      repo.getDeletedEntities();

  Future<void> restoreDeletedRecord(String table, String id) async {
    await repo.restoreEntity(table, id);
    AppLogger.instance.info('RecycleBin', '恢复已删除记录: table=$table, id=$id');
    await refreshAll();
    await refreshAnalytics();
    _scheduleAutoSync();
  }

  Future<void> purgeDeletedRecord(String table, String id) async {
    await repo.purgeEntity(table, id);
    AppLogger.instance.info('RecycleBin', '永久删除记录: table=$table, id=$id');
    await refreshAll();
    await refreshAnalytics();
  }

  // ---------------- Settings & WebDAV Sync ----------------

  Future<void> saveImageSettings(int maxDim, int quality) async {
    imageMaxDimension = maxDim;
    imageQuality = quality;
    await repo.setSetting('image_max_dim', maxDim.toString());
    await repo.setSetting('image_quality', quality.toString());
    notifyListeners();
  }

  Future<void> saveWebDavClientSettings({
    required String url,
    required String user,
    required String pass,
  }) async {
    webdavUrl = url.trim();
    webdavUser = user.trim();
    webdavPass = pass;
    await repo.setSetting('webdav_url', webdavUrl);
    await repo.setSetting('webdav_user', webdavUser);
    await repo.setSetting('webdav_pass', webdavPass);
    notifyListeners();
  }

  Future<void> configureAndToggleServer({
    required bool enabled,
    required int port,
    required String user,
    required String pass,
  }) async {
    serverEnabled = enabled;
    serverPort = port;
    serverUser = user.trim();
    serverPass = pass;
    await repo.setSetting('server_enabled', enabled.toString());
    await repo.setSetting('server_port', port.toString());
    await repo.setSetting('server_user', serverUser);
    await repo.setSetting('server_pass', serverPass);

    if (enabled) {
      await startWebDavServer();
    } else {
      await webDavServer.stop();
    }
    notifyListeners();
  }

  Future<void> startWebDavServer() async {
    final rootDir = await DatabaseHelper.instance.getDefaultWebDavRootDir();
    await webDavServer.start(
      rootDir: rootDir,
      port: serverPort,
      username: serverUser,
      password: serverPass,
      onDataChanged: _onRemoteServerWrite,
    );
    localIps = await LocalWebDavServer.getLocalIpAddresses();
    if (webdavUrl.isEmpty ||
        webdavUrl.startsWith('http://127.0.0.1:') ||
        webdavUrl.startsWith('http://localhost:')) {
      await saveWebDavClientSettings(
        url: 'http://127.0.0.1:$serverPort/AgroLog',
        user: serverUser,
        pass: serverPass,
      );
    }
    notifyListeners();
    await syncNow();
  }

  Future<SyncResult?> syncNow() async {
    if (webdavUrl.isEmpty) {
      syncStatusMessage = '请先配置 WebDAV 服务器地址';
      notifyListeners();
      return null;
    }
    if (isSyncing) return null;
    isSyncing = true;
    syncStatusMessage = '正在连接 WebDAV...';
    notifyListeners();

    final client = WebDavClient(
      baseUrl: webdavUrl,
      username: webdavUser,
      password: webdavPass,
    );
    try {
      var clientId = await repo.getSetting('webdav_client_id');
      if (clientId == null || clientId.isEmpty) {
        clientId = repo.newId();
        await repo.setSetting('webdav_client_id', clientId);
      }
      final engine = WebDavSyncEngine(
        repo: repo,
        client: client,
        clientId: clientId,
      );
      final result = await engine.synchronize(
        onProgress: (msg) {
          syncStatusMessage = msg;
          notifyListeners();
        },
      );
      lastSyncTime = result.completedAt;
      AppLogger.instance.info(
        'WebDAVSync',
        '同步成功: 上传=${result.uploadedItems}, 下载=${result.downloadedItems}, 图片+${result.uploadedResources}/-${result.downloadedResources}',
      );
      syncStatusMessage =
          '同步完成: 上传 ${result.uploadedItems} 条 / 下载 ${result.downloadedItems} 条, 图片 +${result.uploadedResources}/-${result.downloadedResources}';
      await refreshAll();
      await refreshAnalytics();
      return result;
    } catch (e, st) {
      AppLogger.instance.error('WebDAVSync', '同步失败', e, st);
      syncStatusMessage = '同步失败: $e';
      return null;
    } finally {
      client.close();
      isSyncing = false;
      notifyListeners();
    }
  }
}
