import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../../core/utils/app_logger.dart';

/// Cross-platform SQLite database helper for Android, Windows, Linux, and macOS.
/// On PC (Windows/Linux/macOS), defaults to Portable Mode storing data next to the executable.
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._();
  DatabaseHelper._();

  Database? _db;
  Future<Database>? _initFuture;
  String? _appDataDir;

  Future<String> getAppDataDir() async {
    if (_appDataDir != null) return _appDataDir!;

    Directory? targetDir;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final exeDir = p.dirname(Platform.resolvedExecutable);
      // On macOS, if running inside Foo.app/Contents/MacOS, place data beside Foo.app
      final baseDir = (Platform.isMacOS &&
              exeDir.endsWith(p.join('Contents', 'MacOS')))
          ? p.normalize(p.join(exeDir, '..', '..', '..'))
          : exeDir;
      final portableDir = Directory(p.join(baseDir, 'agro_log_data'));
      try {
        if (!await portableDir.exists()) {
          await portableDir.create(recursive: true);
        }
        // Verify write access for portable mode
        final probe = File(p.join(portableDir.path, '.write_test'));
        await probe.writeAsString('ok', flush: true);
        await probe.delete();
        targetDir = portableDir;
      } catch (_) {
        targetDir = null;
      }
    }

    if (targetDir == null) {
      final supportDir = await getApplicationSupportDirectory();
      targetDir = Directory(p.join(supportDir.path, 'agro_log_data'));
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
    }

    _appDataDir = targetDir.path;
    await AppLogger.instance.init(_appDataDir!);
    AppLogger.instance.info(
      'Storage',
      '数据目录: $_appDataDir (Portable=${Platform.isWindows || Platform.isLinux || Platform.isMacOS})',
    );
    return _appDataDir!;
  }

  Future<String> getImagesDir() async {
    final base = await getAppDataDir();
    final imgDir = Directory(p.join(base, 'images'));
    if (!await imgDir.exists()) {
      await imgDir.create(recursive: true);
    }
    return imgDir.path;
  }

  Future<String> getDefaultWebDavRootDir() async {
    final base = await getAppDataDir();
    final davDir = Directory(p.join(base, 'webdav_root'));
    if (!await davDir.exists()) {
      await davDir.create(recursive: true);
    }
    return davDir.path;
  }

  Future<Database> get database async {
    if (_db != null) return _db!;
    _initFuture ??= _initDatabase().then((db) {
      _db = db;
      return db;
    }).catchError((Object e) {
      _initFuture = null;
      throw e;
    });
    return _initFuture!;
  }

  Future<Database> _initDatabase() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dataDir = await getAppDataDir();
    final dbPath = p.join(dataDir, 'agro_log.db');
    AppLogger.instance.info('Database', '打开 SQLite: $dbPath');
    return openDatabase(
      dbPath,
      version: 4,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = OFF');
        try {
          await db.execute('PRAGMA journal_mode = WAL');
        } catch (e) {
          AppLogger.instance.warn('Database', '启用 WAL 模式失败: $e');
        }
      },
    );
  }


  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute("ALTER TABLE care_plans ADD COLUMN plan_mode TEXT NOT NULL DEFAULT 'interval'");
      await db.execute("ALTER TABLE care_plans ADD COLUMN target_total_amount REAL");
      await db.execute("ALTER TABLE care_plans ADD COLUMN completed_amount REAL NOT NULL DEFAULT 0");
      await db.execute("ALTER TABLE care_plans ADD COLUMN target_count INTEGER");
      await db.execute("ALTER TABLE care_plans ADD COLUMN completed_count INTEGER NOT NULL DEFAULT 0");
      await db.execute("ALTER TABLE care_plans ADD COLUMN deadline_at INTEGER");
      await db.execute("ALTER TABLE care_plans ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0");
    }
    if (oldVersion < 3) {
      await db.execute("ALTER TABLE care_plans ADD COLUMN plant_ids_json TEXT NOT NULL DEFAULT '[]'");
      await db.execute("UPDATE care_plans SET plant_ids_json = '[\"' || replace(replace(plant_id, '\\', '\\\\'), '\"', '\\\"') || '\"]' WHERE plant_id != '' AND plant_ids_json = '[]'");
    }
    if (oldVersion < 4) {
      await db.execute("ALTER TABLE micro_fertilizers ADD COLUMN n_percent REAL NOT NULL DEFAULT 0.0");
      await db.execute("ALTER TABLE micro_fertilizers ADD COLUMN p2o5_percent REAL NOT NULL DEFAULT 0.0");
      await db.execute("ALTER TABLE micro_fertilizers ADD COLUMN k2o_percent REAL NOT NULL DEFAULT 0.0");
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE macro_fertilizers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        brand TEXT NOT NULL DEFAULT '',
        form TEXT NOT NULL DEFAULT 'water_soluble',
        n_percent REAL NOT NULL,
        p2o5_percent REAL NOT NULL,
        k2o_percent REAL NOT NULL,
        density_g_per_ml REAL NOT NULL DEFAULT 1.0,
        default_dilution_ratio REAL,
        default_unit TEXT,
        price_per_kg REAL,
        ph_reference REAL,
        ec_reference REAL,
        extra_micro_json TEXT NOT NULL DEFAULT '{}',
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE micro_fertilizers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        brand TEXT NOT NULL DEFAULT '',
        form TEXT NOT NULL DEFAULT 'chelate_edta',
        n_percent REAL NOT NULL DEFAULT 0.0,
        p2o5_percent REAL NOT NULL DEFAULT 0.0,
        k2o_percent REAL NOT NULL DEFAULT 0.0,
        elements_json TEXT NOT NULL DEFAULT '{}',
        density_g_per_ml REAL NOT NULL DEFAULT 1.0,
        default_dilution_ratio REAL,
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE growth_regulators (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        active_ingredient TEXT NOT NULL DEFAULT '',
        default_dosage_mode TEXT NOT NULL DEFAULT 'ppm',
        default_dosage_value REAL NOT NULL,
        safety_interval_days INTEGER NOT NULL DEFAULT 7,
        usage_interval_days INTEGER NOT NULL DEFAULT 14,
        max_applications_per_season INTEGER,
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE pesticides (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'insecticide',
        active_ingredient TEXT NOT NULL DEFAULT '',
        target_pests TEXT NOT NULL DEFAULT '',
        resistance_group TEXT NOT NULL DEFAULT '',
        default_dosage_mode TEXT NOT NULL DEFAULT 'ratio',
        default_dosage_value REAL NOT NULL,
        safety_interval_days INTEGER NOT NULL DEFAULT 7,
        usage_interval_days INTEGER NOT NULL DEFAULT 7,
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE plants (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        variety TEXT NOT NULL DEFAULT '',
        environment TEXT NOT NULL DEFAULT 'garden_bed',
        location TEXT NOT NULL DEFAULT '',
        planted_date INTEGER NOT NULL,
        growth_stage TEXT NOT NULL DEFAULT 'vegetative',
        quantity INTEGER NOT NULL DEFAULT 1,
        area_sqm REAL,
        expected_harvest_days INTEGER,
        status TEXT NOT NULL DEFAULT 'active',
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE care_plans (
        id TEXT PRIMARY KEY,
        plant_id TEXT NOT NULL DEFAULT '',
        plant_ids_json TEXT NOT NULL DEFAULT '[]',
        title TEXT NOT NULL,
        input_type TEXT NOT NULL,
        input_id TEXT NOT NULL,
        input_name_snapshot TEXT NOT NULL DEFAULT '',
        dosage_amount REAL NOT NULL,
        dosage_unit TEXT NOT NULL,
        water_volume_liters REAL,
        plan_mode TEXT NOT NULL DEFAULT 'interval',
        interval_days INTEGER NOT NULL DEFAULT 7,
        target_total_amount REAL,
        completed_amount REAL NOT NULL DEFAULT 0,
        target_count INTEGER,
        completed_count INTEGER NOT NULL DEFAULT 0,
        deadline_at INTEGER,
        sort_order INTEGER NOT NULL DEFAULT 0,
        last_executed_at INTEGER,
        enabled INTEGER NOT NULL DEFAULT 1,
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE application_logs (
        id TEXT PRIMARY KEY,
        plant_id TEXT NOT NULL,
        care_plan_id TEXT,
        input_type TEXT NOT NULL,
        input_id TEXT NOT NULL,
        input_name_snapshot TEXT NOT NULL DEFAULT '',
        amount REAL NOT NULL,
        unit TEXT NOT NULL,
        water_volume_liters REAL,
        resolved_mass_grams REAL NOT NULL,
        applied_at INTEGER NOT NULL,
        safe_harvest_date INTEGER,
        source TEXT NOT NULL DEFAULT 'manual',
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_app_logs_plant_date ON application_logs (plant_id, applied_at)');

    await db.execute('''
      CREATE TABLE photo_logs (
        id TEXT PRIMARY KEY,
        plant_id TEXT,
        logged_at INTEGER NOT NULL,
        caption TEXT NOT NULL DEFAULT '',
        tags_json TEXT NOT NULL DEFAULT '[]',
        image_filename TEXT NOT NULL,
        image_hash TEXT NOT NULL DEFAULT '',
        image_width INTEGER NOT NULL DEFAULT 0,
        image_height INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_photo_logs_date ON photo_logs (logged_at DESC)');

    await db.execute('''
      CREATE TABLE harvest_logs (
        id TEXT PRIMARY KEY,
        plant_id TEXT NOT NULL,
        harvested_at INTEGER NOT NULL,
        quantity REAL NOT NULL,
        unit TEXT NOT NULL DEFAULT 'kg',
        quality_grade TEXT NOT NULL DEFAULT 'A',
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    // Local-only tables (not synced)
    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_state (
        item_id TEXT PRIMARY KEY,
        item_type TEXT NOT NULL,
        remote_etag TEXT NOT NULL DEFAULT '',
        remote_updated_at INTEGER NOT NULL DEFAULT 0,
        local_updated_at INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }
}
