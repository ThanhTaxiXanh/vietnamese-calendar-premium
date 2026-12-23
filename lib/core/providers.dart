import 'dart:async';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'calendar/lunar_core.dart';
import 'database/app_database.dart';
import 'models/event_models.dart';
import 'models/note_models.dart';
import 'models/prayer_models.dart';
import 'models/weather_models.dart';
import 'reminders/notification_service.dart';
import 'repositories/repositories.dart';
import 'security/crypto_service.dart';
import 'sync/sync_service.dart';
import 'weather/weather_service.dart';

// ---------------------------------------------------------------- database

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('appDatabaseProvider must be overridden in main()');
});

final eventRepoProvider = Provider((ref) => EventRepository(ref.watch(appDatabaseProvider)));
final noteRepoProvider = Provider((ref) => NoteRepository(ref.watch(appDatabaseProvider)));
final prayerRepoProvider = Provider((ref) => PrayerRepository(ref.watch(appDatabaseProvider)));
final settingsRepoProvider = Provider((ref) => SettingsRepository(ref.watch(appDatabaseProvider)));
final weatherCacheProvider =
    Provider((ref) => WeatherCacheRepository(ref.watch(appDatabaseProvider)));
final reminderRepoProvider =
    Provider((ref) => ReminderRepository(ref.watch(appDatabaseProvider)));
final syncRepoProvider = Provider((ref) => SyncRepository(ref.watch(appDatabaseProvider)));
final backupRepoProvider = Provider((ref) => BackupRepository(
      events: ref.watch(eventRepoProvider),
      notes: ref.watch(noteRepoProvider),
      prayers: ref.watch(prayerRepoProvider),
      settings: ref.watch(settingsRepoProvider),
    ));

final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService());
final weatherServiceProvider = Provider<WeatherService>((ref) {
  final service = WeatherService();
  ref.onDispose(service.dispose);
  return service;
});

/// Base URL of the optional sync backend. Change in Settings if you deploy
/// the bundled Cloudflare Worker to your own account.
const String defaultSyncBaseUrl = String.fromEnvironment(
  'SYNC_BASE_URL',
  defaultValue: 'https://lich-viet-sync.example.workers.dev',
);

/// Non-secret persistent key/value store used for secrets in tests.
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class MemorySecretStore implements SecretStore {
  final Map<String, String> _values = {};
  @override
  Future<String?> read(String key) async => _values[key];
  @override
  Future<void> write(String key, String value) async => _values[key] = value;
  @override
  Future<void> delete(String key) async => _values.remove(key);
}

class FlutterSecureKeyStore implements SecretStore {
  FlutterSecureKeyStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

final secretStoreProvider = Provider<SecretStore>((ref) => FlutterSecureKeyStore());

// ---------------------------------------------------------------- settings

class AppSettings {
  final ThemeMode themeMode;
  final double fontScale;
  final bool notificationsEnabled;
  final bool weatherEnabled;
  final GeoLocation weatherLocation;
  final List<String> homeCardOrder;
  final String syncBaseUrl;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.fontScale = 1.0,
    this.notificationsEnabled = false,
    this.weatherEnabled = false,
    this.weatherLocation = WeatherService.defaultLocation,
    this.homeCardOrder = defaultHomeCards,
    this.syncBaseUrl = defaultSyncBaseUrl,
  });

  static const List<String> defaultHomeCards = [
    'day', 'weather', 'almanac', 'festivals', 'events', 'month',
  ];

  static const Map<String, String> homeCardLabels = {
    'day': 'Ngày hôm nay',
    'weather': 'Thời tiết',
    'almanac': 'Ngày tốt xấu, giờ hoàng đạo',
    'festivals': 'Ngày lễ, ngày kỷ niệm',
    'events': 'Sự kiện sắp tới',
    'month': 'Lịch tháng',
  };

  AppSettings copyWith({
    ThemeMode? themeMode,
    double? fontScale,
    bool? notificationsEnabled,
    bool? weatherEnabled,
    GeoLocation? weatherLocation,
    List<String>? homeCardOrder,
    String? syncBaseUrl,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        fontScale: fontScale ?? this.fontScale,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        weatherEnabled: weatherEnabled ?? this.weatherEnabled,
        weatherLocation: weatherLocation ?? this.weatherLocation,
        homeCardOrder: homeCardOrder ?? this.homeCardOrder,
        syncBaseUrl: syncBaseUrl ?? this.syncBaseUrl,
      );
}

