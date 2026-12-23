import 'astronomy_engine.dart';
import 'vietnamese_calendar_rules.dart';

/// A Gregorian calendar date (no time zone attached).
class SolarDate implements Comparable<SolarDate> {
  final int year;
  final int month;
  final int day;
  const SolarDate(this.year, this.month, this.day);

  factory SolarDate.fromDateTime(DateTime d) => SolarDate(d.year, d.month, d.day);
  factory SolarDate.fromJdn(int jdn) {
    final g = AstronomyEngine.gregorianFromJulianDay(jdn.toDouble());
    return SolarDate(g.year, g.month, g.day);
  }

  int get jdn => AstronomyEngine.julianDayNumber(year, month, day);
  DateTime toDateTime() => DateTime(year, month, day);
  SolarDate addDays(int days) => SolarDate.fromJdn(jdn + days);

  String get iso =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  @override
  int compareTo(SolarDate other) => jdn.compareTo(other.jdn);
  @override
  bool operator ==(Object other) =>
      other is SolarDate && other.year == year && other.month == month && other.day == day;
  @override
  int get hashCode => Object.hash(year, month, day);
  @override
  String toString() => iso;
}

/// A date in the Vietnamese lunar calendar.
class LunarDate implements Comparable<LunarDate> {
  final int year;
  final int month;
  final int day;
  final bool isLeapMonth;
  const LunarDate({
    required this.year,
    required this.month,
    required this.day,
    this.isLeapMonth = false,
  });

  String get canChiYear => VietnameseCalendarRules.yearCanChi(year);

  int get jdn => LunarCalendar.toSolar(
        year: year,
        month: month,
        day: day,
        isLeapMonth: isLeapMonth,
      ).jdn;

  @override
  int compareTo(LunarDate other) => jdn.compareTo(other.jdn);

  @override
  bool operator ==(Object other) =>
      other is LunarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day &&
      other.isLeapMonth == isLeapMonth;

  @override
  int get hashCode => Object.hash(year, month, day, isLeapMonth);

  @override
  String toString() =>
      '$day/$month${isLeapMonth ? ' nhuận' : ''}/$year';
}

/// One month in the Vietnamese lunar calendar.
class LunarMonthInfo {
  final int startDay;
  final int endDay; // exclusive
  final int year;
  final int month;
  final bool isLeap;

  const LunarMonthInfo({
    required this.startDay,
    required this.endDay,
    required this.year,
    required this.month,
    required this.isLeap,
  });

  int get days => endDay - startDay;
  SolarDate get firstDay => SolarDate.fromJdn(startDay);
  SolarDate get lastDay => SolarDate.fromJdn(endDay - 1);
}

/// Vietnamese lunar calendar from 1800 to 2199.
///
/// Rules:
/// - New moons and solar terms are computed astronomically (Meeus).
/// - The time zone used for the calendar follows Vietnamese history:
///   UTC+8 before 1968, UTC+7 from 1968 (see [VietnameseCalendarRules]).
/// - Month 11 is the lunar month that contains the December solstice.
/// - A leap month is the first month without a principal solar term
///   (中气, solar longitude multiple of 30 degrees) in a 13-month year.
class LunarCalendar {
  LunarCalendar._();

  static const int minYear = 1800;
  static const int maxYear = 2199;
  /// Julian Ephemeris Day of new moon k = 0 (2000 January 6).
  static const double _jdNewMoonEpoch = 2451550.09766;
  static const double _meanSynodicMonth = AstronomyEngine.meanSynodicMonth;

  /// Instant (UT) when UTC+7 took effect for the Vietnamese calendar:
  /// 1 January 1968 00:00 UTC+7.
  static final double _tzChangeJdUt =
      AstronomyEngine.julianDayFromUtc(1968, 1, 1) - 7 / 24.0;

  static final Map<int, List<LunarMonthInfo>> _yearCache = {};

  /// UTC offset (hours) in effect at a given instant (JD in UT).
  static int timezoneOffsetForJdUt(double jdUt) =>
      jdUt >= _tzChangeJdUt ? 7 : 8;

