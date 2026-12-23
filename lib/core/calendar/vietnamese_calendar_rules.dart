/// Vietnamese calendar rules that are not pure astronomy:
/// historical time zone (UTC+8 before 1968, UTC+7 from 1968) and Can Chi.
class VietnameseCalendarRules {
  VietnameseCalendarRules._();

  /// Year from which Vietnam uses UTC+7 for calendar computation.
  static const int timezoneChangeYear = 1968;

  /// UTC offset (hours) used for calendar computation for a given year.
  /// Before 1968: UTC+8 (Beijing time was used in the North).
  /// From 1968: UTC+7 (Hanoi time).
  static int timezoneOffsetHours(int year) =>
      year < timezoneChangeYear ? 8 : 7;

  static const List<String> canNames = [
    'Giáp', 'Ất', 'Bính', 'Đinh', 'Mậu', 'Kỷ', 'Canh', 'Tân', 'Nhâm', 'Quý', //
  ];

  static const List<String> chiNames = [
    'Tý', 'Sửu', 'Dần', 'Mão', 'Thìn', 'Tỵ', 'Ngọ', 'Mùi', 'Thân', 'Dậu', //
    'Tuất', 'Hợi',
  ];

  static int _mod(int a, int m) => ((a % m) + m) % m;

  static String canChiName(int cycleIndex) =>
      '${canNames[_mod(cycleIndex, 10)]} ${chiNames[_mod(cycleIndex, 12)]}';

  /// Year Can Chi from the lunar year number.
  /// 2024 is Giáp Thìn, 2025 is Ất Tỵ, ...
  static String yearCanChi(int lunarYear) =>
      '${canNames[_mod(lunarYear - 4, 10)]} ${chiNames[_mod(lunarYear - 4, 12)]}';

  static int yearCanIndex(int lunarYear) => _mod(lunarYear - 4, 10);
  static int yearChiIndex(int lunarYear) => _mod(lunarYear - 4, 12);

  /// Month Can Chi. Month 1 is Dần. The stem of month 1 follows the year
  /// stem (Ngũ thử độn): Giáp/Kỷ year -> Bính Dần.
  static String monthCanChi(int lunarYear, int lunarMonth) {
    final yearCan = yearCanIndex(lunarYear);
    final can = (yearCan % 5 * 2 + 2 + (lunarMonth - 1)) % 10;
    final chi = (lunarMonth + 1) % 12;
    return '${canNames[can]} ${chiNames[chi]}';
  }

  static int monthChiIndex(int lunarMonth) => (lunarMonth + 1) % 12;

  /// Day Can Chi from the integer Julian Day Number (JDN at noon UT).
  /// Anchor check: 2000-01-01 (JDN 2451545) is Mậu Ngọ.
  static int dayCanIndex(int jdn) => _mod(jdn + 9, 10);
  static int dayChiIndex(int jdn) => _mod(jdn + 1, 12);

  static String dayCanChi(int jdn) =>
      '${canNames[dayCanIndex(jdn)]} ${chiNames[dayChiIndex(jdn)]}';

  /// Hour branch index: Tý is 23:00-00:59, Sửu 01:00-02:59, ...
  static int hourChiIndex(int hour, [int minute = 0]) {
    final h = _mod(hour, 24);
    return ((h + 1) ~/ 2) % 12;
  }

  /// Hour Can Chi by Ngũ thử độn: Tý hour stem = (dayCan % 5) * 2.
  static String hourCanChi(int jdn, int hour, [int minute = 0]) {
    final base = dayCanIndex(jdn) % 5 * 2;
    final chi = hourChiIndex(hour, minute);
    final can = (base + chi) % 10;
    return '${canNames[can]} ${chiNames[chi]}';
  }

  /// Nạp âm (Five Element) name of a 60-cycle index, used for extra info.
  static String napAm(int cycleIndex) {
    const names = [
      'Hải Trung Kim', 'Lộ Trung Hỏa', 'Đại Lâm Mộc', 'Lộ Bàng Thổ', //
      'Kiếm Phong Kim', 'Sơn Đầu Hỏa', 'Giản Hạ Thủy', 'Thành Đầu Thổ',
      'Bạch Lạp Kim', 'Dương Liễu Mộc', 'Tuyền Trung Thủy', 'Ốc Thượng Thổ',
      'Tích Lịch Hỏa', 'Tùng Bách Mộc', 'Trường Lưu Thủy', 'Sa Trung Kim',
      'Sơn Hạ Hỏa', 'Bình Địa Mộc', 'Bích Thượng Thổ', 'Kim Bạch Kim',
      'Phù Đăng Hỏa', 'Thiên Hà Thủy', 'Đại Dịch Thổ', 'Thoa Xuyến Kim',
      'Tang Đố Mộc', 'Đại Khê Thủy', 'Sa Trung Thổ', 'Thiên Thượng Hỏa',
      'Thạch Lựu Mộc', 'Đại Hải Thủy',
    ];
    return names[_mod(cycleIndex ~/ 2, names.length)];
  }
}
