import 'package:intl/intl.dart';

/// Money is stored throughout the app as an **integer number of minor units**
/// (cents, pence, etc.) to avoid floating-point rounding errors. This helper is
/// the single place that converts between minor units and human-readable /
/// user-entered major-unit strings.
class Money {
  const Money._();

  /// Number of decimal digits a currency uses (2 for USD/EUR/GBP, 0 for JPY…).
  static int decimalDigits(String currencyCode) {
    return NumberFormat.simpleCurrency(name: currencyCode).decimalDigits ?? 2;
  }

  /// Minor units per major unit for [currencyCode] (100 for USD, 1 for JPY…).
  static int minorPerMajor(String currencyCode) {
    var factor = 1;
    for (var i = 0; i < decimalDigits(currencyCode); i++) {
      factor *= 10;
    }
    return factor;
  }

  /// Formats [minor] units of [currencyCode] as a localized currency string,
  /// e.g. 1234 + "USD" -> "$12.34".
  static String format(int minor, String currencyCode, {String? locale}) {
    final fmt = NumberFormat.simpleCurrency(locale: locale, name: currencyCode);
    final major = minor / minorPerMajor(currencyCode);
    return fmt.format(major);
  }

  /// Renders [minor] units as a plain, un-symboled decimal string suitable for
  /// an editable amount field, e.g. 1234 + "USD" -> "12.34", 500 + "JPY" -> "500".
  static String editString(int minor, String currencyCode) {
    final digits = decimalDigits(currencyCode);
    final major = minor / minorPerMajor(currencyCode);
    return major.toStringAsFixed(digits);
  }

  /// Parses a user-entered major-unit string (e.g. "12.34") into minor units,
  /// rounding to the currency's precision. Returns null if [input] is not a
  /// valid non-negative number.
  static int? tryParseToMinor(String input, String currencyCode) {
    final cleaned = input.trim().replaceAll(',', '');
    if (cleaned.isEmpty) return null;
    final major = double.tryParse(cleaned);
    if (major == null || major.isNaN || major.isInfinite || major < 0) {
      return null;
    }
    return (major * minorPerMajor(currencyCode)).round();
  }
}
