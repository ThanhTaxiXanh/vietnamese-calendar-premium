import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/core/calendar/almanac.dart';
import 'package:vietnamese_calendar_premium/core/calendar/astronomy_engine.dart';
import 'package:vietnamese_calendar_premium/core/calendar/calendar_engine.dart';
import 'package:vietnamese_calendar_premium/core/calendar/lunar_core.dart';
import 'package:vietnamese_calendar_premium/core/calendar/solar_terms.dart';
import 'package:vietnamese_calendar_premium/core/calendar/vietnamese_calendar_rules.dart';

void main() {
  group('Lịch âm — Tết Nguyên Đán (mùng 1 tháng 1)', () {
    // Vietnamese Tết (UTC+7) differs from Chinese New Year (UTC+8) in
    // 1968, 1969, 1985, 2007, 2030 and 2053.
    const tet = <int, String>{
      1968: '1968-01-29',
      1969: '1969-02-16',
      1985: '1985-01-21',
      2007: '2007-02-17',
      2020: '2020-01-25',
      2021: '2021-02-12',
      2022: '2022-02-01',
      2023: '2023-01-22',
      2024: '2024-02-10',
      2025: '2025-01-29',
      2026: '2026-02-17',
      2027: '2027-02-06',
      2028: '2028-01-26',
      2029: '2029-02-13',
      2030: '2030-02-02',
      2031: '2031-01-23',
      2032: '2032-02-11',
      2033: '2033-01-31',
      2034: '2034-02-19',
      2035: '2035-02-08',
      2036: '2036-01-28',
      2037: '2037-02-15',
      2038: '2038-02-04',
      2039: '2039-01-24',
      2040: '2040-02-12',
      2053: '2053-02-18',
    };
    tet.forEach((year, expectedIso) {
      test('Tết $year là $expectedIso', () {
        final solar = LunarCalendar.toSolar(year: year, month: 1, day: 1);
        expect(solar.iso, expectedIso);
        final lunar = LunarCalendar.fromSolar(solar.year, solar.month, solar.day);
        expect(lunar.year, year);
        expect(lunar.month, 1);
        expect(lunar.day, 1);
        expect(lunar.isLeapMonth, false);
      });
    });
  });

  group('Tháng nhuận', () {
    test('Năm 2020 nhuận tháng 4, bắt đầu 23/05/2020', () {
      expect(LunarCalendar.leapMonthInYear(2020), 4);
      final range = LunarCalendar.monthRange(year: 2020, month: 4, isLeapMonth: true);
      expect(range.first.iso, '2020-05-23');
      expect(LunarCalendar.leapMonthInYear(2020), 4);
      final lunar = LunarCalendar.fromSolar(2020, 5, 23);
      expect(lunar.month, 4);
      expect(lunar.isLeapMonth, true);
      expect(lunar.day, 1);
    });

    test('Năm 2023 nhuận tháng 2, bắt đầu 22/03/2023', () {
      expect(LunarCalendar.leapMonthInYear(2023), 2);
      final range = LunarCalendar.monthRange(year: 2023, month: 2, isLeapMonth: true);
      expect(range.first.iso, '2023-03-22');
      expect(LunarCalendar.fromSolar(2023, 3, 22).isLeapMonth, true);
      expect(LunarCalendar.fromSolar(2023, 3, 21).isLeapMonth, false);
      expect(LunarCalendar.fromSolar(2023, 3, 21).month, 2);
      expect(LunarCalendar.fromSolar(2023, 4, 19).day, 29);
      expect(LunarCalendar.fromSolar(2023, 4, 20).month, 3);
    });

    test('Năm 2025 nhuận tháng 6, bắt đầu 25/07/2025', () {
      expect(LunarCalendar.leapMonthInYear(2025), 6);
      final range = LunarCalendar.monthRange(year: 2025, month: 6, isLeapMonth: true);
      expect(range.first.iso, '2025-07-25');
      expect(LunarCalendar.fromSolar(2025, 7, 25).isLeapMonth, true);
      expect(LunarCalendar.fromSolar(2025, 7, 25).month, 6);
    });

    test('Năm 2028 nhuận tháng 5, bắt đầu 23/06/2028', () {
      expect(LunarCalendar.leapMonthInYear(2028), 5);
      final range = LunarCalendar.monthRange(year: 2028, month: 5, isLeapMonth: true);
      expect(range.first.iso, '2028-06-23');
    });

    test('Năm không nhuận trả về 0', () {
      expect(LunarCalendar.leapMonthInYear(2024), 0);
      expect(LunarCalendar.leapMonthInYear(2026), 0);
    });

    test('Năm 1984 không nhuận, năm 1985 nhuận tháng 2', () {
      expect(LunarCalendar.leapMonthInYear(1984), 0);
      expect(LunarCalendar.leapMonthInYear(1985), 2);
      expect(LunarCalendar.monthRange(year: 1985, month: 2, isLeapMonth: true).first.iso,
          '1985-03-21');
    });

    test('Tháng nhuận không tồn tại báo lỗi', () {
      expect(
        () => LunarCalendar.toSolar(year: 2024, month: 5, day: 1, isLeapMonth: true),
        throwsArgumentError,
      );
    });
  });

  group('Chuyển đổi hai chiều và toàn vẹn 1800–2199', () {
    test('Ngày lịch sử ở hai đầu phạm vi', () {
      final first = LunarCalendar.fromSolar(1800, 1, 1);
      expect(first.year, 1799);
      expect(first.month, 12);
      expect(first.day, 7);
      final last = LunarCalendar.fromSolar(2199, 12, 31);
      expect(last.year, 2199);
      expect(last.month, 11);
      expect(
        LunarCalendar.toSolar(
          year: last.year,
          month: last.month,
          day: last.day,
          isLeapMonth: last.isLeapMonth,
        ).iso,
        '2199-12-31',
      );
      expect(LunarCalendar.toSolar(year: 1800, month: 1, day: 1).iso, '1800-01-25');
    });

    test('Mọi ngày từ 1800 đến 2199 chuyển đổi khứ hồi đúng', () {
      var prevLunarDay = 0;
      var prevMonthKey = '';
      var date = const SolarDate(1800, 1, 1);
      final end = const SolarDate(2199, 12, 31);
      var count = 0;
      while (date.compareTo(end) <= 0) {
        final lunar = LunarCalendar.fromSolar(date.year, date.month, date.day);
        // Day 1..30 and ascending within a month.
        expect(lunar.day, inInclusiveRange(1, 30));
        final key = '${lunar.year}-${lunar.month}-${lunar.isLeapMonth}';
        if (key == prevMonthKey) {
          expect(lunar.day, prevLunarDay + 1);
        } else if (count > 0) {
          expect(lunar.day, 1,
              reason: 'new month must start at day 1 on ${date.iso}');
        }
        if (lunar.day == 1) {
          final back = LunarCalendar.toSolar(
            year: lunar.year,
            month: lunar.month,
            day: 1,
            isLeapMonth: lunar.isLeapMonth,
          );
          expect(back, date);
        }
        final solar = LunarCalendar.toSolar(
          year: lunar.year,
          month: lunar.month,
          day: lunar.day,
          isLeapMonth: lunar.isLeapMonth,
        );
        expect(solar, date, reason: 'round trip failed on ${date.iso}');
        prevLunarDay = lunar.day;
        prevMonthKey = key;
        count++;
        date = date.addDays(1);
      }
      expect(count, 146097); // 400 years
    });

    test('Ngoài phạm vi năm báo lỗi', () {
      expect(() => LunarCalendar.fromSolar(1799, 12, 31), throwsArgumentError);
      expect(() => LunarCalendar.fromSolar(2200, 1, 1), throwsArgumentError);
      expect(() => LunarCalendar.toSolar(year: 1800, month: 13, day: 1),
          throwsArgumentError);
    });

    test('Ngày đầu và cuối tháng', () {
      final range = LunarCalendar.monthRange(year: 2024, month: 1);
      expect(range.first.iso, '2024-02-10');
      expect(range.last.iso, '2024-03-09');
      expect(LunarCalendar.daysInMonth(year: 2024, month: 1), 29);
    });
  });

  group('Múi giờ lịch sử', () {
    test('UTC+8 trước 1968, UTC+7 từ 1968', () {
      expect(VietnameseCalendarRules.timezoneOffsetHours(1800), 8);
      expect(VietnameseCalendarRules.timezoneOffsetHours(1967), 8);
      expect(VietnameseCalendarRules.timezoneOffsetHours(1968), 7);
      expect(VietnameseCalendarRules.timezoneOffsetHours(2024), 7);
    });

    test('Thời điểm đổi múi giờ là 01/01/1968 00:00 UTC+7', () {
      final before = AstronomyEngine.julianDayFromUtc(1967, 12, 31, 16.0);
      final after = AstronomyEngine.julianDayFromUtc(1967, 12, 31, 18.0);
      expect(LunarCalendar.timezoneOffsetForJdUt(before), 8);
      expect(LunarCalendar.timezoneOffsetForJdUt(after), 7);
      final afterLocalMidnight = AstronomyEngine.julianDayFromUtc(1967, 12, 31, 17.0);
      expect(LunarCalendar.timezoneOffsetForJdUt(afterLocalMidnight), 7);
    });

    test('Tết 1985 khác lịch Trung Quốc một tháng do vị trí tháng nhuận', () {
      // Lịch Trung Quốc (UTC+8): năm 1984 nhuận tháng 10, Tết 1985 ngày
      // 20/02/1985. Lịch Việt Nam (UTC+7): Đông Chí 1984 rơi ngày 21/12
      // nên tháng 11 bắt đầu 23/11/1984; năm 1984 không nhuận, năm 1985
      // nhuận tháng 2 và Tết Ất Sửu vào ngày 21/01/1985.
      final ws = AstronomyEngine.solarTermJdUt(1984, 270.0);
      expect(LunarCalendar.localDateTimeFromJdUt(ws).day, 21);
      expect(LunarCalendar.localDateTimeFromJdUt(ws).month, 12);
      expect(LunarCalendar.leapMonthInYear(1984), 0);
      expect(LunarCalendar.leapMonthInYear(1985), 2);
      expect(LunarCalendar.toSolar(year: 1985, month: 1, day: 1).iso, '1985-01-21');
      expect(LunarCalendar.toSolar(year: 1985, month: 2, day: 1).iso, '1985-02-20');
      expect(
        LunarCalendar.toSolar(year: 1985, month: 2, day: 1, isLeapMonth: true).iso,
        '1985-03-21',
      );
      expect(LunarCalendar.toSolar(year: 2007, month: 1, day: 1).iso, '2007-02-17');
    });
  });

  group('Can Chi', () {
    test('Năm Can Chi', () {
      expect(VietnameseCalendarRules.yearCanChi(2024), 'Giáp Thìn');
      expect(VietnameseCalendarRules.yearCanChi(2025), 'Ất Tỵ');
      expect(VietnameseCalendarRules.yearCanChi(2026), 'Bính Ngọ');
      expect(VietnameseCalendarRules.yearCanChi(2000), 'Canh Thìn');
      expect(VietnameseCalendarRules.yearCanChi(1800), 'Canh Thân');
      expect(VietnameseCalendarRules.yearCanChi(2199), 'Kỷ Hợi');
    });

    test('Ngày Can Chi', () {
      final jdn2000 = AstronomyEngine.julianDayNumber(2000, 1, 1);
      expect(VietnameseCalendarRules.dayCanChi(jdn2000), 'Mậu Ngọ');
      expect(CalendarEngine.day(2024, 2, 10).dayCanChi, 'Giáp Thìn');
      expect(CalendarEngine.day(2025, 1, 29).dayCanChi, 'Mậu Tuất');
      expect(CalendarEngine.day(2026, 2, 17).dayCanChi, 'Nhâm Tuất');
    });

    test('Tháng Can Chi', () {
      expect(VietnameseCalendarRules.monthCanChi(2024, 1), 'Bính Dần');
      expect(VietnameseCalendarRules.monthCanChi(2024, 2), 'Đinh Mão');
      expect(VietnameseCalendarRules.monthCanChi(2025, 1), 'Mậu Dần');
      expect(VietnameseCalendarRules.monthCanChi(2026, 1), 'Canh Dần');
    });

    test('Giờ Can Chi theo Ngũ thử độn', () {
      final jdn = AstronomyEngine.julianDayNumber(2000, 1, 1); // Mậu Ngọ
      expect(VietnameseCalendarRules.hourCanChi(jdn, 23), 'Nhâm Tý');
      expect(VietnameseCalendarRules.hourCanChi(jdn, 0), 'Nhâm Tý');
      expect(VietnameseCalendarRules.hourCanChi(jdn, 1), 'Quý Sửu');
      expect(VietnameseCalendarRules.hourCanChi(jdn, 12), 'Mậu Ngọ');
      expect(VietnameseCalendarRules.hourChiIndex(23), 0);
      expect(VietnameseCalendarRules.hourChiIndex(0), 0);
      expect(VietnameseCalendarRules.hourChiIndex(1), 1);
      expect(VietnameseCalendarRules.hourChiIndex(22), 11);
    });
  });

  group('Tiết khí', () {
    test('Lập Xuân 2024 vào 04/02/2024, Đông Chí 2024 vào 21/12/2024', () {
      final terms = SolarTerms.forYear(2024);
      expect(terms.length, 24);
      final lapXuan = terms.firstWhere((t) => t.name == 'Lập Xuân');
      expect(lapXuan.solarDate.iso, '2024-02-04');
      final dongChi = terms.firstWhere((t) => t.name == 'Đông Chí');
      expect(dongChi.solarDate.iso, '2024-12-21');
      final xuanPhan = terms.firstWhere((t) => t.name == 'Xuân Phân');
      expect(xuanPhan.solarDate.iso, '2024-03-20');
      final haChi = terms.firstWhere((t) => t.name == 'Hạ Chí');
      expect(haChi.solarDate.iso, '2024-06-21');
    });

    test('Tiết khí đúng ngày phân định', () {
      expect(CalendarEngine.day(2024, 2, 3).solarTerm.name, 'Đại Hàn');
      expect(CalendarEngine.day(2024, 2, 4).solarTerm.name, 'Lập Xuân');
      expect(CalendarEngine.day(2024, 6, 20).solarTerm.name, 'Mang Chủng');
      expect(CalendarEngine.day(2024, 6, 21).solarTerm.name, 'Hạ Chí');
      expect(CalendarEngine.day(2024, 1, 5).solarTerm.name, 'Đông Chí');
      expect(CalendarEngine.day(2024, 1, 6).solarTerm.name, 'Tiểu Hàn');
    });

    test('24 tiết trong năm được sắp xếp theo thời gian', () {
      for (final year in [1800, 1968, 2024, 2199]) {
        final terms = SolarTerms.forYear(year);
        expect(terms.length, 24);
        expect(terms.map((t) => t.name).toSet().length, 24);
        for (var i = 1; i < terms.length; i++) {
          expect(terms[i].localTime.isAfter(terms[i - 1].localTime), true);
        }
        expect(terms.first.name, 'Tiểu Hàn');
        expect(terms.last.name, 'Đông Chí');
      }
    });

    test('Sóc (new moon) chính xác tới phút', () {
      // New moon 2000-01-06 18:14 UT (Meeus example 49.a: 2000 Jan 6.75956).
      final k = 0;
      final jdUt = AstronomyEngine.newMoonJdUt(k);
      final dt = DateTime.utc(2000, 1, 1).add(
          Duration(microseconds: ((jdUt - 2451544.5) * 86400 * 1e6).round()));
      expect(dt.year, 2000);
      expect(dt.month, 1);
      expect(dt.day, 6);
      expect(dt.hour, 18);
      expect(dt.minute, inInclusiveRange(10, 20));
    });
  });

  group('Lịch vạn niên', () {
    test('Giờ hoàng đạo theo bảng truyền thống', () {
      // Ngày Dần/Thân: Tý, Sửu, Thìn, Tỵ, Mùi, Tuất.
      final dan = Almanac.hoangDaoHours(2).map((h) => h.name).toList();
      expect(dan, ['Tý', 'Sửu', 'Thìn', 'Tỵ', 'Mùi', 'Tuất']);
      final ty = Almanac.hoangDaoHours(0).map((h) => h.name).toList();
      expect(ty, ['Tý', 'Sửu', 'Mão', 'Ngọ', 'Thân', 'Dậu']);
      final ti = Almanac.hoangDaoHours(5).map((h) => h.name).toList();
      expect(ti, ['Sửu', 'Thìn', 'Ngọ', 'Mùi', 'Tuất', 'Hợi']);
      final hour = Almanac.hoangDaoHours(2).first;
      expect(hour.range, '23:00–01:00');
    });

    test('Trực ngày', () {
      // Tháng 1 (Dần), ngày Tý (0): (0 - 2 + 12) % 12 = 10 -> Khai.
      expect(Almanac.trucFor(1, 0).name, 'Khai');
      // Tháng 1, ngày Dần (2): Kiến.
      expect(Almanac.trucFor(1, 2).name, 'Kiến');
      // Tháng 1, ngày Mão (3): Trừ.
      expect(Almanac.trucFor(1, 3).name, 'Trừ');
    });

    test('Ngày hoàng đạo theo tháng', () {
      // Tháng 1, 7: Tý, Sửu, Tỵ, Mùi.
      for (final chi in [0, 1, 5, 7]) {
        expect(Almanac.isHoangDaoDay(1, chi), true);
        expect(Almanac.isHoangDaoDay(7, chi), true);
      }
      expect(Almanac.isHoangDaoDay(1, 2), false);
      expect(Almanac.isHoangDaoDay(2, 2), true);
      expect(Almanac.isHoangDaoDay(6, 10), true);
    });

    test('Hướng Hỷ thần và Tài thần', () {
      expect(Almanac.hyThanDirection(0), 'Đông Bắc'); // Giáp
      expect(Almanac.hyThanDirection(1), 'Tây Bắc'); // Ất
      expect(Almanac.hyThanDirection(2), 'Tây Nam'); // Bính
      expect(Almanac.hyThanDirection(3), 'chính Nam'); // Đinh
      expect(Almanac.hyThanDirection(4), 'Đông Nam'); // Mậu
      expect(Almanac.taiThanDirection(0), 'Đông Nam'); // Giáp
      expect(Almanac.taiThanDirection(2), 'chính Đông'); // Bính
      expect(Almanac.taiThanDirection(4), 'chính Bắc'); // Mậu
      expect(Almanac.taiThanDirection(5), 'chính Nam'); // Kỷ
      expect(Almanac.taiThanDirection(9), 'Tây Bắc'); // Quý
    });

    test('Ngày tam nương, nguyệt kỵ', () {
      expect(Almanac.isTamNuong(3), true);
      expect(Almanac.isTamNuong(27), true);
      expect(Almanac.isTamNuong(4), false);
      expect(Almanac.isNguyetKy(14), true);
      expect(Almanac.isNguyetKy(15), false);
    });

    test('Thông tin ngày đầy đủ', () {
      final day = CalendarEngine.day(2024, 2, 10);
      expect(day.weekday, 6); // Saturday
      expect(day.lunar.day, 1);
      expect(day.lunar.month, 1);
      expect(day.yearCanChi, 'Giáp Thìn');
      expect(day.dayCanChi, 'Giáp Thìn');
      expect(day.solarTerm.name, 'Lập Xuân');
      expect(day.goodHours.length, 6);
    });

    test('Lưới tháng và tuần', () {
      final grid = CalendarEngine.monthGrid(2024, 2);
      expect(grid.length, 5);
      expect(grid.first, hasLength(7));
      // 1/2/2024 là Thứ Năm -> cột thứ 4.
      expect(grid.first[3].day!.solar.day, 1);
      expect(grid.first[0].inMonth, false);
      final week = CalendarEngine.weekOf(const SolarDate(2024, 2, 10));
      expect(week.length, 7);
      expect(week.first.solar.iso, '2024-02-05');
      expect(week.last.solar.iso, '2024-02-11');
    });
  });
}
