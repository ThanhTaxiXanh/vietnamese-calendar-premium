import 'astronomy_engine.dart';
import 'lunar_core.dart';

/// One of the 24 solar terms (tiết khí).
class SolarTerm {
  /// Index in the traditional order starting with Lập Xuân (0..23).
  final int index;
  final String name;
  final String meaning;
  final double longitude;

  /// Local Vietnamese wall-clock time of the term (fields in UTC mode).
  final DateTime localTime;

  const SolarTerm({
    required this.index,
    required this.name,
    required this.meaning,
    required this.longitude,
    required this.localTime,
  });

  SolarDate get solarDate =>
      SolarDate(localTime.year, localTime.month, localTime.day);
  int get jdn => solarDate.jdn;

  @override
  String toString() => '$name (${solarDate.iso})';
}

/// The 24 solar terms (tiết khí) of the Vietnamese calendar.
class SolarTerms {
  SolarTerms._();

  static const List<String> names = [
    'Lập Xuân', 'Vũ Thủy', 'Kinh Trập', 'Xuân Phân', //
    'Thanh Minh', 'Cốc Vũ', 'Lập Hạ', 'Tiểu Mãn',
    'Mang Chủng', 'Hạ Chí', 'Tiểu Thử', 'Đại Thử',
    'Lập Thu', 'Xử Thử', 'Bạch Lộ', 'Thu Phân',
    'Hàn Lộ', 'Sương Giáng', 'Lập Đông', 'Tiểu Tuyết',
    'Đại Tuyết', 'Đông Chí', 'Tiểu Hàn', 'Đại Hàn',
  ];

  static const List<String> meanings = [
    'Bắt đầu mùa xuân', 'Mưa ẩm xuất hiện', 'Sâu bọ tỉnh giấc',
    'Ngày và đêm dài bằng nhau', 'Trời trong sáng, cây cỏ xanh',
    'Mưa nhiều, nuôi lúa', 'Bắt đầu mùa hạ', 'Lúa đang vào hạt',
    'Râu lúa kết hạt', 'Ngày dài nhất', 'Nắng nhẹ', 'Nắng gắt',
    'Bắt đầu mùa thu', 'Nắng dịu đi', 'Sương trắng xuất hiện',
    'Ngày và đêm dài bằng nhau', 'Sương lạnh xuất hiện',
    'Sương giá bắt đầu', 'Bắt đầu mùa đông', 'Tuyết nhẹ',
    'Tuyết dày', 'Đêm dài nhất', 'Rét nhẹ', 'Rét đậm',
  ];

  /// Ecliptic longitude of term [index] (0 = Lập Xuân at 315 degrees).
  static double longitudeOf(int index) =>
      AstronomyEngine.norm360(315.0 + 15.0 * index);

  static SolarTerm _build(int index, int year) {
    final jdUt = AstronomyEngine.solarTermJdUt(year, longitudeOf(index));
    return SolarTerm(
      index: index,
      name: names[index],
      meaning: meanings[index],
      longitude: longitudeOf(index),
      localTime: LunarCalendar.localDateTimeFromJdUt(jdUt),
    );
  }

  /// All 24 solar terms that occur in Gregorian [year], sorted by time.
  static List<SolarTerm> forYear(int year) {
    final terms = [for (var i = 0; i < 24; i++) _build(i, year)];
    terms.sort((a, b) => a.localTime.compareTo(b.localTime));
    return terms;
  }

  /// The solar term in effect at a local date-time (the last term at or
  /// before [local]). Returns the list of terms of the Gregorian year.
  static SolarTerm termForLocal(DateTime local) {
    final year = local.year;
    final candidates = [...forYear(year - 1), ...forYear(year)];
    SolarTerm? current;
    for (final t in candidates) {
      if (!t.localTime.isAfter(local)) {
        current = t;
      } else {
        break;
      }
    }
    return current ?? candidates[candidates.length - 1];
  }

  /// Solar term active on a Gregorian day. A term belongs to the local day
  /// on which its instant falls; the term stays active until the next term.
  static SolarTerm termForDate(int year, int month, int day) {
    final jdn = AstronomyEngine.julianDayNumber(year, month, day);
    final candidates = [...forYear(year - 1), ...forYear(year)];
    SolarTerm? current;
    for (final t in candidates) {
      if (t.jdn <= jdn) {
        current = t;
      } else {
        break;
      }
    }
    return current ?? candidates[candidates.length - 1];
  }
}
