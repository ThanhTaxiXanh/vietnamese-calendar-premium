import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/event_models.dart';

/// Schedules local reminder notifications. All methods are safe to call on
/// platforms where notifications are unavailable (they fail silently and
/// return false) so the rest of the app is never blocked.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _available = false;

  bool get isAvailable => _available;

  Future<bool> init() async {
    if (_initialized) return _available;
    _initialized = true;
    try {
      tzdata.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(android: android, iOS: ios);
      await _plugin.initialize(settings: settings);
      _available = true;
    } catch (e) {
      debugPrint('Notification init unavailable: $e');
      _available = false;
    }
    return _available;
  }

  Future<bool> requestPermissions() async {
    if (!await init()) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final granted = await android.requestNotificationsPermission();
        return granted ?? false;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final granted = await ios.requestPermissions(alert: true, badge: true, sound: true);
        return granted ?? false;
      }
    } catch (e) {
      debugPrint('Notification permission error: $e');
    }
    return false;
  }

  static int notificationIdFor(String eventId, SolarDateKey date) =>
      '${eventId}_${date.year}_${date.month}_${date.day}'.hashCode & 0x7fffffff;

  /// Schedule a reminder for one occurrence. Returns true when scheduled.
  Future<bool> scheduleEventReminder(EventOccurrence occurrence) async {
    if (!await init()) return false;
    final when = EventRecurrence.reminderTime(occurrence);
    if (when.isBefore(DateTime.now())) return false;
    try {
      final scheduled = tz.TZDateTime.from(when, tz.local);
      final event = occurrence.event;
      final body = event.note.isNotEmpty
          ? event.note
          : '${occurrence.date.day}/${occurrence.date.month}/${occurrence.date.year}';
      await _plugin.zonedSchedule(
        id: notificationIdFor(
          event.id,
          SolarDateKey(occurrence.date.year, occurrence.date.month, occurrence.date.day),
        ),
        title: event.title.isEmpty ? 'Nhắc lịch' : event.title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'calendar_reminders',
            'Nhắc lịch',
            channelDescription: 'Nhắc sinh nhật, ngày giỗ, kỷ niệm',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: event.id,
      );
      return true;
    } catch (e) {
      debugPrint('Schedule reminder failed: $e');
      return false;
    }
  }

  Future<void> cancel(int id) async {
    if (!await init()) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {
      // ignore
    }
  }

  Future<void> cancelAll() async {
    if (!await init()) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // ignore
    }
  }
}

class SolarDateKey {
  final int year;
  final int month;
  final int day;
  const SolarDateKey(this.year, this.month, this.day);
}