  /// Local calendar day number of an instant (JD in UT).
  static int localDayFromJdUt(double jdUt) =>
      (jdUt + timezoneOffsetForJdUt(jdUt) / 24.0 + 0.5).floor();

  /// Local wall-clock DateTime of an instant (JD in UT). The returned
  /// DateTime is in UTC mode but its fields hold the local Vietnamese time.
  static DateTime localDateTimeFromJdUt(double jdUt) {
    final tz = timezoneOffsetForJdUt(jdUt);
    final base = DateTime.utc(2000, 1, 1, 12);
    final micros = ((jdUt + tz / 24.0 - 2451545.0) * 86400 * 1000000).round();
    return base.add(Duration(microseconds: micros));
  }

  /// Local calendar day of the new moon of lunation [k].
  static int newMoonLocalDay(int k) =>
      localDayFromJdUt(AstronomyEngine.newMoonJdUt(k));

  /// Local calendar day of a solar term (sun longitude in degrees).
  static int solarTermLocalDay(int year, double longitude) =>
      localDayFromJdUt(AstronomyEngine.solarTermJdUt(year, longitude));

  /// The new-moon day that starts the lunar month containing the
  /// December solstice of [gregorianYear] (month 11).
  static int month11StartDay(int gregorianYear) {
    final wsDay = solarTermLocalDay(gregorianYear, 270.0);
    final k0 = ((wsDay - _jdNewMoonEpoch) / _meanSynodicMonth).floor();
    for (var k = k0 + 2; k >= k0 - 2; k--) {
      final d = newMoonLocalDay(k);
      if (d <= wsDay) return d;
    }
    throw StateError('Could not locate month 11 for $gregorianYear');
  }

  static int? _lunationOfDay(int day) {
    final k0 = ((day - _jdNewMoonEpoch) / _meanSynodicMonth).round();
    for (var k = k0 - 2; k <= k0 + 2; k++) {
      if (newMoonLocalDay(k) == day) return k;
    }
    return null;
  }

  /// All lunar months of a lunar year, in order. The first entry is month
  /// 11 of the previous lunar year; the last entry is month 11 of the
  /// previous Gregorian year.
  static List<LunarMonthInfo> monthsOfLunarYear(int lunarYear) =>
      _yearCache.putIfAbsent(lunarYear, () => _buildMonths(lunarYear));

  static List<LunarMonthInfo> _buildMonths(int lunarYear) {
    final firstStart = month11StartDay(lunarYear - 1);
    final yearEndStart = month11StartDay(lunarYear);
    final kStart = _lunationOfDay(firstStart) ??
        ((firstStart - _jdNewMoonEpoch) / _meanSynodicMonth).round();
    final starts = <int>[firstStart];
    var k = kStart + 1;
    while (true) {
      final d = newMoonLocalDay(k);
      starts.add(d);
      if (d >= yearEndStart) break;
      k++;
    }
    final monthCount = starts.length - 1;

    final principalDays = <int>{};
    for (var y = lunarYear - 1; y <= lunarYear + 1; y++) {
      for (var lon = 0; lon < 360; lon += 30) {
        principalDays.add(solarTermLocalDay(y, lon.toDouble()));
      }
    }

    // A leap month exists only in a 13-month cycle (between two month 11).
    final hasLeapMonth = monthCount == 13;
    final result = <LunarMonthInfo>[];
    var month = 11;
    var leap = false;
    var leapAssigned = false;
    for (var i = 0; i < monthCount; i++) {
      final start = starts[i];
      final end = starts[i + 1];
      final hasPrincipal = principalDays.any((d) => d >= start && d < end);
      if (i == 0) {
        month = 11;
        leap = false;
      } else if (hasLeapMonth && !hasPrincipal && !leapAssigned) {
        leap = true;
        leapAssigned = true;
      } else {
        month = month % 12 + 1;
        leap = false;
      }
      // Months 11 and 12 in this cycle belong to the previous lunar year;
      // months 1..10 belong to [lunarYear].
      result.add(LunarMonthInfo(
        startDay: start,
        endDay: end,
        year: month >= 11 ? lunarYear - 1 : lunarYear,
        month: month,
        isLeap: leap,
      ));
    }
    return result;
  }