class SettingsController extends AsyncNotifier<AppSettings> {
  SettingsRepository get _repo => ref.read(settingsRepoProvider);

  @override
  Future<AppSettings> build() => _load();

  Future<AppSettings> _load() async {
    final repo = _repo;
    final theme = await repo.getString('theme_mode');
    final fontScale = double.tryParse(await repo.getString('font_scale') ?? '') ?? 1.0;
    final orderRaw = await repo.getString('home_card_order');
    var order = AppSettings.defaultHomeCards;
    if (orderRaw != null && orderRaw.isNotEmpty) {
      final parsed = orderRaw.split(',').where((e) => AppSettings.defaultHomeCards.contains(e)).toList();
      for (final c in AppSettings.defaultHomeCards) {
        if (!parsed.contains(c)) parsed.add(c);
      }
      order = parsed;
    }
    final lat = double.tryParse(await repo.getString('weather_latitude') ?? '');
    final lon = double.tryParse(await repo.getString('weather_longitude') ?? '');
    final name = await repo.getString('weather_location_name');
    return AppSettings(
      themeMode: theme == 'dark'
          ? ThemeMode.dark
          : theme == 'light'
              ? ThemeMode.light
              : ThemeMode.system,
      fontScale: fontScale.clamp(0.85, 1.4),
      notificationsEnabled: await repo.getBool('notifications_enabled'),
      weatherEnabled: await repo.getBool('weather_enabled'),
      weatherLocation: lat != null && lon != null
          ? GeoLocation(lat, lon, name ?? WeatherService.defaultLocation.name)
          : WeatherService.defaultLocation,
      homeCardOrder: order,
      syncBaseUrl: await repo.getString('sync_base_url') ?? defaultSyncBaseUrl,
    );
  }

  Future<void> _update(AppSettings next, {Map<String, String>? persist}) async {
    final repo = _repo;
    state = AsyncData(next);
    final values = persist ?? {};
    for (final e in values.entries) {
      await repo.setString(e.key, e.value);
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final current = state.value ?? const AppSettings();
    await _update(current.copyWith(themeMode: mode),
        persist: {'theme_mode': mode.name});
  }

  Future<void> setFontScale(double scale) async {
    final clamped = scale.clamp(0.85, 1.4).toDouble();
    final current = state.value ?? const AppSettings();
    await _update(current.copyWith(fontScale: clamped),
        persist: {'font_scale': clamped.toStringAsFixed(2)});
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    final current = state.value ?? const AppSettings();
    await _update(current.copyWith(notificationsEnabled: enabled),
        persist: {'notifications_enabled': enabled ? 'true' : 'false'});
  }

  Future<void> setWeatherEnabled(bool enabled) async {
    final current = state.value ?? const AppSettings();
    await _update(current.copyWith(weatherEnabled: enabled),
        persist: {'weather_enabled': enabled ? 'true' : 'false'});
  }

  Future<void> setWeatherLocation(GeoLocation location) async {
    final current = state.value ?? const AppSettings();
    await _update(current.copyWith(weatherLocation: location), persist: {
      'weather_latitude': location.latitude.toString(),
      'weather_longitude': location.longitude.toString(),
      'weather_location_name': location.name,
    });
  }

  Future<void> setHomeCardOrder(List<String> order) async {
    final current = state.value ?? const AppSettings();
    await _update(current.copyWith(homeCardOrder: order),
        persist: {'home_card_order': order.join(',')});
  }

  Future<void> setSyncBaseUrl(String url) async {
    final current = state.value ?? const AppSettings();
    await _update(current.copyWith(syncBaseUrl: url.trim()), persist: {'sync_base_url': url.trim()});
  }
}

final settingsProvider =
    AsyncNotifierProvider<SettingsController, AppSettings>(SettingsController.new);

// ------------------------------------------------------------------ events

class EventsController extends AsyncNotifier<List<PersonalEvent>> {
  EventRepository get _repo => ref.read(eventRepoProvider);

  @override
  Future<List<PersonalEvent>> build() => _repo.listActive();

  Future<void> save(PersonalEvent event) async {
    await _repo.upsert(event);
    await _syncReminder(event);
    state = AsyncData(await _repo.listActive());
  }

