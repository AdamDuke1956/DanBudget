import 'package:intl/intl.dart';

class SupportedCurrency {
  final String code;
  final String symbol;
  final String name;
  final int decimalDigits;

  const SupportedCurrency({
    required this.code,
    required this.symbol,
    required this.name,
    this.decimalDigits = 2,
  });
}

abstract final class CurrencyCatalog {
  static const String baseCurrency = 'MYR';

  static const List<SupportedCurrency> common = [
    SupportedCurrency(code: 'MYR', symbol: 'RM', name: 'Malaysian Ringgit'),
    SupportedCurrency(code: 'USD', symbol: r'$', name: 'US Dollar'),
    SupportedCurrency(code: 'SGD', symbol: r'S$', name: 'Singapore Dollar'),
    SupportedCurrency(code: 'EUR', symbol: '€', name: 'Euro'),
    SupportedCurrency(code: 'GBP', symbol: '£', name: 'British Pound'),
    SupportedCurrency(
      code: 'JPY',
      symbol: '¥',
      name: 'Japanese Yen',
      decimalDigits: 0,
    ),
    SupportedCurrency(code: 'AUD', symbol: r'A$', name: 'Australian Dollar'),
    SupportedCurrency(code: 'THB', symbol: '฿', name: 'Thai Baht'),
    SupportedCurrency(
      code: 'IDR',
      symbol: 'Rp',
      name: 'Indonesian Rupiah',
      decimalDigits: 0,
    ),
    SupportedCurrency(code: 'CNY', symbol: '¥', name: 'Chinese Yuan'),
    SupportedCurrency(
      code: 'KRW',
      symbol: '₩',
      name: 'South Korean Won',
      decimalDigits: 0,
    ),
    SupportedCurrency(code: 'HKD', symbol: r'HK$', name: 'Hong Kong Dollar'),
    SupportedCurrency(
      code: 'TWD',
      symbol: r'NT$',
      name: 'New Taiwan Dollar',
      decimalDigits: 0,
    ),
    SupportedCurrency(
      code: 'VND',
      symbol: '₫',
      name: 'Vietnamese Dong',
      decimalDigits: 0,
    ),
    SupportedCurrency(code: 'PHP', symbol: '₱', name: 'Philippine Peso'),
    SupportedCurrency(code: 'INR', symbol: '₹', name: 'Indian Rupee'),
    SupportedCurrency(code: 'CAD', symbol: r'C$', name: 'Canadian Dollar'),
    SupportedCurrency(code: 'CHF', symbol: 'CHF', name: 'Swiss Franc'),
    SupportedCurrency(code: 'NZD', symbol: r'NZ$', name: 'New Zealand Dollar'),
    SupportedCurrency(code: 'AED', symbol: 'AED', name: 'UAE Dirham'),
    SupportedCurrency(code: 'SAR', symbol: 'SAR', name: 'Saudi Riyal'),
    SupportedCurrency(code: 'BND', symbol: r'B$', name: 'Brunei Dollar'),
    SupportedCurrency(code: 'QAR', symbol: 'QAR', name: 'Qatari Riyal'),
    SupportedCurrency(code: 'KWD', symbol: 'KWD', name: 'Kuwaiti Dinar'),
    SupportedCurrency(code: 'BHD', symbol: 'BHD', name: 'Bahraini Dinar'),
    SupportedCurrency(code: 'OMR', symbol: 'OMR', name: 'Omani Rial'),
    SupportedCurrency(code: 'SEK', symbol: 'kr', name: 'Swedish Krona'),
    SupportedCurrency(code: 'NOK', symbol: 'kr', name: 'Norwegian Krone'),
    SupportedCurrency(code: 'DKK', symbol: 'kr', name: 'Danish Krone'),
    SupportedCurrency(code: 'PLN', symbol: 'zł', name: 'Polish Zloty'),
    SupportedCurrency(code: 'TRY', symbol: '₺', name: 'Turkish Lira'),
    SupportedCurrency(code: 'ZAR', symbol: 'R', name: 'South African Rand'),
    SupportedCurrency(code: 'BRL', symbol: r'R$', name: 'Brazilian Real'),
    SupportedCurrency(code: 'MXN', symbol: r'$', name: 'Mexican Peso'),
    SupportedCurrency(code: 'CZK', symbol: 'Kč', name: 'Czech Koruna'),
    SupportedCurrency(
      code: 'HUF',
      symbol: 'Ft',
      name: 'Hungarian Forint',
      decimalDigits: 0,
    ),
    SupportedCurrency(code: 'ILS', symbol: '₪', name: 'Israeli Shekel'),
    SupportedCurrency(code: 'PKR', symbol: 'Rs', name: 'Pakistani Rupee'),
    SupportedCurrency(code: 'BDT', symbol: '৳', name: 'Bangladeshi Taka'),
    SupportedCurrency(code: 'LKR', symbol: 'Rs', name: 'Sri Lankan Rupee'),
    SupportedCurrency(
      code: 'MMK',
      symbol: 'K',
      name: 'Myanmar Kyat',
      decimalDigits: 0,
    ),
    SupportedCurrency(
      code: 'KHR',
      symbol: '៛',
      name: 'Cambodian Riel',
      decimalDigits: 0,
    ),
    SupportedCurrency(
      code: 'LAK',
      symbol: '₭',
      name: 'Lao Kip',
      decimalDigits: 0,
    ),
    SupportedCurrency(code: 'NPR', symbol: 'Rs', name: 'Nepalese Rupee'),
    SupportedCurrency(code: 'EGP', symbol: 'E£', name: 'Egyptian Pound'),
    SupportedCurrency(code: 'NGN', symbol: '₦', name: 'Nigerian Naira'),
    SupportedCurrency(code: 'KES', symbol: 'KSh', name: 'Kenyan Shilling'),
    SupportedCurrency(code: 'ARS', symbol: r'$', name: 'Argentine Peso'),
    SupportedCurrency(
      code: 'CLP',
      symbol: r'$',
      name: 'Chilean Peso',
      decimalDigits: 0,
    ),
    SupportedCurrency(code: 'COP', symbol: r'$', name: 'Colombian Peso'),
    SupportedCurrency(code: 'RUB', symbol: '₽', name: 'Russian Ruble'),
    SupportedCurrency(code: 'UAH', symbol: '₴', name: 'Ukrainian Hryvnia'),
  ];

