import '../../core/utils/money.dart';
import 'currency_catalog.dart';
import 'malaysian_bank_app.dart';

enum DetectedDirection { expense, income, transfer }

class RawCapturedNotification {
  final String id;
  final String packageName;
  final String title;
  final String text;
  final DateTime timestamp;

  const RawCapturedNotification({
    required this.id,
    required this.packageName,
    required this.title,
    required this.text,
    required this.timestamp,
  });
}

class ParsedNotificationCandidate {
  final String sourcePackage;
  final String sourceAppName;
  final String rawTitle;
  final String rawText;
  final String merchant;

  /// Converted or native MYR amount in sen. May be `0` when [isForeignCurrency]
  /// is true and live FX conversion has not been applied yet.
  final int amountSen;
  final String currencyCode;
  final double? originalAmount;
  final double? bankFxRate;
  final DetectedDirection direction;
  final String suggestedCategoryId;
  final double confidence;
  final DateTime detectedAt;
  final String? toPackage;
  final String? sampleId;

  const ParsedNotificationCandidate({
    required this.sourcePackage,
    required this.sourceAppName,
    required this.rawTitle,
    required this.rawText,
    required this.merchant,
    required this.amountSen,
    this.currencyCode = CurrencyCatalog.baseCurrency,
    this.originalAmount,
    this.bankFxRate,
    required this.direction,
    required this.suggestedCategoryId,
    required this.confidence,
    required this.detectedAt,
    this.toPackage,
    this.sampleId,
  });

  bool get isForeignCurrency =>
      currencyCode != CurrencyCatalog.baseCurrency && originalAmount != null;

  String get fromPackage => sourcePackage;

  /// Uses the original currency and amount for foreign notifications so
  /// replays deduplicate cleanly even if live FX rates shift later.
  String get dedupKey {
    final minute = detectedAt.millisecondsSinceEpoch ~/ 60000;
    if (isForeignCurrency) {
      final minor = (originalAmount! * 100).round();
      return '$sourcePackage|$currencyCode:$minor|${direction.name}|$minute';
    }
    return '$sourcePackage|$amountSen|${direction.name}|$minute';
  }
}

class _ExtractedMoney {
  final String currencyCode;
  final double amount;
  final int start;
  final int end;
  final bool isBareDollar;
  final bool isSuffix;

  const _ExtractedMoney({
    required this.currencyCode,
    required this.amount,
    required this.start,
    required this.end,
    this.isBareDollar = false,
    this.isSuffix = false,
  });
}

abstract final class NotificationTransactionParser {
  static const _safeCodesPattern =
      r'RM|MYR|USD|SGD|EUR|GBP|JPY|AUD|THB|IDR|CNY|RMB|KRW|HKD|TWD|NTD|'
      r'VND|PHP|INR|CAD|CHF|NZD|AED|SAR|BND|QAR|KWD|BHD|OMR|SEK|NOK|DKK|'
      r'PLN|ZAR|BRL|MXN|CZK|HUF|ILS|PKR|BDT|LKR|MMK|KHR|LAK|NPR|EGP|NGN|'
      r'KES|ARS|CLP|COP|RUB|UAH';
  static const _numberPattern =
      r'(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?(?!\d|[.,]\d)';

  static final _ignore = RegExp(
    r'\b(?:otp|tac|verification code|one[- ]time password|secure2u approval|'
    r'approve|approval required|request(?:ed)?|pending|cancelled|canceled|'
    r'not successful|cashback offer|earn cashback|win up to|stand a chance|'
    r'login alert|new device|unsuccessful|failed|declined|'
    r'rejected|gagal|ditolak oleh bank|cashback up to|voucher|promo code|'
    r'limited time|refer a friend|apply now|get up to|discount)\b|'
    r'\b(?:win|enjoy)\s+(?:rm|myr|usd|sgd|\$)',
  );

  static final _rateClause = RegExp(
    r'(?:\b(?:exchange\s+rate|fx\s+rate|rate)[:\s]*)?'
    r'\b1(?:,000|00)?\s*(?:RM|MYR|[A-Z]{3})\s*=\s*'
    r'(?:RM|MYR|[A-Z]{3}|(?:US|S|A|C|HK|NT|NZ)?\$|[€£¥￥₩฿₹₱₫])?\s*'
    r'[\d.,]+(?:\s*(?:RM|MYR|[A-Z]{3}))?',
    caseSensitive: false,
  );