  Future<void> delete(PersonalEvent event) async {
    await _repo.softDelete(event.id, version: event.version + 1);
    await ref.read(reminderRepoProvider).deleteForEvent(event.id);
    state = AsyncData(await _repo.listActive());
  }

  Future<void> restore(PersonalEvent event) async {
    await _repo.upsert(event.copyWith(clearDeletedAt: true, version: event.version + 1));
    state = AsyncData(await _repo.listActive());
  }

  Future<void> _syncReminder(PersonalEvent event) async {
    final reminders = ref.read(reminderRepoProvider);
    final notifications = ref.read(notificationServiceProvider);
    final settings = ref.read(settingsProvider).value;
    await reminders.deleteForEvent(event.id);
    if (!event.reminderEnabled || event.isDeleted || settings?.notificationsEnabled != true) {
      return;
    }
    final next = EventRecurrence.nextOccurrence(
        event, SolarDate.fromDateTime(DateTime.now()));
    if (next == null) return;
    final trigger = EventRecurrence.reminderTime(next);
    await reminders.replaceForEvent(event.id, trigger);
    await notifications.scheduleEventReminder(next);
  }

  /// Re-schedule reminders for all active events (used when notifications
  /// are switched on).
  Future<void> rescheduleAll() async {
    final events = await _repo.listActive();
    for (final e in events) {
      await _syncReminder(e);
    }
  }
}

final eventsProvider =
    AsyncNotifierProvider<EventsController, List<PersonalEvent>>(EventsController.new);

// ------------------------------------------------------------------- notes

class NotesController extends AsyncNotifier<List<NoteItem>> {
  NoteRepository get _repo => ref.read(noteRepoProvider);

  @override
  Future<List<NoteItem>> build() => _repo.listActive();

  Future<void> save(NoteItem note) async {
    await _repo.upsert(note);
    state = AsyncData(await _repo.listActive());
  }

  Future<void> toggleDone(NoteItem note) async {
    await _repo.upsert(note.copyWith(
      isDone: !note.isDone,
      updatedAt: DateTime.now(),
      version: note.version + 1,
    ));
    state = AsyncData(await _repo.listActive());
  }

  Future<void> delete(NoteItem note) async {
    await _repo.softDelete(note.id, version: note.version + 1);
    state = AsyncData(await _repo.listActive());
  }
}

final notesProvider = AsyncNotifierProvider<NotesController, List<NoteItem>>(NotesController.new);

// ----------------------------------------------------------------- prayers

final prayersProvider = FutureProvider<List<PrayerArticle>>((ref) async {
  return ref.watch(prayerRepoProvider).list();
});

final prayerCategoriesProvider = FutureProvider<List<String>>((ref) async {
  return ref.watch(prayerRepoProvider).categories();
});

class PrayerFavoritesController extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() => ref.read(prayerRepoProvider).favoriteIds();

  Future<void> toggle(String prayerId) async {
    final current = {...state.value ?? const <String>{}};
    final favorite = !current.contains(prayerId);
    await ref.read(prayerRepoProvider).setFavorite(prayerId, favorite);
    if (favorite) {
      current.add(prayerId);
    } else {
      current.remove(prayerId);
    }
    state = AsyncData(current);
  }
}

final prayerFavoritesProvider =
    AsyncNotifierProvider<PrayerFavoritesController, Set<String>>(PrayerFavoritesController.new);

final prayerHistoryProvider = FutureProvider<List<PrayerArticle>>((ref) async {
  // Rebuild when favorites change is not needed; the reader invalidates it.
  return ref.watch(prayerRepoProvider).recentlyRead();
});

// ----------------------------------------------------------------- weather

class WeatherState {
  final WeatherSnapshot? snapshot;
  final bool loading;
  final String? error;
  const WeatherState({this.snapshot, this.loading = false, this.error});
}

class WeatherController extends AsyncNotifier<WeatherState> {
  @override
  Future<WeatherState> build() async {
    final settings = await ref.watch(settingsProvider.future);
    if (!settings.weatherEnabled) return const WeatherState();
    final cache = ref.read(weatherCacheProvider);
    final cached = await cache.load(isStale: false);
    if (cached != null) {
      return WeatherState(
        snapshot: cached.copyWith(
          isStale: WeatherService.isStale(cached.fetchedAt),
        ),
      );
    }
    return const WeatherState();
  }

