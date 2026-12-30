import 'dart:math';

import 'package:intl/intl.dart';

import '../l10n/app_strings.dart';

class AppFormatters {
  AppFormatters._();

  static String currency(
    double value,
    AppLanguage lang, {
    bool showSign = false,
  }) {
    final locale = lang.isTr ? 'tr_TR' : 'en_US';
    final fmt = NumberFormat.currency(
      locale: locale,
      symbol: '₺',
      decimalDigits: 2,
    );
    final formatted = fmt.format(value.abs());
    if (value < -0.004) {
      return '-$formatted';
    }
    if (showSign && value > 0.004) {
      return '+$formatted';
    }
    return formatted;
  }

  static String compactCurrency(double value, AppLanguage lang) {
    final locale = lang.isTr ? 'tr_TR' : 'en_US';
    final abs = value.abs();
    if (abs >= 1000000) {
      final n = NumberFormat('#,##0.1', locale).format(value / 1000000);
      return '₺${n}M';
    }
    if (abs >= 10000) {
      final n = NumberFormat('#,##0.1', locale).format(value / 1000);
      return '₺${n}B';
    }
    return currency(value, lang);
  }

  static String quantity(double qty, [String? unit]) {
    final isWhole = (qty - qty.roundToDouble()).abs() < 0.001;
    final numStr = isWhole ? qty.round().toString() : qty.toStringAsFixed(2);
    return unit != null && unit.isNotEmpty ? '$numStr $unit' : numStr;
  }

  static String percent(double value) {
    return '%${value.toStringAsFixed(1)}';
  }

  static String date(DateTime dt, AppLanguage lang) {
    final pattern = lang.isTr ? 'dd.MM.yyyy' : 'MMM dd, yyyy';
    final locale = lang.isTr ? 'tr_TR' : 'en_US';
    return DateFormat(pattern, locale).format(dt);
  }

  static String dateTime(DateTime dt, AppLanguage lang) {
    final pattern = lang.isTr ? 'dd.MM.yyyy HH:mm' : 'MMM dd, yyyy HH:mm';
    final locale = lang.isTr ? 'tr_TR' : 'en_US';
    return DateFormat(pattern, locale).format(dt);
  }

  static String shortDayMonth(DateTime dt, AppLanguage lang) {
    final pattern = lang.isTr ? 'dd MMM' : 'MMM dd';
    final locale = lang.isTr ? 'tr_TR' : 'en_US';
    return DateFormat(pattern, locale).format(dt);
  }

  /// Generates a valid 13-digit EAN-13 barcode with Turkish GS1 prefix (869) and modulo-10 check digit.
  static String generateValidEan13() {
    final rng = Random();
    final buffer = StringBuffer('869');
    for (int i = 0; i < 9; i++) {
      buffer.write(rng.nextInt(10));
    }
    final first12 = buffer.toString();
    int sum = 0;
    for (int i = 0; i < 12; i++) {
      final digit = int.parse(first12[i]);
      sum += (i.isEven) ? digit : digit * 3;
    }
    final checkDigit = (10 - (sum % 10)) % 10;
    return '$first12$checkDigit';
  }

  static double parseDouble(String raw, [double fallback = 0.0]) {
    final normalized = raw.trim().replaceAll(' ', '').replaceAll(',', '.');
    return double.tryParse(normalized) ?? fallback;
  }
}
