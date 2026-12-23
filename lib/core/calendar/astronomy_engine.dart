import 'dart:math' as math;

/// Low level astronomy primitives for the Vietnamese calendar.
///
/// Formulas follow Jean Meeus, "Astronomical Algorithms" (2nd ed.):
/// - chapter 49: phases of the Moon (new moon)
/// - chapter 25: solar coordinates (low precision, accuracy about 0.01 degree)
/// - chapter 22: nutation in longitude (leading term)
/// Delta T uses the Espenak & Meeus polynomial expressions.
class AstronomyEngine {
  AstronomyEngine._();

  static const double _deg2rad = math.pi / 180.0;
  static const double meanSynodicMonth = 29.530588853;

  static double _sin(double deg) => math.sin(deg * _deg2rad);

  static double norm360(double d) {
    final r = d % 360.0;
    return r < 0 ? r + 360.0 : r;
  }

  /// Julian Day (UT) of a Gregorian date. [hour] is decimal hours UT.
  static double julianDayFromUtc(int year, int month, int day,
      [double hour = 0]) {
    var y = year;
    var m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524.5 +
        hour / 24.0;
  }

  /// Integer Julian Day Number of the Gregorian date (noon UT).
  static int julianDayNumber(int year, int month, int day) =>
      (julianDayFromUtc(year, month, day) + 0.5).floor();

  /// Gregorian calendar date of a Julian Day (UT).
  static ({int year, int month, int day}) gregorianFromJulianDay(double jd) {
    final z = (jd + 0.5).floor();
    var a = z;
    if (z >= 2299161) {
      final alpha = ((z - 1867216.25) / 36524.25).floor();
      a = z + 1 + alpha - (alpha / 4).floor();
    }
    final b = a + 1524;
    final c = ((b - 122.1) / 365.25).floor();
    final d = (365.25 * c).floor();
    final e = ((b - d) / 30.6001).floor();
    final day = b - d - (30.6001 * e).floor();
    final month = e < 14 ? e - 1 : e - 13;
    final year = month > 2 ? c - 4716 : c - 4715;
    return (year: year, month: month, day: day);
  }

  /// Decimal year of a Julian Day, used by the Delta T polynomials.
  static double decimalYear(double jd) {
    final g = gregorianFromJulianDay(jd);
    final start = julianDayFromUtc(g.year, 1, 1);
    final next = julianDayFromUtc(g.year + 1, 1, 1);
    return g.year + (jd - start) / (next - start);
  }

  /// Delta T = TT - UT, in seconds (Espenak & Meeus polynomials).
  /// Valid for 1800 - 2200 with an uncertainty of a few seconds.
  static double deltaTSeconds(double y) {
    if (y < 1860) {
      final t = y - 1800;
      return 13.72 -
          0.332447 * t +
          0.0068612 * math.pow(t, 2) +
          0.0041116 * math.pow(t, 3) -
          0.00037436 * math.pow(t, 4) +
          0.0000121272 * math.pow(t, 5) -
          0.0000001699 * math.pow(t, 6) +
          0.000000000875 * math.pow(t, 7);
    } else if (y < 1900) {
      final t = y - 1860;
      return 7.62 +
          0.5737 * t -
          0.251754 * math.pow(t, 2) +
          0.01680668 * math.pow(t, 3) -
          0.0004473624 * math.pow(t, 4) +
          math.pow(t, 5) / 233174;
    } else if (y < 1920) {
      final t = y - 1900;
      return -2.79 +
          1.494119 * t -
          0.0598939 * math.pow(t, 2) +
          0.0061966 * math.pow(t, 3) -
          0.000197 * math.pow(t, 4);
    } else if (y < 1941) {
      final t = y - 1920;
      return 21.20 +
          0.84493 * t -
          0.076100 * math.pow(t, 2) +
          0.0020936 * math.pow(t, 3);
    } else if (y < 1961) {
      final t = y - 1950;
      return 29.07 + 0.407 * t - math.pow(t, 2) / 233 + math.pow(t, 3) / 2547;
    } else if (y < 1986) {
      final t = y - 1975;
      return 45.45 + 1.067 * t - math.pow(t, 2) / 260 - math.pow(t, 3) / 718;
    } else if (y < 2005) {
      final t = y - 2000;
      return 63.86 +
          0.3345 * t -
          0.060374 * math.pow(t, 2) +
          0.0017275 * math.pow(t, 3) +
          0.000651814 * math.pow(t, 4) +
          0.00002373599 * math.pow(t, 5);
    } else if (y < 2050) {
      final t = y - 2000;
      return 62.92 + 0.32217 * t + 0.005589 * math.pow(t, 2);
    } else if (y < 2150) {
      final u = (y - 1820) / 100;
      return -20 + 32 * u * u - 0.5628 * (2150 - y);
    } else {
      final u = (y - 1820) / 100;
      return -20 + 32 * u * u;
    }
  }

  static double _jdeToJdUt(double jde) =>
      jde - deltaTSeconds(decimalYear(jde)) / 86400.0;