  static void _checkYear(int year) {
    if (year < minYear || year > maxYear) {
      throw ArgumentError('Năm $year nằm ngoài phạm vi $minYear–$maxYear');
    }
  }

  static void _checkLunarYear(int lunarYear) {
    // 1800-01-01 is still in lunar year 1799 and 2199-12-31 is still in
    // lunar month 11 of 2199 (which closes in January 2200).
    if (lunarYear < minYear - 1 || lunarYear > maxYear + 1) {
      throw ArgumentError('Năm âm lịch $lunarYear nằm ngoài phạm vi');
    }
  }

  /// All months that carry the year label [lunarYear], including month 11
  /// and 12 that are stored at the start of the next cycle.
  static List<LunarMonthInfo> _monthsLabeled(int lunarYear) => [
        ...monthsOfLunarYear(lunarYear).where((m) => m.year == lunarYear),
        ...monthsOfLunarYear(lunarYear + 1).where((m) => m.year == lunarYear),
      ];

  /// Convert a Gregorian date to the Vietnamese lunar date.
  static LunarDate fromSolar(int year, int month, int day) {
    _checkYear(year);
    final jdn = AstronomyEngine.julianDayNumber(year, month, day);
    for (final y in [year - 1, year, year + 1]) {
      for (final m in monthsOfLunarYear(y)) {
        if (jdn >= m.startDay && jdn < m.endDay) {
          return LunarDate(
            year: m.year,
            month: m.month,
            day: jdn - m.startDay + 1,
            isLeapMonth: m.isLeap,
          );
        }
      }
    }
    throw StateError('No lunar month found for $year-$month-$day');
  }

  /// Convert a Vietnamese lunar date to the Gregorian date.
  static SolarDate toSolar({
    required int year,
    required int month,
    required int day,
    bool isLeapMonth = false,
  }) {
    _checkLunarYear(year);
    if (month < 1 || month > 12) {
      throw ArgumentError('Tháng âm lịch phải từ 1 đến 12');
    }
    final matches = _monthsLabeled(year)
        .where((m) => m.month == month && m.isLeap == isLeapMonth)
        .toList();
    if (matches.isEmpty) {
      throw ArgumentError(
          'Tháng $month${isLeapMonth ? ' nhuận' : ''} không tồn tại trong năm $year');
    }
    final m = matches.first;
    if (day < 1 || day > m.days) {
      throw ArgumentError('Ngày $day không hợp lệ cho tháng ${m.month} năm $year');
    }
    return SolarDate.fromJdn(m.startDay + day - 1);
  }

  /// The leap month of a lunar year, or 0 if the year has no leap month.
  static int leapMonthInYear(int lunarYear) {
    for (final m in _monthsLabeled(lunarYear)) {
      if (m.isLeap) return m.month;
    }
    return 0;
  }

  /// Number of days (29 or 30) of a lunar month.
  static int daysInMonth({
    required int year,
    required int month,
    bool isLeapMonth = false,
  }) {
    for (final m in _monthsLabeled(year)) {
      if (m.month == month && m.isLeap == isLeapMonth) {
        return m.days;
      }
    }
    throw ArgumentError(
        'Tháng $month${isLeapMonth ? ' nhuận' : ''} không tồn tại trong năm $year');
  }

  /// First and last Gregorian day of a lunar month.
  static ({SolarDate first, SolarDate last}) monthRange({
    required int year,
    required int month,
    bool isLeapMonth = false,
  }) {
    for (final m in _monthsLabeled(year)) {
      if (m.month == month && m.isLeap == isLeapMonth) {
        return (first: m.firstDay, last: m.lastDay);
      }
    }
    throw ArgumentError(
        'Tháng $month${isLeapMonth ? ' nhuận' : ''} không tồn tại trong năm $year');
  }

  /// Gregorian date of the first day of a lunar month.
  static SolarDate lunarMonthStart({
    required int year,
    required int month,
    bool isLeapMonth = false,
  }) =>
      monthRange(year: year, month: month, isLeapMonth: isLeapMonth).first;

  /// All lunar months that belong to a lunar year, in calendar order.
  static List<LunarMonthInfo> monthsInYear(int lunarYear) =>
      _monthsLabeled(lunarYear);
}
