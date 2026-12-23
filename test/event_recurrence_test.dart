import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/core/calendar/calendar_engine.dart';
import 'package:vietnamese_calendar_premium/core/calendar/lunar_core.dart';
import 'package:vietnamese_calendar_premium/core/festivals/festivals.dart';
import 'package:vietnamese_calendar_premium/core/models/event_models.dart';

PersonalEvent _event({
  String id = 'e1',
  CalendarSystem system = CalendarSystem.solar,
  int year = 2000,
  required int month,
  required int day,
  bool leap = false,
  bool repeat = true,
  bool reminder = false,
  int reminderMinutes = 0,
}) {
  final now = DateTime(2024, 1, 1);
  return PersonalEvent(
    id: id,
    title: 'Test',
    system: system,
    year: year,
    month: month,
    day: day,
    isLeapMonth: leap,
    repeatAnnually: repeat,
    reminderEnabled: reminder,
    reminderMinutes: reminderMinutes,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('Sự kiện dương lịch', () {
    test('Lặp lại hằng năm', () {
      final e = _event(month: 9, day: 2, year: 1990);
      final occ = EventRecurrence.occurrencesBetween(e, const SolarDate(2024, 1, 1), const SolarDate(2026, 12, 31));
      expect(occ.map((o) => o.date.iso).toList(), ['2024-09-02', '2025-09-02', '2026-09-02']);
      expect(occ.every((o) => !o.fallbackUsed), true);
    });

    test('Không lặp lại chỉ có một lần', () {
      final e = _event(month: 5, day: 1, year: 2024, repeat: false);
      final occ = EventRecurrence.occurrencesBetween(e, const SolarDate(2020, 1, 1), const SolarDate(2030, 12, 31));
      expect(occ.length, 1);
      expect(occ.first.date.iso, '2024-05-01');
    });

    test('29/02 trong năm không nhuận dùng ngày 28/02 và có ghi chú', () {
      final e = _event(month: 2, day: 29, year: 2000);
      final occ = EventRecurrence.occurrencesBetween(e, const SolarDate(2025, 1, 1), const SolarDate(2026, 12, 31));
      expect(occ.map((o) => o.date.iso).toList(), ['2025-02-28', '2026-02-28']);
      expect(occ.first.fallbackUsed, true);
      expect(occ.first.fallbackNote, contains('28/02'));
      final leapYear = EventRecurrence.resolveInYear(e, 2028);
      expect(leapYear.date.iso, '2028-02-29');
      expect(leapYear.fallbackUsed, false);
    });
  });

  group('Sự kiện âm lịch', () {
    test('Rằm tháng Tám lặp lại hằng năm', () {
      final e = _event(system: CalendarSystem.lunar, year: 2023, month: 8, day: 15);
      final occ2024 = EventRecurrence.resolveInYear(e, 2024);
      expect(occ2024.date.iso, LunarCalendar.toSolar(year: 2024, month: 8, day: 15).iso);
      expect(occ2024.date.iso, '2024-09-17');
      expect(occ2024.fallbackUsed, false);
      final occ2025 = EventRecurrence.resolveInYear(e, 2025);
      expect(occ2025.date.iso, '2025-10-06');
    });

    test('Ngày giỗ 10/3 âm lịch (Giỗ Tổ) năm 2024 và 2025', () {
      final e = _event(system: CalendarSystem.lunar, year: 2010, month: 3, day: 10);
      expect(EventRecurrence.resolveInYear(e, 2024).date.iso, '2024-04-18');
      expect(EventRecurrence.resolveInYear(e, 2025).date.iso, '2025-04-07');
    });

    test('Sự kiện tháng thường không bị nhân đôi trong năm có tháng nhuận', () {
      // Năm 2028 nhuận tháng 5. Sự kiện 15/5 âm lịch chỉ diễn ra ở tháng 5
      // thường, không diễn ra thêm ở tháng 5 nhuận.
      expect(LunarCalendar.leapMonthInYear(2028), 5);
      final e = _event(system: CalendarSystem.lunar, year: 2020, month: 5, day: 15);
      final occ = EventRecurrence.occurrencesBetween(
        e,
        const SolarDate(2028, 1, 1),
        const SolarDate(2028, 12, 31),
      );
      expect(occ.length, 1);
      expect(occ.first.date, LunarCalendar.toSolar(year: 2028, month: 5, day: 15));
      final leapDate = LunarCalendar.toSolar(year: 2028, month: 5, day: 15, isLeapMonth: true);
      expect(occ.first.date, isNot(leapDate));
      expect(occ.first.fallbackUsed, false);
    });

    test('Sự kiện tháng nhuận dùng tháng thường khi năm không có tháng nhuận đó', () {
      // Sự kiện 15/6 nhuận (năm 2025 nhuận tháng 6).
      final e = _event(system: CalendarSystem.lunar, year: 2025, month: 6, day: 15, leap: true);
      final occ2025 = EventRecurrence.resolveInYear(e, 2025);
      expect(occ2025.date, LunarCalendar.toSolar(year: 2025, month: 6, day: 15, isLeapMonth: true));
      expect(occ2025.fallbackUsed, false);
      final occ2026 = EventRecurrence.resolveInYear(e, 2026);
      expect(occ2026.date, LunarCalendar.toSolar(year: 2026, month: 6, day: 15));
      expect(occ2026.fallbackUsed, true);
      expect(occ2026.fallbackNote, contains('nhuận'));
    });

    test('Ngày 30 rơi vào tháng 29 ngày dùng ngày cuối tháng', () {
      // Tìm một tháng 29 ngày trong năm 2024.
      int? shortMonth;
      for (var m = 1; m <= 12; m++) {
        if (LunarCalendar.daysInMonth(year: 2024, month: m) == 29) {
          shortMonth = m;
          break;
        }
      }
      expect(shortMonth, isNotNull);
      final e = _event(system: CalendarSystem.lunar, year: 2020, month: shortMonth!, day: 30);
      final occ = EventRecurrence.resolveInYear(e, 2024);
      expect(occ.fallbackUsed, true);
      expect(occ.date, LunarCalendar.toSolar(year: 2024, month: shortMonth, day: 29));
    });

    test('Sự kiện âm lịch tháng 12 rơi sang năm dương lịch kế tiếp', () {
      final e = _event(system: CalendarSystem.lunar, year: 2020, month: 12, day: 20);
      final occ = EventRecurrence.occurrencesBetween(
        e,
        const SolarDate(2025, 1, 1),
        const SolarDate(2025, 3, 1),
      );
      expect(occ.length, 1);
      expect(occ.first.date.iso, LunarCalendar.toSolar(year: 2024, month: 12, day: 20).iso);
      expect(occ.first.date.year, 2025);
    });

    test('Nhắc trước tính từ 08:00 ngày diễn ra', () {
      final e = _event(month: 9, day: 2, year: 1990, reminder: true, reminderMinutes: 1440);
      final occ = EventRecurrence.resolveInYear(e, 2025);
      final reminder = EventRecurrence.reminderTime(occ);
      expect(reminder, DateTime(2025, 9, 1, 8));
    });
  });

  group('Lễ hội và ngày lễ', () {
    test('Phân biệt ngày nghỉ chính thức và lễ truyền thống', () {
      final day = CalendarEngine.day(2024, 9, 2);
      final names = Festivals.onDay(day);
      final public = names.where((f) => f.festival.isPublicHoliday).map((f) => f.festival.name).toList();
      expect(public, contains('Quốc khánh'));
      // Trung thu 2024 (17/9) không phải ngày nghỉ chính thức.
      final trungThu = Festivals.onDay(CalendarEngine.day(2024, 9, 17));
      expect(trungThu.any((f) => f.festival.id == 'trung_thu'), true);
      expect(trungThu.every((f) => !f.festival.isPublicHoliday), true);
    });

    test('Giỗ Tổ Hùng Vương là ngày nghỉ chính thức theo âm lịch', () {
      final day = CalendarEngine.fromSolarDate(LunarCalendar.toSolar(year: 2024, month: 3, day: 10));
      final occ = Festivals.onDay(day);
      expect(occ.any((f) => f.festival.id == 'hung_kings' && f.festival.isPublicHoliday), true);
    });

    test('Giao thừa rơi vào ngày cuối năm âm lịch (29 hoặc 30 tháng Chạp)', () {
      // Năm 2025: 29 Tết là 28/01/2025 (tháng Chạp thiếu ngày).
      final occ28 = Festivals.onDay(CalendarEngine.day(2025, 1, 28));
      expect(occ28.any((f) => f.festival.id == 'giao_thua'), true);
      final occ29 = Festivals.onDay(CalendarEngine.day(2025, 1, 29));
      expect(occ29.any((f) => f.festival.id == 'giao_thua'), false);
      expect(occ29.any((f) => f.festival.id == 'tet'), true);
    });

    test('Ngày nghỉ chính thức trong năm 2024', () {
      final holidays = Festivals.publicHolidaysInYear(2024);
      final ids = holidays.map((h) => h.festival.id).toList();
      expect(ids, containsAll(['new_year', 'tet', 'hung_kings', 'reunification_day', 'labor_day', 'national_day']));
      final tet = holidays.firstWhere((h) => h.festival.id == 'tet');
      expect(tet.date.iso, '2024-02-10');
      final hung = holidays.firstWhere((h) => h.festival.id == 'hung_kings');
      expect(hung.date.iso, '2024-04-18');
    });
  });
}