  /// Julian Ephemeris Day (TT) of the new moon of lunation [k].
  /// k = 0 is the new moon of 2000 January 6.
  static double newMoonJde(int k) {
    final t = k / 1236.85;
    final t2 = t * t;
    final t3 = t2 * t;
    final t4 = t3 * t;
    var jde = 2451550.09766 +
        29.530588861 * k +
        0.00015437 * t2 -
        0.000000150 * t3 +
        0.00000000073 * t4;
    final e = 1 - 0.002516 * t - 0.0000074 * t2;
    final m = 2.5534 + 29.10535670 * k - 0.0000014 * t2 - 0.00000011 * t3;
    final mp = 201.5643 +
        385.81693528 * k +
        0.0107582 * t2 +
        0.00001238 * t3 -
        0.000000058 * t4;
    final f = 160.7108 +
        390.67050284 * k -
        0.0016118 * t2 -
        0.00000227 * t3 +
        0.000000011 * t4;
    final om = 124.7746 - 1.56375588 * k + 0.0020672 * t2 + 0.00000215 * t3;

    jde += -0.40720 * _sin(mp) +
        0.17241 * e * _sin(m) +
        0.01608 * _sin(2 * mp) +
        0.01039 * _sin(2 * f) +
        0.00739 * e * _sin(mp - m) -
        0.00514 * e * _sin(mp + m) +
        0.00208 * e * e * _sin(2 * m) -
        0.00111 * _sin(mp - 2 * f) -
        0.00057 * _sin(mp + 2 * f) +
        0.00056 * e * _sin(2 * mp + m) -
        0.00042 * _sin(3 * mp) +
        0.00042 * e * _sin(m + 2 * f) +
        0.00038 * e * _sin(m - 2 * f) -
        0.00024 * e * _sin(2 * mp - m) -
        0.00017 * _sin(om) -
        0.00007 * _sin(mp + 2 * m) +
        0.00004 * _sin(2 * mp - 2 * f) +
        0.00004 * _sin(3 * m) +
        0.00003 * _sin(mp + m - 2 * f) +
        0.00003 * _sin(2 * mp + 2 * f) -
        0.00003 * _sin(mp + m + 2 * f) +
        0.00003 * _sin(mp - m + 2 * f) -
        0.00002 * _sin(mp - m - 2 * f) -
        0.00002 * _sin(3 * mp + m) +
        0.00002 * _sin(4 * mp);

    // Planetary arguments (Meeus, table 49.A).
    final a1 = 299.77 + 0.107408 * k - 0.009173 * t2;
    final a2 = 251.88 + 0.016321 * k;
    final a3 = 251.83 + 26.651886 * k;
    final a4 = 349.42 + 36.412478 * k;
    final a5 = 84.66 + 18.206239 * k;
    final a6 = 141.74 + 53.303771 * k;
    final a7 = 207.14 + 2.453732 * k;
    final a8 = 154.84 + 7.306860 * k;
    final a9 = 34.52 + 27.261239 * k;
    final a10 = 207.19 + 0.121824 * k;
    final a11 = 291.34 + 1.844379 * k;
    final a12 = 161.72 + 24.198154 * k;
    final a13 = 239.56 + 25.513099 * k;
    final a14 = 331.55 + 3.592518 * k;

    jde += 0.000325 * _sin(a1) +
        0.000165 * _sin(a2) +
        0.000164 * _sin(a3) +
        0.000126 * _sin(a4) +
        0.000110 * _sin(a5) +
        0.000062 * _sin(a6) +
        0.000060 * _sin(a7) +
        0.000056 * _sin(a8) +
        0.000047 * _sin(a9) +
        0.000042 * _sin(a10) +
        0.000040 * _sin(a11) +
        0.000037 * _sin(a12) +
        0.000035 * _sin(a13) +
        0.000023 * _sin(a14);
    return jde;
  }

  /// New moon moment as a Julian Day in UT.
  static double newMoonJdUt(int k) => _jdeToJdUt(newMoonJde(k));

  /// Apparent geocentric ecliptic longitude of the Sun, in degrees [0, 360).
  static double sunApparentLongitude(double jde) {
    final t = (jde - 2451545.0) / 36525.0;
    final l0 = 280.46646 + 36000.76983 * t + 0.0003032 * t * t;
    final m = 357.52911 + 35999.05029 * t - 0.0001537 * t * t;
    final c = (1.914602 - 0.004817 * t - 0.000014 * t * t) * _sin(m) +
        (0.019993 - 0.000101 * t) * _sin(2 * m) +
        0.000289 * _sin(3 * m);
    final trueLong = l0 + c;
    final om = 125.04 - 1934.136 * t;
    return norm360(trueLong - 0.00569 - 0.00478 * _sin(om));
  }

  /// Mean daily motion of the Sun in degrees per day.
  static const double _sunMeanMotion = 0.9856473;

  /// Julian Ephemeris Day (TT) when the apparent solar longitude equals
  /// [longitude] degrees. This is the next occurrence on or after
  /// 1 January 0h UT of [year].
  static double solarTermJde(int year, double longitude) {
    var jde = julianDayFromUtc(year, 1, 1) +
        deltaTSeconds(year.toDouble()) / 86400.0;
    final offset = norm360(longitude - sunApparentLongitude(jde));
    jde += offset / _sunMeanMotion;
    for (var i = 0; i < 10; i++) {
      var diff = norm360(longitude - sunApparentLongitude(jde));
      if (diff > 180) diff -= 360;
      jde += diff / _sunMeanMotion;
      if (diff.abs() < 1e-7) break;
    }
    return jde;
  }

  /// The same moment as [solarTermJde], converted to UT.
  static double solarTermJdUt(int year, double longitude) =>
      _jdeToJdUt(solarTermJde(year, longitude));
}
