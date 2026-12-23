import '../../data/local/app_database.dart';

/// Classifies recurring monthly necessities/bills versus finite debt/loan commitments.
abstract final class CommitmentClassifier {
  static final RegExp _debtPattern = RegExp(
    r'\b(?:'
    r'loan|pinjaman|ptptn|mara|spaylater|s-?loan|credit\s+card|'
    r'hire\s+purchase|instalments?|installments?|financing|hutang|'
    r'bnpl|atome|paylater|mortgage|car|myvi|bezza|axia'
    r')\b',
    caseSensitive: false,
  );

  static final RegExp _necessityPattern = RegExp(
    r'\b(?:'
    r'my50|rapidkl|mrt|lrt|transit\s+pass|commute\s+pass|monthly\s+pass|'
    r'internet|broadband|wi-?fi|unifi|fibre|fiber|maxis|celcom(?:\s*digi)?|'
    r'digi|u\s*mobile|hotlink|yes\s+5g|mobile\s+plan|data\s+plan|telco|'
    r'phone\s+bill|postpaid|prepaid|tnb|electricity|water\s+bill|'
    r'air\s+selangor|indah\s+water|syabas|utilities|rent|sewa|'
    r'maintenance\s+fee|netflix|spotify|icloud|youtube|gym|takaful|'
    r'insurance|medical\s+card|subscriptions?'
    r')\b',
    caseSensitive: false,
  );

  /// Returns `true` when [type] represents a recurring monthly bill/necessity.
  static bool isRecurringBillType(String type) =>
      type.trim().toLowerCase() == 'bill';

  /// Detects recurring monthly essentials (e.g. My50 Pass, Monthly Internet Pass)
  /// while excluding titles that explicitly indicate a loan, financing, or debt.
  static bool isLikelyRecurringNecessity(String title) {
    final normalized = title.trim();
    if (normalized.isEmpty) return false;
    if (_debtPattern.hasMatch(normalized)) return false;
    return _necessityPattern.hasMatch(normalized);
  }

  /// Returns `true` only for legacy `other` commitments whose title indicates
  /// a recurring monthly necessity rather than a finite debt/loan.
  static bool shouldAutoConvertLegacyCommitment(CommitmentsTableData c) =>
      c.type.trim().toLowerCase() == 'other' &&
      isLikelyRecurringNecessity(c.title);
}
