import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../festivals/festivals.dart';

/// Opens and migrates the local SQLite database.
///
/// Static (bundled) tables: `calendar_metadata`, `calendar_events`,
/// `prayer_articles`. They are filled from app assets and can be rebuilt.
/// Personal tables: `personal_events`, `reminders`, `notes`,
/// `prayer_favorites`, `prayer_history`, `weather_cache`, `sync_devices`,
/// `sync_metadata`, `conflict_records`, `app_settings`. They belong to the
/// user and are never dropped by a migration.
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static const int schemaVersion = 2;
  static const String dbFileName = 'lich_viet_premium.db';

  /// Opens the database. [factory] and [path] allow tests to use an
  /// in-memory database (sqflite_common_ffi).
  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String? path,
    bool seedAssets = true,
  }) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), dbFileName);
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await createSchemaV1(db);
          await _upgradeToV2(db);
          await db.setVersion(schemaVersion);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _upgradeToV2(db);
          }
        },
      ),
    );
    final appDb = AppDatabase._(db);
    if (seedAssets) {
      await appDb._seedIfNeeded();
    }
    return appDb;
  }

  /// Schema version 1. Kept public so migration tests can build an old
  /// database and verify the upgrade to the current version.
  static Future<void> createSchemaV1(Database db) async {
    await db.execute('''
      CREATE TABLE calendar_metadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE calendar_events (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        is_lunar INTEGER NOT NULL,
        month INTEGER NOT NULL,
        day INTEGER NOT NULL,
        description TEXT,
        legal_note TEXT,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE personal_events (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'other',
        system TEXT NOT NULL DEFAULT 'solar',
        year INTEGER NOT NULL,
        month INTEGER NOT NULL,
        day INTEGER NOT NULL,
        is_leap_month INTEGER NOT NULL DEFAULT 0,
        repeat_annually INTEGER NOT NULL DEFAULT 1,
        reminder_minutes INTEGER NOT NULL DEFAULT 0,
        reminder_enabled INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE TABLE reminders (
        id TEXT PRIMARY KEY,
        event_id TEXT NOT NULL,
        trigger_at INTEGER NOT NULL,
        scheduled INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (event_id) REFERENCES personal_events (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        content TEXT NOT NULL DEFAULT '',
        type TEXT NOT NULL DEFAULT 'note',
        is_done INTEGER NOT NULL DEFAULT 0,
        due_date TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE TABLE prayer_articles (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        region TEXT NOT NULL,
        occasion TEXT NOT NULL,
        content TEXT NOT NULL,
        source TEXT NOT NULL,
        license TEXT NOT NULL,
        version TEXT NOT NULL,
        tags TEXT NOT NULL DEFAULT '',
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE prayer_favorites (
        prayer_id TEXT PRIMARY KEY,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE weather_cache (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        location_name TEXT NOT NULL,
        temperature_c REAL NOT NULL,
        apparent_temperature_c REAL NOT NULL,
        humidity_percent INTEGER NOT NULL,
        wind_speed_kmh REAL NOT NULL,
        weather_code INTEGER NOT NULL,
        daily_json TEXT NOT NULL,
        fetched_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_devices (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        account_id TEXT,
        public_key TEXT,
        status TEXT NOT NULL DEFAULT 'local',
        linked_at INTEGER,
        last_sync_at INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_metadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE conflict_records (
        id TEXT PRIMARY KEY,
        collection TEXT NOT NULL,
        record_id TEXT NOT NULL,
        local_json TEXT NOT NULL,
        remote_json TEXT NOT NULL,
        resolved INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _upgradeToV2(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS prayer_history (
        prayer_id TEXT PRIMARY KEY,
        last_read_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_personal_events_updated ON personal_events (updated_at)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_notes_updated ON notes (updated_at)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_reminders_event ON reminders (event_id)');
  }

  Future<void> _seedIfNeeded() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final seeded = await db.query('calendar_metadata',
        where: 'key = ?', whereArgs: ['static_seed_version']);
    final currentSeed = seeded.isEmpty
        ? null
        : int.tryParse(seeded.first['value'] as String? ?? '');
    if (currentSeed == 1) return;

    await db.transaction((txn) async {
      // Festivals -> calendar_events (static data).
      for (final f in Festivals.all) {
        await txn.insert(
          'calendar_events',
          {
            'id': f.id,
            'name': f.name,
            'kind': f.kind.name,
            'is_lunar': f.isLunar ? 1 : 0,
            'month': f.month,
            'day': f.day,
            'description': f.description,
            'legal_note': f.legalNote,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Prayers from asset bundle (static data).
      try {
        final raw = await rootBundle.loadString('assets/data/prayers.json');
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final articles = (decoded['articles'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        for (final a in articles) {
          await txn.insert(
            'prayer_articles',
            {
              'id': a['id'],
              'title': a['title'],
              'category': a['category'] ?? 'Khác',
              'region': a['region'] ?? 'Toàn quốc',
              'occasion': a['occasion'] ?? '',
              'content': a['content'],
              'source': a['source'] ?? '',
              'license': a['license'] ?? '',
              'version': a['version'] ?? '1.0',
              'tags': (a['tags'] as List<dynamic>? ?? const []).join(','),
              'updated_at': now,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      } catch (_) {
        // Assets are unavailable in some test environments; the seeder can
        // run again when the app opens for the first time.
      }

      await txn.insert(
        'calendar_metadata',
        {
          'key': 'calendar_range',
          'value': '1800-01-01..2199-12-31',
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'calendar_metadata',
        {
          'key': 'calendar_rules',
          'value': 'Meeus astronomy; UTC+8 before 1968, UTC+7 from 1968',
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'calendar_metadata',
        {
          'key': 'static_seed_version',
          'value': '1',
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> close() => db.close();
}
