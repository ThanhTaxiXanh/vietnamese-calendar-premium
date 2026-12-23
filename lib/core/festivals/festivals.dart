import '../calendar/calendar_engine.dart';
import '../calendar/lunar_core.dart';

/// Kind of a festival entry. Public holidays are legal days off; traditional
/// and religious festivals are cultural information only.
enum FestivalKind { publicHoliday, traditional, commemoration, religious }

class Festival {
  final String id;
  final String name;
  final FestivalKind kind;
  final bool isLunar;
  final int month;
  final int day;
  final String description;
  final String? legalNote;

  const Festival({
    required this.id,
    required this.name,
    required this.kind,
    required this.isLunar,
    required this.month,
    required this.day,
    required this.description,
    this.legalNote,
  });

  bool get isPublicHoliday => kind == FestivalKind.publicHoliday;
  bool get isTraditional =>
      kind == FestivalKind.traditional || kind == FestivalKind.religious;
}

/// A festival on a specific Gregorian day.
class FestivalOccurrence {
  final Festival festival;
  final SolarDate date;
  const FestivalOccurrence(this.festival, this.date);
}

/// Festival data for Vietnam.
///
/// Official public holidays follow Article 112 of the Labour Code 2019
/// (Bộ luật Lao động 2019). Traditional festivals are listed separately and
/// are not legally days off. Some holidays are set by annual government
/// decision (for example the extra Tết day or the second National Day day);
/// the description says so where relevant.
class Festivals {
  Festivals._();

