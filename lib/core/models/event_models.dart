import '../calendar/lunar_core.dart';

/// Category of a personal event.
enum EventCategory { birthday, deathAnniversary, anniversary, holiday, other }

extension EventCategoryLabel on EventCategory {
  String get label {
    switch (this) {
      case EventCategory.birthday:
        return 'Sinh nhật';
      case EventCategory.deathAnniversary:
        return 'Ngày giỗ';
      case EventCategory.anniversary:
        return 'Kỷ niệm';
      case EventCategory.holiday:
        return 'Ngày lễ';
      case EventCategory.other:
        return 'Khác';
    }
  }

  static EventCategory fromName(String? name) => EventCategory.values.firstWhere(
      (e) => e.name == name,
      orElse: () => EventCategory.other);
}

enum CalendarSystem { solar, lunar }

extension CalendarSystemLabel on CalendarSystem {
  String get label => this == CalendarSystem.solar ? 'Dương lịch' : 'Âm lịch';
  static CalendarSystem fromName(String? name) =>
      name == 'lunar' ? CalendarSystem.lunar : CalendarSystem.solar;
}

/// A personal event / reminder stored in SQLite.
class PersonalEvent {
  final String id;
  final String title;
  final String note;
  final EventCategory category;
  final CalendarSystem system;
  final int year;
  final int month;
  final int day;
  final bool isLeapMonth;
  final bool repeatAnnually;
  final int reminderMinutes;

  /// True when a reminder notification is scheduled for this event.
  final bool reminderEnabled;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Version used for sync conflict resolution (higher wins).
  final int version;

  const PersonalEvent({
    required this.id,
    required this.title,
    this.note = '',
    this.category = EventCategory.other,
    this.system = CalendarSystem.solar,
    required this.year,
    required this.month,
    required this.day,
    this.isLeapMonth = false,
    this.repeatAnnually = true,
    this.reminderMinutes = 0,
    this.reminderEnabled = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.version = 1,
  });

  bool get isDeleted => deletedAt != null;

  PersonalEvent copyWith({
    String? title,
    String? note,
    EventCategory? category,
    CalendarSystem? system,
    int? year,
    int? month,
    int? day,
    bool? isLeapMonth,
    bool? repeatAnnually,
    int? reminderMinutes,
    bool? reminderEnabled,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    int? version,
  }) {
    return PersonalEvent(
      id: id,
      title: title ?? this.title,
      note: note ?? this.note,
      category: category ?? this.category,
      system: system ?? this.system,
      year: year ?? this.year,
      month: month ?? this.month,
      day: day ?? this.day,
      isLeapMonth: isLeapMonth ?? this.isLeapMonth,
      repeatAnnually: repeatAnnually ?? this.repeatAnnually,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      version: version ?? this.version,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'note': note,
        'category': category.name,
        'system': system.name,
        'year': year,
        'month': month,
        'day': day,
        'is_leap_month': isLeapMonth ? 1 : 0,
        'repeat_annually': repeatAnnually ? 1 : 0,
        'reminder_minutes': reminderMinutes,
        'reminder_enabled': reminderEnabled ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'deleted_at': deletedAt?.millisecondsSinceEpoch,
        'version': version,
      };

  factory PersonalEvent.fromMap(Map<String, dynamic> map) => PersonalEvent(
        id: map['id'] as String,
        title: map['title'] as String? ?? '',
        note: map['note'] as String? ?? '',
        category: EventCategoryLabel.fromName(map['category'] as String?),
        system: CalendarSystemLabel.fromName(map['system'] as String?),
        year: map['year'] as int? ?? 0,
        month: map['month'] as int? ?? 1,
        day: map['day'] as int? ?? 1,
        isLeapMonth: (map['is_leap_month'] as int? ?? 0) == 1,
        repeatAnnually: (map['repeat_annually'] as int? ?? 1) == 1,
        reminderMinutes: map['reminder_minutes'] as int? ?? 0,
        reminderEnabled: (map['reminder_enabled'] as int? ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            map['created_at'] as int? ?? 0),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
            map['updated_at'] as int? ?? 0),
        deletedAt: map['deleted_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(map['deleted_at'] as int),
        version: map['version'] as int? ?? 1,
      );

  Map<String, dynamic> toJson() => toMap();
  factory PersonalEvent.fromJson(Map<String, dynamic> json) =>
      PersonalEvent.fromMap(json);
}

/// Result of resolving an event to a Gregorian date.
class EventOccurrence {
  final PersonalEvent event;
  final SolarDate date;
  final bool fallbackUsed;
  final String? fallbackNote;

  const EventOccurrence({
    required this.event,
    required this.date,
    this.fallbackUsed = false,
    this.fallbackNote,
  });

  DateTime get dateTime => date.toDateTime();
}

/// Recurrence rules for personal events.
///
/// Lunar events follow the Vietnamese lunar calendar:
/// - A regular lunar month always resolves to the regular month, even when
///   the target year has a leap month with the same number.
/// - A leap-month event resolves to the leap month when the target year has
///   that leap month; otherwise it falls back to the regular month and the
///   occurrence is marked as a fallback.
/// - Day 30 in a 29-day month falls back to the last day of the month.
/// - Solar 29/02 falls back to 28/02 in non-leap years.
class EventRecurrence {
  EventRecurrence._();

