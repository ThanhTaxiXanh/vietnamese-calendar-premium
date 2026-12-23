import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../backup/backup_service.dart';
import '../database/app_database.dart';
import '../models/event_models.dart';
import '../models/note_models.dart';
import '../models/prayer_models.dart';
import '../models/weather_models.dart';

/// Personal events.
class EventRepository {
  EventRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.db;

  Future<List<PersonalEvent>> listActive() async {
    final rows = await _db.query('personal_events',
        where: 'deleted_at IS NULL', orderBy: 'updated_at DESC');
    return rows.map(PersonalEvent.fromMap).toList();
  }

  Future<List<PersonalEvent>> listAllIncludingDeleted() async {
    final rows = await _db.query('personal_events', orderBy: 'updated_at ASC');
    return rows.map(PersonalEvent.fromMap).toList();
  }

  Future<PersonalEvent?> getById(String id) async {
    final rows =
        await _db.query('personal_events', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : PersonalEvent.fromMap(rows.first);
  }

  Future<void> upsert(PersonalEvent event) async {
    await _db.insert('personal_events', event.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDelete(String id, {int version = 1}) async {
    final now = DateTime.now();
    await _db.update(
      'personal_events',
      {
        'deleted_at': now.millisecondsSinceEpoch,
        'updated_at': now.millisecondsSinceEpoch,
        'version': version,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> removePermanently(String id) async {
    await _db.delete('personal_events', where: 'id = ?', whereArgs: [id]);
  }

  /// Merge a decrypted remote record (LWW by version). Returns 'applied',
  /// 'skipped' or 'conflict'.
  Future<String> mergeRemote(PersonalEvent remote) async {
    final local = await getById(remote.id);
    if (local == null || local.version < remote.version) {
      await _db.insert('personal_events', remote.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      return 'applied';
    }
    if (local.version == remote.version && _sameContent(local.toMap(), remote.toMap())) {
      return 'skipped';
    }
    if (remote.version > local.version) {
      await _db.insert('personal_events', remote.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      return 'applied';
    }
    return 'conflict';
  }

  static bool _sameContent(Map<String, dynamic> a, Map<String, dynamic> b) {
    const keys = [
      'title', 'note', 'category', 'system', 'year', 'month', 'day', //
      'is_leap_month', 'repeat_annually', 'reminder_minutes',
      'reminder_enabled', 'deleted_at',
    ];
    for (final k in keys) {
      if (a[k] != b[k]) return false;
    }
    return true;
  }
}

/// Notebook: notes, to-dos, important dates.
class NoteRepository {
  NoteRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.db;

  Future<List<NoteItem>> listActive() async {
    final rows = await _db.query('notes',
        where: 'deleted_at IS NULL', orderBy: 'updated_at DESC');
    return rows.map(NoteItem.fromMap).toList();
  }

  Future<List<NoteItem>> listAllIncludingDeleted() async {
    final rows = await _db.query('notes', orderBy: 'updated_at ASC');
    return rows.map(NoteItem.fromMap).toList();
  }

  Future<void> upsert(NoteItem note) async {
    await _db.insert('notes', note.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDelete(String id, {int version = 1}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.update(
      'notes',
      {'deleted_at': now, 'updated_at': now, 'version': version},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Merge a decrypted remote note (LWW by version).
  Future<String> mergeRemote(NoteItem remote) async {
    final rows =
        await _db.query('notes', where: 'id = ?', whereArgs: [remote.id]);
    if (rows.isEmpty) {
      await _db.insert('notes', remote.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      return 'applied';
    }
    final local = NoteItem.fromMap(rows.first);
    if (local.version < remote.version) {
      await _db.insert('notes', remote.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      return 'applied';
    }
    if (local.version == remote.version &&
        local.title == remote.title &&
        local.content == remote.content &&
        local.isDone == remote.isDone &&
        local.dueDate == remote.dueDate &&
        local.type == remote.type &&
        local.deletedAt?.millisecondsSinceEpoch ==
            remote.deletedAt?.millisecondsSinceEpoch) {
      return 'skipped';
    }
    return 'conflict';
  }
}

/// Prayer library (static data loaded from assets) plus personal favorites
/// and reading history.
class PrayerRepository {
  PrayerRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.db;

  Future<int> count() async =>
      Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM prayer_articles')) ?? 0;

  Future<List<PrayerArticle>> list({String? category}) async {
    final rows = await _db.query(
      'prayer_articles',
      where: category == null ? null : 'category = ?',
      whereArgs: category == null ? null : [category],
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(PrayerArticle.fromDbMap).toList();
  }

  Future<List<String>> categories() async {
    final rows = await _db.rawQuery(
        'SELECT DISTINCT category FROM prayer_articles ORDER BY category');
    return rows.map((r) => r['category'] as String).toList();
  }

  Future<List<PrayerArticle>> search(String query) async {
    final q = '%${query.trim().toLowerCase()}%';
    final rows = await _db.query(
      'prayer_articles',
      where:
          'lower(title) LIKE ? OR lower(content) LIKE ? OR lower(category) LIKE ? OR lower(occasion) LIKE ? OR lower(tags) LIKE ?',
      whereArgs: [q, q, q, q, q],
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(PrayerArticle.fromDbMap).toList();
  }

  Future<Set<String>> favoriteIds() async {
    final rows = await _db.query('prayer_favorites');
    return rows.map((r) => r['prayer_id'] as String).toSet();
  }

  Future<void> setFavorite(String prayerId, bool favorite) async {
    if (favorite) {
      await _db.insert(
        'prayer_favorites',
        {'prayer_id': prayerId, 'created_at': DateTime.now().millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await _db.delete('prayer_favorites',
          where: 'prayer_id = ?', whereArgs: [prayerId]);
    }
  }

  Future<void> recordRead(String prayerId) async {
    await _db.insert(
      'prayer_history',
      {
        'prayer_id': prayerId,
        'last_read_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<PrayerArticle>> recentlyRead({int limit = 10}) async {
    final rows = await _db.rawQuery('''
      SELECT p.* FROM prayer_articles p
      JOIN prayer_history h ON h.prayer_id = p.id
      ORDER BY h.last_read_at DESC LIMIT ?
    ''', [limit]);
    return rows.map(PrayerArticle.fromDbMap).toList();
  }

  Future<void> clearHistory() async {
    await _db.delete('prayer_history');
  }
}

/// App settings stored in SQLite `app_settings` (non-secret preferences).
class SettingsRepository {
  SettingsRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.db;

  Future<String?> getString(String key) async {
    final rows =
        await _db.query('app_settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setString(String key, String value) async {
    await _db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<bool> getBool(String key, {bool defaultValue = false}) async {
    final v = await getString(key);
    if (v == null) return defaultValue;
    return v == 'true';
  }

  Future<void> setBool(String key, bool value) =>
      setString(key, value ? 'true' : 'false');

  Future<int> getInt(String key, {int defaultValue = 0}) async {
    final v = await getString(key);
    return v == null ? defaultValue : int.tryParse(v) ?? defaultValue;
  }

  Future<void> setInt(String key, int value) => setString(key, '$value');

  Future<Map<String, String>> all() async {
    final rows = await _db.query('app_settings');
    return {
      for (final r in rows) r['key'] as String: r['value'] as String,
    };
  }

  Future<void> putAll(Map<String, String> values) async {
    for (final e in values.entries) {
      await setString(e.key, e.value);
    }
  }
}

/// Weather cache (single row).
class WeatherCacheRepository {
  WeatherCacheRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.db;

  Future<void> save(WeatherSnapshot snapshot) async {
    await _db.insert(
      'weather_cache',
      {
        'id': 1,
        'latitude': snapshot.latitude,
        'longitude': snapshot.longitude,
        'location_name': snapshot.locationName,
        'temperature_c': snapshot.temperatureC,
        'apparent_temperature_c': snapshot.apparentTemperatureC,
        'humidity_percent': snapshot.humidityPercent,
        'wind_speed_kmh': snapshot.windSpeedKmh,
        'weather_code': snapshot.weatherCode,
        'daily_json': jsonEncode(snapshot.daily.map((e) => e.toJson()).toList()),
        'fetched_at': snapshot.fetchedAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<WeatherSnapshot?> load({required bool isStale, String? error}) async {
    final rows = await _db.query('weather_cache', where: 'id = 1');
    if (rows.isEmpty) return null;
    final map = Map<String, dynamic>.from(rows.first);
    final daily = <DailyForecast>[];
    try {
      final raw = jsonDecode(map['daily_json'] as String? ?? '[]') as List<dynamic>;
      for (final e in raw) {
        daily.add(DailyForecast.fromJson(Map<String, dynamic>.from(e as Map)));
      }
    } catch (_) {
      // keep empty forecast
    }
    return WeatherSnapshot(
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      locationName: map['location_name'] as String? ?? '',
      temperatureC: (map['temperature_c'] as num).toDouble(),
      apparentTemperatureC: (map['apparent_temperature_c'] as num).toDouble(),
      humidityPercent: (map['humidity_percent'] as num).toInt(),
      windSpeedKmh: (map['wind_speed_kmh'] as num).toDouble(),
      weatherCode: (map['weather_code'] as num).toInt(),
      daily: daily,
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(map['fetched_at'] as int? ?? 0),
      fromCache: true,
      isStale: isStale,
      error: error,
    );
  }

  Future<void> clear() async {
    await _db.delete('weather_cache');
  }
}

/// Reminder schedule rows.
class ReminderRepository {
  ReminderRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.db;

  Future<void> replaceForEvent(String eventId, DateTime triggerAt) async {
    await _db.delete('reminders', where: 'event_id = ?', whereArgs: [eventId]);
    await _db.insert('reminders', {
      'id': '${eventId}_${triggerAt.millisecondsSinceEpoch}',
      'event_id': eventId,
      'trigger_at': triggerAt.millisecondsSinceEpoch,
      'scheduled': 0,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> deleteForEvent(String eventId) async {
    await _db.delete('reminders', where: 'event_id = ?', whereArgs: [eventId]);
  }

  Future<List<Map<String, dynamic>>> listAll() =>
      _db.query('reminders', orderBy: 'trigger_at ASC');

  Future<void> markScheduled(String id, bool scheduled) async {
    await _db.update('reminders', {'scheduled': scheduled ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }
}

/// Sync devices, sync metadata, conflict records and static metadata.
class SyncRepository {
  SyncRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.db;

  Future<String?> getMeta(String key) async {
    final rows =
        await _db.query('sync_metadata', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String value) async {
    await _db.insert('sync_metadata', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteMeta(String key) async {
    await _db.delete('sync_metadata', where: 'key = ?', whereArgs: [key]);
  }

  Future<List<Map<String, dynamic>>> listDevices() =>
      _db.query('sync_devices', orderBy: 'linked_at DESC');

  Future<void> upsertDevice({
    required String id,
    required String name,
    String? accountId,
    String? publicKey,
    required String status,
    int? linkedAt,
    int? lastSyncAt,
  }) async {
    await _db.insert(
      'sync_devices',
      {
        'id': id,
        'name': name,
        'account_id': accountId,
        'public_key': publicKey,
        'status': status,
        'linked_at': linkedAt,
        'last_sync_at': lastSyncAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setDeviceStatus(String id, String status) async {
    await _db.update('sync_devices', {'status': status},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAllSyncData() async {
    await _db.delete('sync_devices');
    await _db.delete('sync_metadata');
    await _db.delete('conflict_records');
  }

  Future<void> addConflict({
    required String collection,
    required String recordId,
    required Map<String, dynamic> local,
    required Map<String, dynamic> remote,
  }) async {
    await _db.insert(
      'conflict_records',
      {
        'id': '${DateTime.now().microsecondsSinceEpoch}_${collection}_$recordId',
        'collection': collection,
        'record_id': recordId,
        'local_json': jsonEncode(local),
        'remote_json': jsonEncode(remote),
        'resolved': 0,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> listConflicts() =>
      _db.query('conflict_records', orderBy: 'created_at DESC');

  Future<int> unresolvedConflictCount() async =>
      Sqflite.firstIntValue(await _db.rawQuery(
          'SELECT COUNT(*) FROM conflict_records WHERE resolved = 0')) ??
      0;

  Future<void> resolveConflict(String id) async {
    await _db.update('conflict_records', {'resolved': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<Map<String, String>> calendarMetadata() async {
    final rows = await _db.query('calendar_metadata');
    return {
      for (final r in rows) r['key'] as String: r['value'] as String,
    };
  }
}

/// Collects and restores all personal data for backup / restore.
class BackupRepository {
  BackupRepository({
    required this.events,
    required this.notes,
    required this.prayers,
    required this.settings,
  });

  final EventRepository events;
  final NoteRepository notes;
  final PrayerRepository prayers;
  final SettingsRepository settings;

  /// Settings keys that are safe and useful to include in a backup.
  static const Set<String> backedUpSettingKeys = {
    'theme_mode',
    'font_scale',
    'weather_enabled',
    'weather_location_name',
    'weather_latitude',
    'weather_longitude',
    'home_card_order',
    'notifications_enabled',
  };

  Future<BackupData> collect() async {
    final allSettings = await settings.all();
    final favorites = await prayers.favoriteIds();
    return BackupData(
      events: await events.listAllIncludingDeleted(),
      notes: await notes.listAllIncludingDeleted(),
      favoritePrayerIds: favorites.toList(),
      settings: {
        for (final k in backedUpSettingKeys)
          if (allSettings.containsKey(k)) k: allSettings[k]!,
      },
    );
  }

  /// Restore data from a backup. Existing personal data is replaced by the
  /// backup (newer version wins for records with the same id).
  Future<({int events, int notes})> restore(BackupData data) async {
    var eventCount = 0;
    var noteCount = 0;
    for (final e in data.events) {
      final existing = await events.getById(e.id);
      if (existing == null || existing.version <= e.version) {
        await events.upsert(e);
        eventCount++;
      }
    }
    for (final n in data.notes) {
      final result = await notes.mergeRemote(n);
      if (result != 'skipped') noteCount++;
    }
    final currentFavs = await prayers.favoriteIds();
    for (final id in data.favoritePrayerIds) {
      if (!currentFavs.contains(id)) {
        await prayers.setFavorite(id, true);
      }
    }
    await settings.putAll(data.settings);
    return (events: eventCount, notes: noteCount);
  }
}