  static final _prefixCodeAmount = RegExp(
    r'\b(' + _safeCodesPattern + r'|Rp\.?)\s*(' + _numberPattern + r')',
    caseSensitive: false,
  );
  static final _prefixUpperTry = RegExp(
    r'\b(TRY)\s*(' + _numberPattern + r')',
  );
  static final _prefixSymbolAmount = RegExp(
    r'((?:US|USD|S|SG|A|AU|C|CA|HK|NT|NZ|B|BN)\$|(?:CN|JP)¥|(?<![A-Za-z])\$|[€£¥￥₩฿₹₱₫])\s*(' +
        _numberPattern +
        r')',
  );
  static final _suffixCodeAmount = RegExp(
    r'(?<![\d.,])(' + _numberPattern + r')\s+(' + _safeCodesPattern + r')\b',
    caseSensitive: false,
  );
  static final _suffixUpperTry = RegExp(
    r'(?<![\d.,])(' + _numberPattern + r')\s+(TRY)\b',
  );
  static final _anyAmount = RegExp(
    r'(?:\b(?:' +
        _safeCodesPattern +
        r'|Rp\.?)\s*' +
        _numberPattern +
        r'|\bTRY\s*' +
        _numberPattern +
        r'|(?:(?:US|USD|S|SG|A|AU|C|CA|HK|NT|NZ|B|BN)\$|(?:CN|JP)¥|(?<![A-Za-z])\$|[€£¥￥₩฿₹₱₫])\s*' +
        _numberPattern +
        r'(?:\s+(?:' +
        _safeCodesPattern +
        r'|TRY)\b)?|(?<![\d.,])' +
        _numberPattern +
        r'\s+(?:' +
        _safeCodesPattern +
        r'|TRY)\b)',
    caseSensitive: false,
  );

  static final _transfer = RegExp(
    r'\b(?:reload|top[ -]?up|tambah nilai|own account|transfer(?:red)? (?:rm\s*[\d.,]+ )?to (?:touch|tng))\b',
  );
  static final _income = RegExp(
    r'\b(?:received|credited|credit alert|refund(?:ed)?|deposited|incoming|money in|'
    r'diterima|menerima|dikreditkan|wang masuk|sent you|'
    r'you got (?:\$|€|£|¥|[a-z]{2,3}\s*\$?)\s*\d+|'
    r'(?:transferred|sent) (?:[\w$€£¥., ]{1,24}? )?(?:to you|(?:in)?to your account))\b',
  );
  // Some transfer receipts indicate direction only by naming the sender.
  static final _fromSender = RegExp(
    r'\b(?:duitnow|transfer|pindahan)\b.*\b(?:from|daripada)[: ]',
  );
  static final _outgoing = RegExp(
    r'\b(?:to|kepada|paid|payment|spent|debited|deducted|charged|scan\s*&\s*pay)\b|'
    r'from:? (?:your|my|account|a/c|savings|current)\b',
  );
  static final _expense = RegExp(
    r'\b(?:paid|spent|debited|debit alert|deducted|charged|purchase|payment|duitnow\s*qr|'
    r'qr\s*(?:pay|transaction)|scan\s*(?:&|and)\s*pay|imbas dan bayar|card transaction|'
    r'pos|bayaran|dibayar|pembelian|ditolak|toll|rfid|fpx)\b',
  );
  // Card descriptors can include punctuation, e.g. GOOGLE* or OPENAI *CHATGPT.
  // Bound the descriptor by MAE's card wording across both MYR and foreign amounts.
  static final _maybankCardMerchant = RegExp(
    r'\bspent\s+.{1,36}?\s+at\s+(.{1,120}?)\s+with your maybank\b',
    caseSensitive: false,
  );
  static final _merchant = RegExp(
    r'\b(?:at|to|from|di|kepada|daripada):?\s+\*?([a-z0-9][a-z0-9 *&\-\x27./]{0,60}?)'
    r'(?=(?:[\x27’]s bank islam malaysia account ending|\s+(?:on|via|using|with|ref(?:erence)?|successful(?:ly)?|was|is|at\s+\d|pada|to|kepada)\b|[.,!:(\n]|$))',
    caseSensitive: false,
  );
  static final _genericTitle = RegExp(
    r'^(?:(?:card |qr |duitnow )?(?:payment|transaction|transfer|purchase|reload|refund|bayaran|qr\s*pay|scan\s*(?:&|and)\s*pay|duitnow\s*qr|money in|money received)'
    r'(?: successful(?:ly)?| received| alert| notification| receipt| berjaya)?|mae|bimb(?: mobile)?|touch .?n go ewallet|wise|paypal)$',
    caseSensitive: false,
  );

  static String _normalizeSpaces(String value) => value
      .replaceAll(RegExp(r'[\u200b-\u200f\u2060\ufeff]'), '')
      .replaceAll(RegExp(r'[\s\u00a0\u202f]+'), ' ')
      .trim();