  /// The Gregorian date of [event] in a given year (for repeating events) or
  /// the original date (for non-repeating events).
  static EventOccurrence resolveInYear(PersonalEvent event, int targetYear) {
    if (event.system == CalendarSystem.solar) {
      if (!event.repeatAnnually) {
        return EventOccurrence(
          event: event,
          date: SolarDate(event.year, event.month, event.day),
        );
      }
      var day = event.day;
      var fallback = false;
      String? note;
      if (event.month == 2 && day == 29) {
        final isLeap = DateTime(targetYear, 2, 29).month == 2;
        if (!isLeap) {
          day = 28;
          fallback = true;
          note = 'Năm không nhuận: tạm dùng ngày 28/02';
        }
      }
      return EventOccurrence(
        event: event,
        date: SolarDate(targetYear, event.month, day),
        fallbackUsed: fallback,
        fallbackNote: note,
      );
    }

    // Lunar event.
    final lunarYear = event.repeatAnnually ? targetYear : event.year;
    var leap = event.isLeapMonth;
    var fallback = false;
    String? note;
    if (event.repeatAnnually) {
      final leapMonth = LunarCalendar.leapMonthInYear(lunarYear);
      if (event.isLeapMonth && leapMonth != event.month) {
        leap = false;
        fallback = true;
        note = 'Năm $lunarYear không có tháng ${event.month} nhuận: dùng tháng thường';
      } else if (!event.isLeapMonth) {
        leap = false;
      }
    } else {
      leap = event.isLeapMonth;
    }

    var day = event.day;
    final days = LunarCalendar.daysInMonth(
      year: lunarYear,
      month: event.month,
      isLeapMonth: leap,
    );
    if (day > days) {
      day = days;
      fallback = true;
      note ??= 'Tháng ${event.month} chỉ có $days ngày: dùng ngày cuối tháng';
    }
    final solar = LunarCalendar.toSolar(
      year: lunarYear,
      month: event.month,
      day: day,
      isLeapMonth: leap,
    );
    return EventOccurrence(
      event: event,
      date: solar,
      fallbackUsed: fallback,
      fallbackNote: note,
    );
  }

  /// All occurrences of [event] in an inclusive Gregorian date range.
  static List<EventOccurrence> occurrencesBetween(
    PersonalEvent event,
    SolarDate from,
    SolarDate to,
  ) {
    if (event.isDeleted) return const [];
    final result = <EventOccurrence>[];
    if (!event.repeatAnnually) {
      final occ = resolveInYear(event, event.year);
      if (occ.date.compareTo(from) >= 0 && occ.date.compareTo(to) <= 0) {
        result.add(occ);
      }
      return result;
    }
    if (event.system == CalendarSystem.solar) {
      for (var y = from.year; y <= to.year; y++) {
        final occ = resolveInYear(event, y);
        if (occ.date.compareTo(from) >= 0 && occ.date.compareTo(to) <= 0) {
          result.add(occ);
        }
      }
    } else {
      // Lunar year Y occurrences can start in Gregorian year Y-1 and end in Y+1.
      final fromLunarYear = LunarCalendar.fromSolar(from.year, from.month, from.day).year - 1;
      final toLunarYear = LunarCalendar.fromSolar(to.year, to.month, to.day).year + 1;
      for (var ly = fromLunarYear; ly <= toLunarYear; ly++) {
        try {
          final occ = resolveInYear(event, ly);
          if (occ.date.compareTo(from) >= 0 && occ.date.compareTo(to) <= 0) {
            result.add(occ);
          }
        } on ArgumentError {
          // Target year outside the supported range.
        }
      }
    }
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  /// The next occurrence on or after [from], searching up to [maxYears].
  static EventOccurrence? nextOccurrence(
    PersonalEvent event,
    SolarDate from, {
    int maxYears = 3,
  }) {
    final to = from.addDays(maxYears * 366);
    final list = occurrencesBetween(event, from, to);
    return list.isEmpty ? null : list.first;
  }

  /// Occurrences in the Gregorian month that contains [monthStart].
  static List<EventOccurrence> occurrencesInMonth(
    List<PersonalEvent> events,
    int year,
    int month,
  ) {
    final from = SolarDate(year, month, 1);
    final lastDay = DateTime(year, month + 1, 0).day;
    final to = SolarDate(year, month, lastDay);
    final result = <EventOccurrence>[];
    for (final e in events) {
      result.addAll(occurrencesBetween(e, from, to));
    }
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  /// Reminder time for an occurrence.
  static DateTime reminderTime(EventOccurrence occurrence) {
    final dt = occurrence.dateTime;
    // Default reminder time is 08:00 local on the occurrence day.
    final base = DateTime(dt.year, dt.month, dt.day, 8);
    return base.subtract(Duration(minutes: occurrence.event.reminderMinutes));
  }
}
