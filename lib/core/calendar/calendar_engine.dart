import 'almanac.dart';
import 'astronomy_engine.dart';
import 'lunar_core.dart';
import 'solar_terms.dart';
import 'vietnamese_calendar_rules.dart';

/// Full calendar information for one Gregorian day.
class CalendarDay {
  final SolarDate solar;
  final LunarDate lunar;
  final int jdn;
  final String yearCanChi;
  final String monthCanChi;
  final String dayCanChi;
  final int weekday; // 1 = Monday .. 7 = Sunday
  final SolarTerm solarTerm;
  final TrucInfo truc;
  final List<HoangDaoHour> goodHours;
  final String hyThanDirection;
  final String taiThanDirection;
  final bool isHoangDaoDay;
  final bool isTamNuong;
  final bool isNguyetKy;
  final DayQuality quality;

  const CalendarDay({
    required this.solar,
    required this.lunar,
    required this.jdn,
    required this.yearCanChi,
    required this.monthCanChi,
    required this.dayCanChi,
    required this.weekday,
    required this.solarTerm,
    required this.truc,
    required this.goodHours,
    required this.hyThanDirection,
    required this.taiThanDirection,
    required this.isHoangDaoDay,
    required this.isTamNuong,
    required this.isNguyetKy,
    required this.quality,
  });

  bool get isLunarMonthStart => lunar.day == 1;
  bool get isFullMoon => lunar.day == 15;
}

/// One day cell of the month grid.
class MonthCell {
  final CalendarDay? day;
  final SolarDate? solarDate;
  const MonthCell({this.day, this.solarDate});
  bool get inMonth => day != null;
}

/// Facade over the calendar engine.
///
/// [CalendarEngine.day] works for Gregorian dates from 1800-01-01 to
/// 2199-12-31. Time zone rules: UTC+8 before 1968, UTC+7 from 1968.
class CalendarEngine {
  CalendarEngine._();

  static const int minYear = LunarCalendar.minYear;
  static const int maxYear = LunarCalendar.maxYear;

  static final Map<int, CalendarDay> _dayCache = {};
  static final Map<int, List<SolarTerm>> _termCache = {};

  /// All solar terms of a Gregorian year (cached).
  static List<SolarTerm> termsOfYear(int year) =>
      _termCache.putIfAbsent(year, () => SolarTerms.forYear(year));

  static CalendarDay day(int year, int month, int day) {
    final jdn = AstronomyEngine.julianDayNumber(year, month, day);
    return _dayCache.putIfAbsent(jdn, () => _buildDay(year, month, day, jdn));
  }

  static CalendarDay fromSolarDate(SolarDate date) =>
      day(date.year, date.month, date.day);

  static CalendarDay fromDateTime(DateTime dateTime) =>
      day(dateTime.year, dateTime.month, dateTime.day);

  static CalendarDay _buildDay(int year, int month, int day, int jdn) {
    if (year < minYear || year > maxYear) {
      throw ArgumentError('Năm $year nằm ngoài phạm vi $minYear–$maxYear');
    }
    final solar = SolarDate(year, month, day);
    final lunar = LunarCalendar.fromSolar(year, month, day);
    final dayCan = VietnameseCalendarRules.dayCanIndex(jdn);
    final dayChi = VietnameseCalendarRules.dayChiIndex(jdn);
    final truc = Almanac.trucFor(lunar.month, dayChi);
    final term = SolarTerms.termForDate(year, month, day);
    // DateTime.weekday: Monday = 1 .. Sunday = 7
    final weekday = solar.toDateTime().weekday;
    return CalendarDay(
      solar: solar,
      lunar: lunar,
      jdn: jdn,
      yearCanChi: VietnameseCalendarRules.yearCanChi(lunar.year),
      monthCanChi: VietnameseCalendarRules.monthCanChi(lunar.year, lunar.month),
      dayCanChi: VietnameseCalendarRules.dayCanChi(jdn),
      weekday: weekday,
      solarTerm: term,
      truc: truc,
      goodHours: Almanac.hoangDaoHours(dayChi),
      hyThanDirection: Almanac.hyThanDirection(dayCan),
      taiThanDirection: Almanac.taiThanDirection(dayCan),
      isHoangDaoDay: Almanac.isHoangDaoDay(lunar.month, dayChi),
      isTamNuong: Almanac.isTamNuong(lunar.day),
      isNguyetKy: Almanac.isNguyetKy(lunar.day),
      quality: Almanac.dayQuality(
        lunarMonth: lunar.month,
        lunarDay: lunar.day,
        dayChiIndex: dayChi,
        trucIndex: truc.index,
      ),
    );
  }

  /// Month grid (weeks starting on Monday) for a Gregorian month.
  static List<List<MonthCell>> monthGrid(int year, int month) {
    final first = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final leading = first.weekday - 1; // Monday = 0
    final cells = <MonthCell>[];
    for (var i = 0; i < leading; i++) {
      cells.add(const MonthCell());
    }
    for (var d = 1; d <= daysInMonth; d++) {
      final inRange = year >= minYear && year <= maxYear;
      cells.add(MonthCell(
        day: inRange ? day(year, month, d) : null,
        solarDate: SolarDate(year, month, d),
      ));
    }
    while (cells.length % 7 != 0) {
      cells.add(const MonthCell());
    }
    return [
      for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7),
    ];
  }

  /// The 7 days of the week (Monday..Sunday) that contains [date].
  static List<CalendarDay> weekOf(SolarDate date) {
    final monday = date.addDays(-(date.toDateTime().weekday - 1));
    return [for (var i = 0; i < 7; i++) fromSolarDate(monday.addDays(i))];
  }

  /// All months (with leap month) of a lunar year.
  static List<LunarMonthInfo> lunarMonthsOfYear(int lunarYear) =>
      LunarCalendar.monthsInYear(lunarYear);

  /// Lunar date -> Gregorian date.
  static SolarDate lunarToSolar({
    required int year,
    required int month,
    required int day,
    bool isLeapMonth = false,
  }) =>
      LunarCalendar.toSolar(
        year: year,
        month: month,
        day: day,
        isLeapMonth: isLeapMonth,
      );

  /// Gregorian date -> lunar date.
  static LunarDate solarToLunar(int year, int month, int day) =>
      LunarCalendar.fromSolar(year, month, day);
}