  static const List<String> quickCodes = [
    'MYR',
    'USD',
    'SGD',
    'EUR',
    'GBP',
    'JPY',
    'AUD',
    'THB',
    'IDR',
    'CNY',
    'KRW',
    'HKD',
    'TWD',
  ];

  static final Map<String, SupportedCurrency> _byCode = {
    for (final currency in common) currency.code: currency,
  };

  /// Unambiguous 3-letter ISO currency codes safe for case-insensitive matching
  /// in bank notification text (excludes English/Malay words like TRY, RON, ALL, TOP).
  static const Set<String> safeNotificationCodes = {
    'MYR',
    'USD',
    'SGD',
    'EUR',
    'GBP',
    'JPY',
    'AUD',
    'THB',
    'IDR',
    'CNY',
    'RMB',
    'KRW',
    'HKD',
    'TWD',
    'NTD',
    'VND',
    'PHP',
    'INR',
    'CAD',
    'CHF',
    'NZD',
    'AED',
    'SAR',
    'BND',
    'QAR',
    'KWD',
    'BHD',
    'OMR',
    'SEK',
    'NOK',
    'DKK',
    'PLN',
    'ZAR',
    'BRL',
    'MXN',
    'CZK',
    'HUF',
    'ILS',
    'PKR',
    'BDT',
    'LKR',
    'MMK',
    'KHR',
    'LAK',
    'NPR',
    'EGP',
    'NGN',
    'KES',
    'ARS',
    'CLP',
    'COP',
    'RUB',
    'UAH',
  };