  Future<void> refresh() async {
    final settings = ref.read(settingsProvider).value;
    if (settings == null || !settings.weatherEnabled) return;
    final previous = state.value?.snapshot;
    state = AsyncData(WeatherState(snapshot: previous, loading: true));
    try {
      final fresh = await ref.read(weatherServiceProvider).fetchWeather(
            latitude: settings.weatherLocation.latitude,
            longitude: settings.weatherLocation.longitude,
            locationName: settings.weatherLocation.name,
          );
      await ref.read(weatherCacheProvider).save(fresh);
      state = AsyncData(WeatherState(snapshot: fresh));
    } catch (e) {
      final cache = ref.read(weatherCacheProvider);
      final cached = await cache.load(
        isStale: true,
        error: 'Không cập nhật được thời tiết. Đang hiển thị dữ liệu cũ.',
      );
      state = AsyncData(WeatherState(
        snapshot: cached ?? previous?.copyWith(isStale: true, error: e.toString()),
        error: e.toString(),
      ));
    }
  }
}

final weatherProvider =
    AsyncNotifierProvider<WeatherController, WeatherState>(WeatherController.new);

// -------------------------------------------------------------------- sync

class SyncState {
  final bool busy;
  final bool registered;
  final String? accountId;
  final String? serverDeviceId;
  final String? message;
  final bool isError;
  final String? createdRecoveryKey;

  const SyncState({
    this.busy = false,
    this.registered = false,
    this.accountId,
    this.serverDeviceId,
    this.message,
    this.isError = false,
    this.createdRecoveryKey,
  });

  SyncState copyWith({
    bool? busy,
    bool? registered,
    String? accountId,
    String? serverDeviceId,
    String? message,
    bool? isError,
    String? createdRecoveryKey,
    bool clearMessage = false,
    bool clearRecoveryKey = false,
  }) =>
      SyncState(
        busy: busy ?? this.busy,
        registered: registered ?? this.registered,
        accountId: accountId ?? this.accountId,
        serverDeviceId: serverDeviceId ?? this.serverDeviceId,
        message: clearMessage ? null : (message ?? this.message),
        isError: isError ?? this.isError,
        createdRecoveryKey:
            clearRecoveryKey ? null : (createdRecoveryKey ?? this.createdRecoveryKey),
      );
}

class SyncController extends AsyncNotifier<SyncState> {
  SyncService _service() {
    final settings = ref.read(settingsProvider).value;
    return SyncService(
      baseUrl: settings?.syncBaseUrl ?? defaultSyncBaseUrl,
      events: ref.read(eventRepoProvider),
      notes: ref.read(noteRepoProvider),
      syncRepo: ref.read(syncRepoProvider),
    );
  }

  SecretStore get _secrets => ref.read(secretStoreProvider);

  @override
  Future<SyncState> build() async {
    final repo = ref.read(syncRepoProvider);
    final accountId = await repo.getMeta('account_id');
    final token = await repo.getMeta('device_token');
    final serverDeviceId = await repo.getMeta('server_device_id');
    return SyncState(
      registered: accountId != null && token != null,
      accountId: accountId,
      serverDeviceId: serverDeviceId,
    );
  }

  Future<void> _ensureIdentity() async {
    if (await _secrets.read('x25519_seed') == null) {
      final identity = await CryptoService.generateIdentity();
      final encSeed = await identity.encryptionKeyPair.extractPrivateKeyBytes();
      final signSeed = await identity.signingKeyPair.extractPrivateKeyBytes();
      await _secrets.write('device_id', identity.deviceId);
      await _secrets.write('x25519_seed', CryptoService.base32Encode(encSeed));
      await _secrets.write('ed25519_seed', CryptoService.base32Encode(signSeed));
    }
  }

  Future<SyncSession?> _loadSession() async {
    final repo = ref.read(syncRepoProvider);
    final accountId = await repo.getMeta('account_id');
    final serverDeviceId = await repo.getMeta('server_device_id');
    final token = await repo.getMeta('device_token');
    final encSeed = await _secrets.read('x25519_seed');
    final signSeed = await _secrets.read('ed25519_seed');
    final mk = await _secrets.read('master_key');
    if (accountId == null ||
        serverDeviceId == null ||
        token == null ||
        encSeed == null ||
        signSeed == null ||
        mk == null) {
      return null;
    }
    final identity = await _identityFromSeeds(encSeed, signSeed);
    return SyncSession(
      identity: identity,
      masterKey: SecretKey(CryptoService.base32Decode(mk)),
      accountId: accountId,
      serverDeviceId: serverDeviceId,
      token: token,
    );
  }

