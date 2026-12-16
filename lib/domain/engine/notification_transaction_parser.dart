import '../../core/utils/money.dart';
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
  final int amountSen;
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
    required this.direction,
    required this.suggestedCategoryId,
    required this.confidence,
    required this.detectedAt,
    this.toPackage,
    this.sampleId,
  });

  String get fromPackage => sourcePackage;
  String get dedupKey =>
      '$sourcePackage|$amountSen|${direction.name}|${detectedAt.millisecondsSinceEpoch ~/ 60000}';
}

abstract final class NotificationTransactionParser {
  static final _ignore = RegExp(
    r'\b(?:otp|tac|verification code|one[- ]time password|secure2u approval|'
    r'approve|approval required|request(?:ed)?|pending|cancelled|canceled|'
    r'not successful|cashback offer|earn cashback|win up to|stand a chance|'
    r'login alert|new device|unsuccessful|failed|declined|'
    r'rejected|gagal|ditolak oleh bank|cashback up to|voucher|promo code|'
    r'limited time|refer a friend|apply now|get up to|discount)\b|\b(?:win|enjoy) rm',
  );
  static final _amount = RegExp(
    r'\b(?:rm|myr)\s*((?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?)(?!\d|[.,]\d)',
    caseSensitive: false,
  );
  static final _transfer = RegExp(
    r'\b(?:reload|top[ -]?up|tambah nilai|own account|transfer(?:red)? (?:rm\s*[\d.,]+ )?to (?:touch|tng))\b',
  );
  static final _income = RegExp(
    r'\b(?:received|credited|credit alert|refund(?:ed)?|deposited|incoming|money in|'
    r'diterima|menerima|dikreditkan|wang masuk|sent you|you got (?:rm|myr)\s*\d+|'
    r'(?:transferred|sent) (?:(?:rm|myr)\s*[\d.,]+ )?(?:to you|(?:in)?to your account))\b',
  );
  // Some transfer receipts indicate direction only by naming the sender.
  static final _fromSender = RegExp(
    r'\b(?:duitnow|transfer|pindahan)\b.*\b(?:from|daripada)[: ]',
  );
  static final _outgoing = RegExp(
    r'\b(?:to|kepada|paid|payment|spent|debited|deducted|scan\s*&\s*pay)\b|'
    r'from:? (?:your|my|account|a/c|savings|current)\b',
  );
  static final _expense = RegExp(
    r'\b(?:paid|spent|debited|debit alert|deducted|purchase|payment|duitnow\s*qr|'
    r'qr\s*(?:pay|transaction)|scan\s*(?:&|and)\s*pay|imbas dan bayar|card transaction|'
    r'pos|bayaran|dibayar|pembelian|ditolak|toll|rfid|fpx)\b',
  );
  // Card descriptors can include punctuation, e.g. GOOGLE* followed by
  // a product name. Bound the descriptor by MAE's card wording.
  static final _maybankCardMerchant = RegExp(
    r'\bspent\s+(?:rm|myr)\s*[\d.,]+\s+at\s+(.{1,120}?)\s+with your maybank\b',
    caseSensitive: false,
  );
  static final _merchant = RegExp(
    r'\b(?:at|to|from|di|kepada|daripada):?\s+\*?([a-z0-9][a-z0-9 &\-\x27./]{0,60}?)'
    r'(?=(?:[\x27’]s bank islam malaysia account ending|\s+(?:on|via|using|with|ref(?:erence)?|successful(?:ly)?|was|is|at\s+\d|pada|to|kepada)\b|[.,!:(\n]|$))',
    caseSensitive: false,
  );
  static final _genericTitle = RegExp(
    r'^(?:(?:card |qr |duitnow )?(?:payment|transaction|transfer|purchase|reload|refund|bayaran|qr\s*pay|scan\s*(?:&|and)\s*pay|duitnow\s*qr|money in)'
    r'(?: successful(?:ly)?| received| alert| notification| receipt| berjaya)?|mae|bimb(?: mobile)?|touch .?n go ewallet)$',
    caseSensitive: false,
  );

  static ParsedNotificationCandidate? parse(RawCapturedNotification raw) {
    final app = MalaysianBankApp.byPackage(raw.packageName);
    if (app == null) return null;
    final message = '${raw.title} ${raw.text}'
        .toLowerCase()
        .replaceAll(RegExp(r'[\u200b-\u200f\u2060\ufeff]'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (_ignore.hasMatch(message)) return null;
    final match = _amount.firstMatch(message);
    if (match == null) return null;
    final amount = Money.tryParse(match[1]!)?.sen;
    if (amount == null || amount <= 0) return null;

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
      amountSen: amount,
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
        raw.text.replaceAll(RegExp(r'\s+'), ' '),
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
          !_amount.hasMatch(name) &&
          !RegExp(r'^\d+$').hasMatch(name)) {
        return name;
      }
    }
    final title = clean(raw.title.replaceAll(_amount, ''));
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
      r'\b(mrt|lrt|ktm|my50|rapidkl|rapid kl|prasarana|grabcar|grab ride|bus|train|parking)\b',
    ),
    'groceries': RegExp(
      r'\b(groceries|grocery|lotus|jaya grocer|aeon big|mydin|99 speed ?mart|village grocer|pasar|supermarket)\b',
    ),
    'hangout': RegExp(
      r'\b(zus|coffee|kopi|starbucks|cafe|tealive|chatime|kenangan|gigi coffee)\b',
    ),
    'food': RegExp(
      r'\b(nasi|lemak|makan|restoran|restaurant|food|grabfood|foodpanda|lunch|dinner|breakfast|roti|mamak|kfc|mcd|mcdonalds?|burger|ayam|mee|supper)\b',
    ),
    'bills': RegExp(
      r'\b(bills?|bil|tnb|air selangor|unifi|maxis|celcom|digi|celcomdigi|u mobile|internet|electricity|utilities|rent|sewa)\b',
    ),
    'entertainment': RegExp(
      r'\b(netflix|spotify|disney|youtube|cinema|gsc|tgv|movie|steam|google\s*\*\s*silver palace|in[ -]game purchase)\b',
    ),
    'giving': RegExp(r'\b(zakat|sedekah|derma|donation|charity|wakaf|infaq)\b'),
    'savings': RegExp(r'\b(asb|asn|asnb|tabung haji|savings|simpanan|sspn)\b'),
    'shopping': RegExp(
      r'\b(shopee|lazada|tiktok shop|shopping|uniqlo|watsons|guardian|bookstore|mr diy|ikea)\b',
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
                  MalaysianBankApp.byPackage(item.sourcePackage)?.accountType ==
                      'ewallet' &&
                  item.direction != DetectedDirection.expense,
            )
            .toList();
    final pairs = <ParsedNotificationCandidate, ParsedNotificationCandidate>{};
    for (final bank in items) {
      if (bank.direction == DetectedDirection.income ||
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
        if (MalaysianBankApp.byPackage(item.sourcePackage)?.accountType !=
                'ewallet' ||
            item.direction == DetectedDirection.expense ||
            wallets.contains(item))
          pairs[item] ?? item,
    ];
  }
}