  static SupportedCurrency info(String code) {
    final normalized = normalizeCode(code);
    return _byCode[normalized] ??
        SupportedCurrency(
          code: normalized,
          symbol: normalized,
          name: normalized,
        );
  }

  static String normalizeCode(String raw) {
    final trimmed = raw.trim();
    switch (trimmed.toUpperCase()) {
      case 'RM':
      case 'MYR':
        return 'MYR';
      case r'US$':
      case r'USD$':
      case r'$':
        return 'USD';
      case r'S$':
      case r'SG$':
        return 'SGD';
      case r'A$':
      case r'AU$':
        return 'AUD';
      case r'C$':
      case r'CA$':
        return 'CAD';
      case r'HK$':
        return 'HKD';
      case r'NT$':
      case 'NTD':
        return 'TWD';
      case r'NZ$':
        return 'NZD';
      case r'B$':
      case r'BN$':
        return 'BND';
      case '€':
        return 'EUR';
      case '£':
        return 'GBP';
      case '¥':
      case '￥':
      case 'JP¥':
        return 'JPY';
      case 'CN¥':
      case 'RMB':
        return 'CNY';
      case '₩':
        return 'KRW';
      case '฿':
        return 'THB';
      case '₹':
        return 'INR';
      case '₱':
        return 'PHP';
      case '₫':
        return 'VND';
      case 'RP':
      case 'RP.':
        return 'IDR';
      default:
        return trimmed.toUpperCase();
    }
  }

  static double? tryParseAmount(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    final val = double.tryParse(cleaned);
    if (val == null || val < 0 || !val.isFinite) return null;
    return val;
  }

  /// Converts [foreignAmount] to Malaysian sen using [myrPerUnit] (RM per 1 unit).
  static int convertToMyrSen(double foreignAmount, double myrPerUnit) {
    final sen = foreignAmount * myrPerUnit * 100;
    if (!sen.isFinite || sen <= 0) return 0;
    return sen.round();
  }

  static String formatAmount(double amount, String currencyCode) {
    final currency = info(currencyCode);
    final hasFraction = (amount - amount.truncateToDouble()).abs() > 0.0001;
    final digits =
        currency.decimalDigits == 0 && !hasFraction
            ? 0
            : 2;
    final prefix = currency.code == baseCurrency ? 'RM ' : '${currency.code} ';
    final formatter = NumberFormat.currency(
      locale: 'en_MY',
      symbol: prefix,
      decimalDigits: digits,
    );
    return formatter.format(amount);
  }

  /// Formats a human-readable exchange rate against MYR, scaling small units
  /// (e.g. JPY, KRW, IDR, VND) so the RM equivalent never displays as 0.00.
  static String formatRate(String currencyCode, double myrPerUnit) {
    final code = normalizeCode(currencyCode);
    if (code == baseCurrency) return '1 MYR = RM 1.00';
    if (myrPerUnit >= 0.1) {
      return '1 $code = RM ${myrPerUnit.toStringAsFixed(4)}';
    }
    if (myrPerUnit >= 0.01) {
      return '100 $code = RM ${(myrPerUnit * 100).toStringAsFixed(2)}';
    }
    if (myrPerUnit >= 0.001) {
      return '1,000 $code = RM ${(myrPerUnit * 1000).toStringAsFixed(2)}';
    }
    return '10,000 $code = RM ${(myrPerUnit * 10000).toStringAsFixed(2)}';
  }

  /// Appends original currency details to a transaction note if not already present.
  static String appendForeignTag(
    String note, {
    required String currencyCode,
    required double amount,
  }) {
    final code = normalizeCode(currencyCode);
    final trimmed = note.trim();
    if (code == baseCurrency) return trimmed;
    final tag = formatAmount(amount, code);
    if (trimmed.isEmpty) return tag;
    if (trimmed.toUpperCase().contains(code)) return trimmed;
    return '$trimmed ($tag)';
  }
}
