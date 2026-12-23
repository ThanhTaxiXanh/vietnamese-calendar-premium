import 'vietnamese_calendar_rules.dart';

/// Quality of a day for traditional activities.
enum DayQuality { good, neutral, bad }

/// The 12 Trực (day officers).
class TrucInfo {
  final int index;
  final String name;
  final bool good;
  final bool bad;
  final String note;
  const TrucInfo({
    required this.index,
    required this.name,
    required this.good,
    required this.bad,
    required this.note,
  });
}

/// A good (hoàng đạo) hour in a day.
class HoangDaoHour {
  final int chiIndex;
  final String name;
  final String star;
  final String range;
  const HoangDaoHour({
    required this.chiIndex,
    required this.name,
    required this.star,
    required this.range,
  });
}

/// Traditional almanac information. All items are reference information
/// (thông tin tham khảo theo tín ngưỡng dân gian), not scientific advice.
class Almanac {
  Almanac._();

  static const List<String> trucNames = [
    'Kiến', 'Trừ', 'Mãn', 'Bình', 'Định', 'Chấp', //
    'Phá', 'Nguy', 'Thành', 'Thu', 'Khai', 'Bế',
  ];

  static const List<String> _trucNotes = [
    'Ngày Kiến: thuận cho khởi sự nhỏ, kỵ động thổ, mai táng.',
    'Ngày Trừ: tốt cho việc trừ bệnh, dọn dẹp, bỏ việc cũ.',
    'Ngày Mãn: tốt cho cầu tài, thu hoạch; kỵ kiện tụng.',
    'Ngày Bình: tốt cho hòa giải, giao dịch, cưới hỏi.',
    'Ngày Định: tốt cho ký kết, cưới hỏi, nhập trạch.',
    'Ngày Chấp: kỵ khởi sự lớn, thuận cho việc xây dựng nhỏ.',
    'Ngày Phá: kỵ khởi sự, cưới hỏi, ký kết; chỉ nên phá dỡ.',
    'Ngày Nguy: kỵ mọi việc quan trọng, nên an phận.',
    'Ngày Thành: tốt cho khai trương, cưới hỏi, nhập trạch.',
    'Ngày Thu: tốt cho thu hoạch, thu tiền, kết thúc việc.',
    'Ngày Khai: tốt cho khai trương, khởi công, cầu tài.',
    'Ngày Bế: kỵ khởi sự, thuận cho che chở, đóng cửa.',
  ];

  // good, bad flags for each Trực index.
  static const List<int> _trucScore = [0, 1, 1, 1, 1, -1, -2, -2, 1, 1, 1, -2];

  static const List<String> starNames = [
    'Thanh Long', 'Minh Đường', 'Thiên Hình', 'Chu Tước', //
    'Kim Quỹ', 'Kim Đường', 'Bạch Hổ', 'Ngọc Đường',
    'Thiên Lao', 'Huyền Vũ', 'Tư Mệnh', 'Câu Trận',
  ];
  static const Set<int> _goodStarIndices = {0, 1, 4, 5, 7, 10};

  static const List<int> _thanhLongStartByDayChi = [
    8, 10, 0, 2, 4, 6, 8, 10, 0, 2, 4, 6, //
  ];

  static const List<String> _hyThanByStem = [
    'Đông Bắc', 'Tây Bắc', 'Tây Nam', 'chính Nam', 'Đông Nam', //
    'Đông Bắc', 'Tây Bắc', 'Tây Nam', 'chính Nam', 'Đông Nam',
  ];

  static const List<String> _taiThanByStem = [
    'Đông Nam', 'Đông Nam', 'chính Đông', 'chính Đông', 'chính Bắc', //
    'chính Nam', 'Tây Nam', 'Tây Nam', 'chính Tây', 'Tây Bắc',
  ];

  /// Trực of a day, from the lunar month and the day Earthly Branch.
  static TrucInfo trucFor(int lunarMonth, int dayChiIndex) {
    final monthChi = VietnameseCalendarRules.monthChiIndex(lunarMonth);
    final idx = ((dayChiIndex - monthChi) % 12 + 12) % 12;
    final score = _trucScore[idx];
    return TrucInfo(
      index: idx,
      name: trucNames[idx],
      good: score > 0,
      bad: score < 0,
      note: _trucNotes[idx],
    );
  }

  /// The good hours (giờ hoàng đạo) of a day.
  static List<HoangDaoHour> hoangDaoHours(int dayChiIndex) {
    final start = _thanhLongStartByDayChi[dayChiIndex % 12];
    final result = <HoangDaoHour>[];
    for (var s = 0; s < 12; s++) {
      if (!_goodStarIndices.contains(s)) continue;
      final chi = (start + s) % 12;
      final startHour = (2 * chi + 23) % 24;
      final endHour = (startHour + 2) % 24;
      result.add(HoangDaoHour(
        chiIndex: chi,
        name: VietnameseCalendarRules.chiNames[chi],
        star: starNames[s],
        range:
            '${startHour.toString().padLeft(2, '0')}:00–${endHour.toString().padLeft(2, '0')}:00',
      ));
    }
    result.sort((a, b) => a.chiIndex.compareTo(b.chiIndex));
    return result;
  }

  /// Whether a day is a hoàng đạo (good) day, by lunar month and day branch.
  static bool isHoangDaoDay(int lunarMonth, int dayChiIndex) {
    final i = (lunarMonth - 1) % 6;
    final good = {2 * i, 2 * i + 1, 2 * i + 5, 2 * i + 7}.map((e) => e % 12).toSet();
    return good.contains(dayChiIndex % 12);
  }

  /// Tam nương days (lunar): 3, 7, 13, 18, 22, 27.
  static bool isTamNuong(int lunarDay) =>
      const {3, 7, 13, 18, 22, 27}.contains(lunarDay);

  /// Nguyệt kỵ days (lunar): 5, 14, 23.
  static bool isNguyetKy(int lunarDay) => const {5, 14, 23}.contains(lunarDay);

  /// Recommended departure direction (Hỷ thần) by day Heavenly Stem.
  static String hyThanDirection(int dayCanIndex) =>
      _hyThanByStem[dayCanIndex % 10];

  /// Wealth direction (Tài thần) by day Heavenly Stem.
  static String taiThanDirection(int dayCanIndex) =>
      _taiThanByStem[dayCanIndex % 10];

  /// Overall reference rating for the day.
  static DayQuality dayQuality({
    required int lunarMonth,
    required int lunarDay,
    required int dayChiIndex,
    required int trucIndex,
  }) {
    if (isTamNuong(lunarDay) || isNguyetKy(lunarDay)) return DayQuality.bad;
    var score = isHoangDaoDay(lunarMonth, dayChiIndex) ? 2 : 0;
    score += _trucScore[trucIndex % 12];
    if (score >= 2) return DayQuality.good;
    if (score <= 0) return DayQuality.bad;
    return DayQuality.neutral;
  }
}
