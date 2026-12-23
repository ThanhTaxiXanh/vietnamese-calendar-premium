import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/backup/backup_service.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/models/event_models.dart';
import 'package:vietnamese_calendar_premium/core/models/note_models.dart';
import 'package:vietnamese_calendar_premium/core/models/weather_models.dart';
import 'package:vietnamese_calendar_premium/core/repositories/repositories.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('lichviet_db_test');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<AppDatabase> openTestDb({String name = 'test.db'}) async {
    return AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(tempDir.path, name),
      seedAssets: false,
    );
  }

  test('Tạo đủ các bảng theo thiết kế', () async {
    final appDb = await openTestDb();
    final rows = await appDb.db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name");
    final names = rows.map((r) => r['name'] as String).toSet();
    expect(
      names,
      containsAll([
        'calendar_metadata',
        'calendar_events',
        'personal_events',
        'reminders',
        'notes',
        'prayer_articles',
        'prayer_favorites',
        'prayer_history',
        'weather_cache',
        'sync_devices',
        'sync_metadata',
        'conflict_records',
        'app_settings',
      ]),
    );
    expect(await appDb.db.getVersion(), AppDatabase.schemaVersion);
    await appDb.close();
  });

  test('Lưu, sửa, xóa mềm sự kiện và khôi phục từ thùng rác', () async {
    final appDb = await openTestDb();
    final repo = EventRepository(appDb);
    final now = DateTime(2024, 5, 1, 12);
    final event = PersonalEvent(
      id: 'e1',
      title: 'Sinh nhật mẹ',
      note: 'Nhớ mua hoa',
      category: EventCategory.birthday,
      system: CalendarSystem.lunar,
      year: 2020,
      month: 8,
      day: 15,
      isLeapMonth: true,
      reminderEnabled: true,
      reminderMinutes: 1440,
      createdAt: now,
      updatedAt: now,
    );
    await repo.upsert(event);
    var active = await repo.listActive();
    expect(active.length, 1);
    expect(active.first.title, 'Sinh nhật mẹ');
    expect(active.first.isLeapMonth, true);
    expect(active.first.system, CalendarSystem.lunar);

    // Chỉnh sửa
    final edited = event.copyWith(title: 'Sinh nhật mẹ yêu', version: 2, updatedAt: now.add(const Duration(minutes: 1)));
    await repo.upsert(edited);
    expect((await repo.listActive()).first.title, 'Sinh nhật mẹ yêu');
    expect((await repo.listActive()).first.version, 2);

    // Xóa mềm: ẩn khỏi danh sách nhưng vẫn còn cho đồng bộ
    await repo.softDelete('e1', version: 3);
    expect(await repo.listActive(), isEmpty);
    final all = await repo.listAllIncludingDeleted();
    expect(all.length, 1);
    expect(all.first.isDeleted, true);

    // Khôi phục
    await repo.upsert(all.first.copyWith(clearDeletedAt: true, version: 4));
    expect((await repo.listActive()).length, 1);
    await appDb.close();
  });

  test('Trộn bản ghi đồng bộ theo phiên bản (LWW) và phát hiện xung đột', () async {
    final appDb = await openTestDb();
    final repo = EventRepository(appDb);
    final now = DateTime(2024, 5, 1, 12);
    final base = PersonalEvent(id: 'e1', title: 'A', year: 2024, month: 1, day: 1, createdAt: now, updatedAt: now, version: 2);
    await repo.upsert(base);
    // Bản xa cũ hơn: bỏ qua
    final older = base.copyWith(title: 'Old', version: 1);
    expect(await repo.mergeRemote(older), 'conflict');
    expect((await repo.getById('e1'))!.title, 'A');
    // Bản xa mới hơn: áp dụng
    final newer = base.copyWith(title: 'New', version: 3);
    expect(await repo.mergeRemote(newer), 'applied');
    expect((await repo.getById('e1'))!.title, 'New');
    // Cùng phiên bản, cùng nội dung: bỏ qua
    expect(await repo.mergeRemote(newer), 'skipped');
    // Cùng phiên bản, khác nội dung: xung đột
    expect(await repo.mergeRemote(base.copyWith(title: 'Different', version: 3)), 'conflict');

    final notes = NoteRepository(appDb);
    final note = NoteItem(id: 'n1', title: 'Mua sữa', type: NoteType.todo, createdAt: now, updatedAt: now);
    await notes.upsert(note);
    expect(await notes.mergeRemote(note.copyWith(isDone: true, version: 2, updatedAt: now)), 'applied');
    expect((await notes.listActive()).first.isDone, true);
    await notes.softDelete('n1', version: 3);
    expect(await notes.listActive(), isEmpty);
    await appDb.close();
  });

  test('Cài đặt, thời tiết và thư viện văn khấn', () async {
    final appDb = await openTestDb();
    final settings = SettingsRepository(appDb);
    await settings.setBool('weather_enabled', true);
    await settings.setString('theme_mode', 'dark');
    expect(await settings.getBool('weather_enabled'), true);
    expect(await settings.getString('theme_mode'), 'dark');
    expect((await settings.all()).length, 2);

    final weather = WeatherCacheRepository(appDb);
    final snap = WeatherSnapshot(
      latitude: 21.03,
      longitude: 105.85,
      locationName: 'Hà Nội',
      temperatureC: 28.5,
      apparentTemperatureC: 31,
      humidityPercent: 70,
      windSpeedKmh: 8,
      weatherCode: 1,
      daily: [DailyForecast(date: DateTime(2024, 5, 1), tempMaxC: 33, tempMinC: 25, weatherCode: 2, precipitationChance: 30)],
      fetchedAt: DateTime(2024, 5, 1, 7, 30),
    );
    await weather.save(snap);
    final loaded = await weather.load(isStale: true, error: 'offline');
    expect(loaded, isNotNull);
    expect(loaded!.locationName, 'Hà Nội');
    expect(loaded.temperatureC, 28.5);
    expect(loaded.daily.length, 1);
    expect(loaded.isStale, true);
    expect(loaded.fromCache, true);

    // Văn khấn: thêm 2 bài, yêu thích, lịch sử đọc
    final prayers = PrayerRepository(appDb);
    for (final id in ['vk_001', 'vk_002']) {
      await appDb.db.insert('prayer_articles', {
        'id': id,
        'title': 'Bài $id',
        'category': 'Gia tiên',
        'region': 'Toàn quốc',
        'occasion': 'Thắp hương',
        'content': 'Nội dung $id về gia tiên',
        'source': 'Biên soạn',
        'license': 'CC BY 4.0',
        'version': '1.0',
        'tags': 'gia tiên',
        'updated_at': 1,
      });
    }
    expect(await prayers.count(), 2);
    expect((await prayers.search('gia tiên')).length, 2);
    await prayers.setFavorite('vk_001', true);
    expect(await prayers.favoriteIds(), {'vk_001'});
    await prayers.recordRead('vk_002');
    expect((await prayers.recentlyRead()).first.id, 'vk_002');
    await prayers.setFavorite('vk_001', false);
    expect(await prayers.favoriteIds(), isEmpty);
    await appDb.close();
  });

  test('Nâng cấp cơ sở dữ liệu từ phiên bản 1 lên 2 không làm mất dữ liệu', () async {
    final dbPath = p.join(tempDir.path, 'upgrade.db');
    // Giả lập bản cài cũ (schema v1, chỉ có một số bảng).
    final oldDb = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, v) async {
          await AppDatabase.createSchemaV1(db);
        },
      ),
    );
    await oldDb.insert('personal_events', {
      'id': 'legacy_1',
      'title': 'Giỗ ông nội',
      'system': 'lunar',
      'year': 2015,
      'month': 10,
      'day': 12,
      'created_at': 1000,
      'updated_at': 1000,
      'version': 1,
    });
    await oldDb.insert('app_settings', {'key': 'theme_mode', 'value': 'dark'});
    await oldDb.close();

    // Mở bằng AppDatabase (schema v2): tự động migration.
    final appDb = await AppDatabase.open(factory: databaseFactoryFfi, path: dbPath, seedAssets: false);
    expect(await appDb.db.getVersion(), 2);
    final events = await EventRepository(appDb).listActive();
    expect(events.length, 1);
    expect(events.first.id, 'legacy_1');
    expect(events.first.title, 'Giỗ ông nội');
    expect(await SettingsRepository(appDb).getString('theme_mode'), 'dark');
    final tables = await appDb.db.rawQuery("SELECT name FROM sqlite_master WHERE type='table'");
    expect(tables.map((r) => r['name']), contains('prayer_history'));
    await appDb.close();
  });

  test('Sao lưu và khôi phục qua BackupRepository', () async {
    final source = await openTestDb(name: 'source.db');
    final now = DateTime(2024, 6, 1);
    final eventRepo = EventRepository(source);
    await eventRepo.upsert(PersonalEvent(
      id: 'e1', title: 'Sinh nhật bố', year: 1960, month: 3, day: 5, createdAt: now, updatedAt: now,
    ));
    final noteRepo = NoteRepository(source);
    await noteRepo.upsert(NoteItem(id: 'n1', title: 'Mua quà', type: NoteType.todo, createdAt: now, updatedAt: now));
    final prayerRepo = PrayerRepository(source);
    await appDbInsertPrayer(source, 'vk_001');
    await prayerRepo.setFavorite('vk_001', true);
    final settingsRepo = SettingsRepository(source);
    await settingsRepo.setString('theme_mode', 'dark');
    await settingsRepo.setString('secret_unrelated_key', 'not-backed-up');

    final backupRepo = BackupRepository(events: eventRepo, notes: noteRepo, prayers: prayerRepo, settings: settingsRepo);
    final data = await backupRepo.collect();
    expect(data.events.length, 1);
    expect(data.notes.length, 1);
    expect(data.favoritePrayerIds, ['vk_001']);
    expect(data.settings['theme_mode'], 'dark');
    expect(data.settings.containsKey('secret_unrelated_key'), false);

    // Ghi ra JSON, đọc lại, khôi phục sang CSDL khác.
    final jsonText = await BackupService.exportPlainJson(data);
    final validation = await BackupService.validatePlain(jsonText);
    expect(validation.valid, true);
    expect(validation.eventCount, 1);
    final imported = await BackupService.importPlain(jsonText);

    final target = await openTestDb(name: 'target.db');
    await appDbInsertPrayer(target, 'vk_001');
    final restoreRepo = BackupRepository(
      events: EventRepository(target),
      notes: NoteRepository(target),
      prayers: PrayerRepository(target),
      settings: SettingsRepository(target),
    );
    final result = await restoreRepo.restore(imported);
    expect(result.events, 1);
    expect(result.notes, 1);
    expect((await EventRepository(target).listActive()).first.title, 'Sinh nhật bố');
    expect((await NoteRepository(target).listActive()).first.title, 'Mua quà');
    expect(await PrayerRepository(target).favoriteIds(), {'vk_001'});
    expect(await SettingsRepository(target).getString('theme_mode'), 'dark');
    await source.close();
    await target.close();
  });
}

Future<void> appDbInsertPrayer(AppDatabase appDb, String id) async {
  await appDb.db.insert('prayer_articles', {
    'id': id,
    'title': 'Văn khấn gia tiên',
    'category': 'Gia tiên',
    'region': 'Toàn quốc',
    'occasion': 'Thắp hương',
    'content': 'Nội dung',
    'source': 'Biên soạn',
    'license': 'CC BY 4.0',
    'version': '1.0',
    'tags': '',
    'updated_at': 1,
  });
}