  Future<DeviceIdentity> _identityFromSeeds(String encSeed, String signSeed) async {
    final enc = await X25519().newKeyPairFromSeed(CryptoService.base32Decode(encSeed));
    final sign = await Ed25519().newKeyPairFromSeed(CryptoService.base32Decode(signSeed));
    return DeviceIdentity(
      deviceId: await _secrets.read('device_id') ?? 'local',
      encryptionKeyPair: enc,
      signingKeyPair: sign,
      encryptionPublicKey: await enc.extractPublicKey(),
      signingPublicKey: await sign.extractPublicKey(),
    );
  }

  Future<void> _run(Future<String> Function() action) async {
    final current = state.value ?? const SyncState();
    state = AsyncData(current.copyWith(busy: true, clearMessage: true));
    try {
      final message = await action();
      final latest = state.value ?? current;
      final repo = ref.read(syncRepoProvider);
      final accountId = await repo.getMeta('account_id');
      state = AsyncData(latest.copyWith(
        busy: false,
        registered: await repo.getMeta('device_token') != null,
        accountId: accountId,
        serverDeviceId: await repo.getMeta('server_device_id'),
        message: message,
        isError: false,
      ));
    } on SyncException catch (e) {
      state = AsyncData(current.copyWith(busy: false, message: e.message, isError: true));
    } catch (e) {
      state = AsyncData(current.copyWith(
          busy: false, message: 'Lỗi đồng bộ: hãy kiểm tra kết nối mạng', isError: true));
    }
  }

  /// Creates a new account on the sync server and returns the recovery key.
  Future<void> register({required String deviceName}) async {
    await _run(() async {
      await _ensureIdentity();
      final encSeed = (await _secrets.read('x25519_seed'))!;
      final signSeed = (await _secrets.read('ed25519_seed'))!;
      final identity = await _identityFromSeeds(encSeed, signSeed);
      final masterKey = CryptoService.randomSecretKey();
      final recoveryKey = CryptoService.generateRecoveryKey();
      await _service().register(
        identity: identity,
        masterKey: masterKey,
        recoveryKey: recoveryKey,
        deviceName: deviceName,
      );
      await _secrets.write('master_key', CryptoService.base32Encode(await masterKey.extractBytes()));
      state = AsyncData((state.value ?? const SyncState())
          .copyWith(createdRecoveryKey: recoveryKey));
      return 'Đã bật đồng bộ. Hãy lưu Mã khôi phục ở nơi an toàn.';
    });
  }

  Future<String?> createLinkCode() async {
    final session = await _loadSession();
    if (session == null) return null;
    try {
      final link = await _service().createLinkCode(session);
      return link.code;
    } catch (e) {
      state = AsyncData((state.value ?? const SyncState())
          .copyWith(message: 'Không tạo được mã liên kết', isError: true));
      return null;
    }
  }

  /// Device A: inspect pending device joined with [code] and complete link.
  Future<bool> completeLink(String code) async {
    final session = await _loadSession();
    if (session == null) return false;
    var ok = false;
    await _run(() async {
      final pending = await _service().inspectLink(session, code);
      if (pending == null) {
        throw const SyncException('Thiết bị mới chưa nhập mã liên kết', code: 'no_pending');
      }
      await _service().completeLink(session, code, pending);
      ok = true;
      return 'Đã cấp khóa cho thiết bị ${pending.deviceName}';
    });
    return ok;
  }