  static const List<Festival> all = [
    // ---------------- Public holidays (Bộ luật Lao động 2019, Điều 112) ----
    Festival(
      id: 'new_year',
      name: 'Tết Dương lịch',
      kind: FestivalKind.publicHoliday,
      isLunar: false,
      month: 1,
      day: 1,
      description: 'Ngày đầu năm dương lịch.',
      legalNote: 'Nghỉ chính thức 01 ngày (Bộ luật Lao động 2019, Điều 112).',
    ),
    Festival(
      id: 'hung_kings',
      name: 'Giỗ Tổ Hùng Vương',
      kind: FestivalKind.publicHoliday,
      isLunar: true,
      month: 3,
      day: 10,
      description: 'Mùng mười tháng Ba âm lịch, tưởng nhớ các Vua Hùng.',
      legalNote: 'Nghỉ chính thức 01 ngày (Bộ luật Lao động 2019, Điều 112).',
    ),
    Festival(
      id: 'reunification_day',
      name: 'Ngày Giải phóng miền Nam, thống nhất đất nước',
      kind: FestivalKind.publicHoliday,
      isLunar: false,
      month: 4,
      day: 30,
      description: 'Kỷ niệm ngày 30/4/1975.',
      legalNote: 'Nghỉ chính thức 01 ngày (Bộ luật Lao động 2019, Điều 112).',
    ),
    Festival(
      id: 'labor_day',
      name: 'Ngày Quốc tế Lao động',
      kind: FestivalKind.publicHoliday,
      isLunar: false,
      month: 5,
      day: 1,
      description: 'Ngày hội của người lao động.',
      legalNote: 'Nghỉ chính thức 01 ngày (Bộ luật Lao động 2019, Điều 112).',
    ),
    Festival(
      id: 'national_day',
      name: 'Quốc khánh',
      kind: FestivalKind.publicHoliday,
      isLunar: false,
      month: 9,
      day: 2,
      description: 'Kỷ niệm ngày 2/9/1945.',
      legalNote:
          'Nghỉ chính thức 02 ngày: ngày 2/9 và 01 ngày liền trước hoặc liền sau, do Chính phủ quy định hằng năm.',
    ),
    Festival(
      id: 'tet',
      name: 'Tết Nguyên Đán',
      kind: FestivalKind.publicHoliday,
      isLunar: true,
      month: 1,
      day: 1,
      description: 'Tết cổ truyền, mùng một tháng Giêng âm lịch.',
      legalNote:
          'Nghỉ chính thức 05 ngày theo Bộ luật Lao động 2019 (gồm ngày cuối năm và các ngày đầu năm, do Chính phủ quyết định cụ thể hằng năm).',
    ),

    // ---------------- Traditional festivals ----------------
    Festival(
      id: 'ong_cong_ong_tao',
      name: 'Đưa Ông Công, Ông Táo về trời',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 12,
      day: 23,
      description: 'Ngày 23 tháng Chạp, lễ tiễn Táo Quân về trời.',
    ),
    Festival(
      id: 'giao_thua',
      name: 'Giao thừa',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 12,
      day: 30,
      description:
          'Đêm chuyển năm. Nếu tháng Chạp thiếu ngày thì Giao thừa vào ngày 29 tháng Chạp.',
    ),
    Festival(
      id: 'tet_nguyen_tieu',
      name: 'Tết Nguyên Tiêu (Rằm tháng Giêng)',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 1,
      day: 15,
      description: 'Rằm tháng Giêng, tết Nguyên Tiêu.',
    ),
    Festival(
      id: 'tet_han_thuc',
      name: 'Tết Hàn thực',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 3,
      day: 3,
      description: 'Mùng ba tháng Ba âm lịch, ngày làm bánh trôi, bánh chay.',
    ),
    Festival(
      id: 'phat_dan',
      name: 'Lễ Phật Đản',
      kind: FestivalKind.religious,
      isLunar: true,
      month: 4,
      day: 15,
      description: 'Rằm tháng Tư âm lịch, ngày Phật Thích Ca đản sinh.',
    ),
    Festival(
      id: 'doan_ngo',
      name: 'Tết Đoan Ngọ',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 5,
      day: 5,
      description: 'Mùng năm tháng Năm âm lịch, Tết diệt sâu bọ.',
    ),
    Festival(
      id: 'thất_tịch',
      name: 'Lễ Thất Tịch',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 7,
      day: 7,
      description: 'Mùng bảy tháng Bảy âm lịch.',
    ),
    Festival(
      id: 'vu_lan',
      name: 'Lễ Vu Lan (Rằm tháng Bảy)',
      kind: FestivalKind.religious,
      isLunar: true,
      month: 7,
      day: 15,
      description: 'Rằm tháng Bảy âm lịch, lễ báo hiếu cha mẹ.',
    ),
    Festival(
      id: 'trung_thu',
      name: 'Tết Trung Thu',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 8,
      day: 15,
      description: 'Rằm tháng Tám âm lịch, tết thiếu nhi.',
    ),
    Festival(
      id: 'trung_cuu',
      name: 'Tết Trùng Cửu',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 9,
      day: 9,
      description: 'Mùng chín tháng Chín âm lịch.',
    ),
    Festival(
      id: 'trung_thap',
      name: 'Tết Trùng Thập',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 10,
      day: 10,
      description: 'Mùng mười tháng Mười âm lịch.',
    ),
    Festival(
      id: 'ram_thang_ba',
      name: 'Rằm tháng Ba',
      kind: FestivalKind.traditional,
      isLunar: true,
      month: 3,
      day: 15,
      description: 'Ngày rằm tháng Ba âm lịch.',
    ),

    // ---------------- Commemorations (not days off) ----------------
    Festival(
      id: 'party_foundation',
      name: 'Ngày thành lập Đảng Cộng sản Việt Nam',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 2,
      day: 3,
      description: 'Kỷ niệm ngày 3/2/1930.',
    ),
    Festival(
      id: 'doctors_day',
      name: 'Ngày Thầy thuốc Việt Nam',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 2,
      day: 27,
      description: 'Kỷ niệm ngày 27/2/1955.',
    ),
    Festival(
      id: 'womens_day_intl',
      name: 'Ngày Quốc tế Phụ nữ',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 3,
      day: 8,
      description: 'Ngày 8/3.',
    ),
    Festival(
      id: 'ho_chi_minh_birth',
      name: 'Ngày sinh Chủ tịch Hồ Chí Minh',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 5,
      day: 19,
      description: 'Kỷ niệm ngày 19/5/1890.',
    ),
    Festival(
      id: 'children_day_intl',
      name: 'Ngày Quốc tế Thiếu nhi',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 6,
      day: 1,
      description: 'Ngày 1/6.',
    ),
    Festival(
      id: 'family_day',
      name: 'Ngày Gia đình Việt Nam',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 6,
      day: 28,
      description: 'Ngày 28/6.',
    ),
    Festival(
      id: 'war_invalids_day',
      name: 'Ngày Thương binh - Liệt sĩ',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 7,
      day: 27,
      description: 'Kỷ niệm ngày 27/7/1947.',
    ),
    Festival(
      id: 'august_revolution',
      name: 'Cách mạng Tháng Tám',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 8,
      day: 19,
      description: 'Kỷ niệm ngày 19/8/1945.',
    ),
    Festival(
      id: 'school_opening',
      name: 'Ngày khai giảng năm học',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 9,
      day: 5,
      description: 'Ngày 5/9.',
    ),
    Festival(
      id: 'capital_liberation',
      name: 'Ngày Giải phóng Thủ đô',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 10,
      day: 10,
      description: 'Kỷ niệm ngày 10/10/1954.',
    ),
    Festival(
      id: 'vietnamese_womens_day',
      name: 'Ngày Phụ nữ Việt Nam',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 10,
      day: 20,
      description: 'Ngày 20/10.',
    ),
    Festival(
      id: 'teachers_day',
      name: 'Ngày Nhà giáo Việt Nam',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 11,
      day: 20,
      description: 'Ngày 20/11.',
    ),
    Festival(
      id: 'army_day',
      name: 'Ngày thành lập Quân đội nhân dân Việt Nam',
      kind: FestivalKind.commemoration,
      isLunar: false,
      month: 12,
      day: 22,
      description: 'Kỷ niệm ngày 22/12/1944.',
    ),
  ];