  static List<_ExtractedMoney> _extractAmounts(String originalMessage) {
    // Blank out explicit FX rate clauses ("1 USD = RM 4.20") so rate numbers
    // are never mistaken for transaction amounts.
    final scrubbed = originalMessage.replaceAllMapped(
      _rateClause,
      (m) => ' ' * (m.end - m.start),
    );
    final rawMatches = <_ExtractedMoney>[];

    void addMatch(
      RegExpMatch m, {
      required String currencyRaw,
      required String numberRaw,
      bool isBareDollar = false,
      bool isSuffix = false,
    }) {
      final value = CurrencyCatalog.tryParseAmount(numberRaw);
      if (value == null || value <= 0) return;
      rawMatches.add(
        _ExtractedMoney(
          currencyCode: CurrencyCatalog.normalizeCode(currencyRaw),
          amount: value,
          start: m.start,
          end: m.end,
          isBareDollar: isBareDollar,
          isSuffix: isSuffix,
        ),
      );
    }

    for (final m in _prefixCodeAmount.allMatches(scrubbed)) {
      addMatch(m, currencyRaw: m[1]!, numberRaw: m[2]!);
    }
    for (final m in _prefixUpperTry.allMatches(scrubbed)) {
      addMatch(m, currencyRaw: m[1]!, numberRaw: m[2]!);
    }
    for (final m in _prefixSymbolAmount.allMatches(scrubbed)) {
      addMatch(
        m,
        currencyRaw: m[1]!,
        numberRaw: m[2]!,
        isBareDollar: m[1] == r'$',
      );
    }
    for (final m in _suffixCodeAmount.allMatches(scrubbed)) {
      addMatch(m, currencyRaw: m[2]!, numberRaw: m[1]!, isSuffix: true);
    }
    for (final m in _suffixUpperTry.allMatches(scrubbed)) {
      addMatch(m, currencyRaw: m[2]!, numberRaw: m[1]!, isSuffix: true);
    }

    rawMatches.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      // Prefer explicit ISO/prefix matches over bare '$' on ties.
      return (b.end - b.start).compareTo(a.end - a.start);
    });

    // Collapse overlapping matches (e.g. "$12.99 USD" or "$12.99 AUD").
    final deduped = <_ExtractedMoney>[];
    for (final candidate in rawMatches) {
      final overlapIndex = deduped.indexWhere(
        (existing) =>
            candidate.start < existing.end && existing.start < candidate.end,
      );
      if (overlapIndex == -1) {
        deduped.add(candidate);
        continue;
      }
      final existing = deduped[overlapIndex];
      // When bare "$" overlaps a trailing ISO code ("$12.99 AUD" / "$12.99 SGD"),
      // the trailing ISO code is more specific than "$".
      if (existing.isBareDollar && candidate.isSuffix) {
        deduped[overlapIndex] = _ExtractedMoney(
          currencyCode: candidate.currencyCode,
          amount: existing.amount,
          start: existing.start,
          end: candidate.end > existing.end ? candidate.end : existing.end,
        );
      }
    }
    return deduped;
  }

  static ParsedNotificationCandidate? parse(RawCapturedNotification raw) {
    final app = MalaysianBankApp.byPackage(raw.packageName);
    if (app == null) return null;
    final originalMessage = _normalizeSpaces('${raw.title} ${raw.text}');
    final message = originalMessage.toLowerCase();
    if (_ignore.hasMatch(message)) return null;

    final amounts = _extractAmounts(originalMessage);
    if (amounts.isEmpty) return null;

    final myrMatch =
        amounts
            .where((a) => a.currencyCode == CurrencyCatalog.baseCurrency)
            .firstOrNull;
    final foreignMatch =
        amounts
            .where((a) => a.currencyCode != CurrencyCatalog.baseCurrency)
            .firstOrNull;

    final int amountSen;
    final String currencyCode;
    final double? originalAmount;
    final double? bankFxRate;

    if (myrMatch != null && foreignMatch != null) {
      // Bank already reported both the exact billed MYR and the foreign amount
      // (e.g. "USD 20.00 (RM 84.50)"). Trust the exact bank MYR charge.
      amountSen = Money.fromRinggit(myrMatch.amount).sen;
      if (amountSen <= 0) return null;
      currencyCode = foreignMatch.currencyCode;
      originalAmount = foreignMatch.amount;
      bankFxRate = myrMatch.amount / foreignMatch.amount;
    } else if (myrMatch != null) {
      amountSen = Money.fromRinggit(myrMatch.amount).sen;
      if (amountSen <= 0) return null;
      currencyCode = CurrencyCatalog.baseCurrency;
      originalAmount = null;
      bankFxRate = null;
    } else {
      final foreign = foreignMatch!;
      amountSen = 0;
      currencyCode = foreign.currencyCode;
      originalAmount = foreign.amount;
      bankFxRate = null;
    }

    final DetectedDirection direction;
    if (_transfer.hasMatch(message)) {
      direction = DetectedDirection.transfer;
    } else if (_income.hasMatch(message) ||
        (_fromSender.hasMatch(message) && !_outgoing.hasMatch(message))) {
      direction = DetectedDirection.income;
    } else if (_expense.hasMatch(message) ||
        RegExp(
          r'\b(?:transfer(?:red)?|sent|duitnow)\b.*\bto[: ]',
        ).hasMatch(message) ||
        RegExp(
          r'transaction (?:receipt|successful)',
          caseSensitive: false,
        ).hasMatch(raw.title)) {
      direction = DetectedDirection.expense;
    } else {
      return null;
    }

    final merchant = _extractMerchant(raw, app);
    final suggestion = suggestCategoryId('$merchant $message');
    return ParsedNotificationCandidate(
      sourcePackage: raw.packageName,
      sourceAppName: app.shortName,
      rawTitle: raw.title,
      rawText: raw.text,
      merchant: merchant,
      amountSen: amountSen,
      currencyCode: currencyCode,
      originalAmount: originalAmount,
      bankFxRate: bankFxRate,
      direction: direction,
      suggestedCategoryId: suggestion.categoryId,
      confidence: suggestion.confidence,
      detectedAt: raw.timestamp,
      sampleId: raw.id.startsWith('sample:') ? raw.id : null,
    );
  }

  static String _extractMerchant(
    RawCapturedNotification raw,
    MalaysianBankApp app,
  ) {
    if (raw.packageName == 'com.maybank2u.life') {
      final card = _maybankCardMerchant.firstMatch(
        _normalizeSpaces(raw.text),
      );
      if (card != null) return card[1]!.trim();
    }

    String clean(String value) =>
        value
            .replaceFirst(RegExp(r'\s+#?\d{6,}$'), '')
            .replaceFirst(RegExp(r'[\s.,!:\-]+$'), '')
            .trim();
    for (final match in _merchant.allMatches(raw.text.trim())) {
      final name = clean(match[1]!);
      if (name.isNotEmpty &&
          !RegExp(
            r'^(?:you|your account|my account)$',
            caseSensitive: false,
          ).hasMatch(name) &&
          !_anyAmount.hasMatch(name) &&
          !RegExp(r'^\d+$').hasMatch(name)) {
        return name;
      }
    }
    final title = clean(raw.title.replaceAll(_anyAmount, ''));
    return title.isEmpty ||
            _genericTitle.hasMatch(title) ||
            title.toLowerCase() == 'maybank2u: funds received'
        ? app.shortName
        : title;
  }

  static String normalizeMerchantKey(String merchant) =>
      merchant
          .toLowerCase()
          .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), '')
          .trim()
          .replaceFirst(RegExp(r'\d{4,}$'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

  static final _categories = <String, RegExp>{
    'toll': RegExp(r'\b(toll|tol|rfid|plus highway|smarttag|smart tag)\b'),
    'petrol': RegExp(
      r'\b(petrol|petronas|petron|shell|bhp|bhpetrol|caltex|setel|fuel|diesel|minyak)\b',
    ),
    'transit': RegExp(
      r'\b(mrt|lrt|ktm|my50|rapidkl|rapid kl|prasarana|grabcar|grab ride|uber|bus|train|parking)\b',
    ),
    'groceries': RegExp(
      r'\b(groceries|grocery|lotus|jaya grocer|aeon big|mydin|99 speed ?mart|village grocer|pasar|supermarket|lawson|7-eleven|familymart)\b',
    ),
    'hangout': RegExp(
      r'\b(zus|coffee|kopi|starbucks|cafe|tealive|chatime|kenangan|gigi coffee|ya kun)\b',
    ),
    'food': RegExp(
      r'\b(nasi|lemak|makan|restoran|restaurant|food|grabfood|foodpanda|lunch|dinner|breakfast|roti|mamak|kfc|mcd|mcdonalds?|burger|ayam|mee|supper|toast)\b',
    ),
    'bills': RegExp(
      r'\b(bills?|bil|tnb|air selangor|unifi|maxis|celcom|digi|celcomdigi|u mobile|internet|electricity|utilities|rent|sewa)\b',
    ),
    'entertainment': RegExp(
      r'\b(netflix|spotify|disney|youtube|cinema|gsc|tgv|movie|steam|playstation|xbox|nintendo|twitch|openai|chatgpt|claude|anthropic|cursor|github|google\s*\*\s*silver palace|in[ -]game purchase)\b',
    ),
    'giving': RegExp(r'\b(zakat|sedekah|derma|donation|charity|wakaf|infaq)\b'),
    'savings': RegExp(r'\b(asb|asn|asnb|tabung haji|savings|simpanan|sspn)\b'),
    'shopping': RegExp(
      r'\b(shopee|lazada|tiktok shop|amazon|aliexpress|temu|shopping|uniqlo|watsons|guardian|bookstore|mr diy|ikea)\b',
    ),
  };

  static ({String categoryId, double confidence}) suggestCategoryId(
    String text,
  ) {
    final normalized = text.toLowerCase();
    for (final entry in _categories.entries) {
      if (entry.value.hasMatch(normalized)) {
        return (categoryId: entry.key, confidence: 0.8);
      }
    }
    return (categoryId: 'other', confidence: 0.35);
  }

  // Match both ends of the observed DuitNow formats. An amount and a
  // timestamp alone cannot distinguish a transfer from unrelated spending.
  static String? duitNowRoute(String package, String text) {
    final body = text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    switch (package) {
      case 'com.maybank2u.life':
        if (RegExp(r'\breceived\b.*\bref:\s*\d{8}tngdmynb').hasMatch(body)) {
          return 'tng-mae';
        }
        final sent = RegExp(
          r'\btransferred\b.*\bbank islam malaysia account ending \*+(\d{4})\b',
        ).firstMatch(body);
        return sent == null ? null : 'mae-bimb-${sent[1]}';
      case 'com.bankislam.bimbmobile':
        final received = RegExp(
          r'\breceived from \*?maybank berhad via duitnow transfer to account \*+(\d{4})\b',
        ).firstMatch(body);
        return received == null ? null : 'mae-bimb-${received[1]}';
      case 'my.com.tngdigital.ewallet':
        return RegExp(
              r'\byou have successfully transferred (?:rm|myr)\s*[\d.,]+ to\b',
            ).hasMatch(body)
            ? 'tng-mae'
            : null;
      default:
        return null;
    }
  }

  static List<ParsedNotificationCandidate> pairReloadTransfers(
    List<ParsedNotificationCandidate> items,
  ) {
    final wallets =
        items
            .where(
              (item) =>
                  !item.isForeignCurrency &&
                  item.amountSen > 0 &&
                  MalaysianBankApp.byPackage(item.sourcePackage)?.accountType ==
                      'ewallet' &&
                  item.direction != DetectedDirection.expense,
            )
            .toList();
    final pairs = <ParsedNotificationCandidate, ParsedNotificationCandidate>{};
    for (final bank in items) {
      if (bank.isForeignCurrency ||
          bank.amountSen <= 0 ||
          bank.direction == DetectedDirection.income ||
          duitNowRoute(bank.sourcePackage, bank.rawText) != null ||
          MalaysianBankApp.byPackage(bank.sourcePackage)?.accountType !=
              'bank') {
        continue;
      }
      Duration gap(ParsedNotificationCandidate item) =>
          item.detectedAt.difference(bank.detectedAt).abs();
      final matches =
          wallets
              .where(
                (item) =>
                    (item.sampleId == null) == (bank.sampleId == null) &&
                    item.amountSen == bank.amountSen &&
                    gap(item) <= const Duration(minutes: 3),
              )
              .toList()
            ..sort((a, b) => gap(a).compareTo(gap(b)));
      if (matches.isEmpty) continue;
      final wallet = matches.first;
      wallets.remove(wallet);
      pairs[bank] = ParsedNotificationCandidate(
        sourcePackage: bank.sourcePackage,
        sourceAppName: bank.sourceAppName,
        toPackage: wallet.sourcePackage,
        rawTitle: bank.rawTitle,
        rawText: '${bank.rawText}\n${wallet.rawTitle} · ${wallet.rawText}',
        merchant: 'Reload ${wallet.sourceAppName}',
        amountSen: bank.amountSen,
        direction: DetectedDirection.transfer,
        suggestedCategoryId: 'other',
        confidence: 0.95,
        detectedAt: bank.detectedAt,
        sampleId: bank.sampleId,
      );
    }
    return [
      for (final item in items)
        if (item.isForeignCurrency ||
            MalaysianBankApp.byPackage(item.sourcePackage)?.accountType !=
                'ewallet' ||
            item.direction == DetectedDirection.expense ||
            wallets.contains(item))
          pairs[item] ?? item,
    ];
  }
}