  /// Device B: join with code and poll until the other device completes.
  Future<SyncSession?> joinAndClaim(String code, String deviceName) async {
    await _ensureIdentity();
    final encSeed = (await _secrets.read('x25519_seed'))!;
    final signSeed = (await _secrets.read('ed25519_seed'))!;
    final identity = await _identityFromSeeds(encSeed, signSeed);
    final service = _service();
    await service.joinWithCode(code: code, deviceName: deviceName, identity: identity);
    final current = state.value ?? const SyncState();
    state = AsyncData(current.copyWith(busy: true, message: 'Đang chờ thiết bị kia xác nhận...'));
    for (var i = 0; i < 60; i++) {
      try {
        final session = await service.claimLink(code: code, deviceName: deviceName, identity: identity);
        if (session != null) {
          await _secrets.write(
              'master_key', CryptoService.base32Encode(await session.masterKey.extractBytes()));
          state = AsyncData(current.copyWith(
            busy: false,
            registered: true,
            accountId: session.accountId,
            message: 'Đã liên kết thiết bị. Khóa giải mã chỉ nằm trên thiết bị.',
            isError: false,
          ));
          return session;
        }
      } on SyncException catch (e) {
        state = AsyncData(current.copyWith(busy: false, message: e.message, isError: true));
        return null;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    state = AsyncData(current.copyWith(
      busy: false,
      message: 'Hết thời gian chờ xác nhận liên kết',
      isError: true,
    ));
    return null;
  }

  Future<void> recover({
    required String accountId,
    required String recoveryKey,
    required String deviceName,
  }) async {
    await _run(() async {
      await _ensureIdentity();
      final encSeed = (await _secrets.read('x25519_seed'))!;
      final signSeed = (await _secrets.read('ed25519_seed'))!;
      final identity = await _identityFromSeeds(encSeed, signSeed);
      final session = await _service().recover(
        accountId: accountId.trim(),
        recoveryKey: recoveryKey.trim(),
        deviceName: deviceName,
        identity: identity,
      );
      await _secrets.write('master_key', CryptoService.base32Encode(await session.masterKey.extractBytes()));
      return 'Khôi phục thành công. Nhấn Đồng bộ ngay để tải dữ liệu.';
    });
  }

  Future<void> syncNow() async {
    final session = await _loadSession();
    if (session == null) {
      state = AsyncData((state.value ?? const SyncState())
          .copyWith(message: 'Thiết bị chưa được kết nối đồng bộ', isError: true));
      return;
    }
    await _run(() async {
      final service = _service();
      final push = await service.push(session);
      final pull = await service.pull(session);
      ref.invalidate(eventsProvider);
      ref.invalidate(notesProvider);
      return 'Đã gửi ${push.pushed}, nhận ${pull.pulled} thay đổi'
          '${push.conflicts + pull.conflicts > 0 ? ' (${push.conflicts + pull.conflicts} xung đột đã xử lý)' : ''}';
    });
  }

  Future<void> revokeDevice(String deviceId) async {
    final session = await _loadSession();
    if (session == null) return;
    await _run(() async {
      await _service().revokeDevice(session, deviceId);
      return 'Đã thu hồi thiết bị';
    });
  }

  /// Remove sync keys and metadata from this device only.
  Future<void> unlinkLocally() async {
    for (final k in ['device_id', 'x25519_seed', 'ed25519_seed', 'master_key']) {
      await _secrets.delete(k);
    }
    await ref.read(syncRepoProvider).deleteAllSyncData();
    state = const AsyncData(SyncState());
  }

  void clearRecoveryKeyFromScreen() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(clearRecoveryKey: true));
  }
}

final syncProvider = AsyncNotifierProvider<SyncController, SyncState>(SyncController.new);

// ---------------------------------------------------------------- utilities

/// All personal events resolved to occurrences inside a month.
final monthOccurrencesProvider = Provider.family<List<EventOccurrence>, ({int year, int month})>(
  (ref, ym) {
    final events = ref.watch(eventsProvider).value ?? const <PersonalEvent>[];
    return EventRecurrence.occurrencesInMonth(events, ym.year, ym.month);
  },
);

/// Upcoming occurrences within the next 60 days.
final upcomingOccurrencesProvider = Provider<List<EventOccurrence>>((ref) {
  final events = ref.watch(eventsProvider).value ?? const <PersonalEvent>[];
  final today = SolarDate.fromDateTime(DateTime.now());
  final to = today.addDays(60);
  final list = <EventOccurrence>[];
  for (final e in events) {
    list.addAll(EventRecurrence.occurrencesBetween(e, today, to));
  }
  list.sort((a, b) => a.date.compareTo(b.date));
  return list;
});

/// A selected day used by the calendar tab.
final selectedDateProvider = StateProvider<SolarDate>((ref) => SolarDate.fromDateTime(DateTime.now()));

/// Calendar display mode: month, week, year.
final calendarViewModeProvider = StateProvider<CalendarViewMode>((ref) => CalendarViewMode.month);

enum CalendarViewMode { month, week, year }