  static Festival? _byId(String id) {
    for (final f in all) {
      if (f.id == id) return f;
    }
    return null;
  }

  /// Festival occurrences on a specific Gregorian day.
  static List<FestivalOccurrence> onDay(CalendarDay day) {
    final result = <FestivalOccurrence>[];
    final date = day.solar;
    final lunar = day.lunar;
    for (final f in all) {
      if (!f.isLunar) {
        if (f.month == date.month && f.day == date.day) {
          result.add(FestivalOccurrence(f, date));
        }
      } else if (f.id == 'giao_thua') {
        // Giao thừa is the last day of the lunar year (29 or 30 tháng Chạp).
        final next = _dayForSolar(date.addDays(1));
        if (next.lunar.month == 1 && next.lunar.day == 1) {
          result.add(FestivalOccurrence(f, date));
        }
      } else if (lunar.month == f.month && lunar.day == f.day && !lunar.isLeapMonth) {
        result.add(FestivalOccurrence(f, date));
      }
    }
    return result;
  }

  static CalendarDay _dayForSolar(SolarDate d) =>
      CalendarEngine.day(d.year, d.month, d.day);

  /// Official public holiday occurrences in a Gregorian year. For Tết the
  /// entry is the first day (mùng 1); the note explains the 5-day rule.
  static List<FestivalOccurrence> publicHolidaysInYear(int year) {
    final result = <FestivalOccurrence>[];
    for (final f in all.where((f) => f.isPublicHoliday)) {
      if (f.isLunar) {
        try {
          final solar = LunarCalendar.toSolar(
              year: year, month: f.month, day: f.day);
          result.add(FestivalOccurrence(f, solar));
        } on ArgumentError {
          // ignore: month may not exist in a leap-year edge at range limits
        }
      } else {
        result.add(FestivalOccurrence(f, SolarDate(year, f.month, f.day)));
      }
    }
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  /// All festival occurrences between two Gregorian dates (inclusive).
  static List<FestivalOccurrence> between(SolarDate from, SolarDate to) {
    final result = <FestivalOccurrence>[];
    var date = from;
    while (date.compareTo(to) <= 0) {
      final d = CalendarEngine.fromSolarDate(date);
      result.addAll(onDay(d));
      date = date.addDays(1);
    }
    return result;
  }

  static Festival? byId(String id) => _byId(id);
}
