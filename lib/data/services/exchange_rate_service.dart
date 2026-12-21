import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../domain/engine/currency_catalog.dart';
import '../local/app_database.dart';

class FxQuote {
  final String currencyCode;

  /// How many Malaysian Ringgit (MYR) equal 1 unit of [currencyCode].
  final double myrPerUnit;
  final String provider;
  final DateTime fetchedAt;
  final DateTime rateUpdatedAt;
  final bool isCachedFallback;

  const FxQuote({
    required this.currencyCode,
    required this.myrPerUnit,
    required this.provider,
    required this.fetchedAt,
    required this.rateUpdatedAt,
    this.isCachedFallback = false,
  });

  int convertToMyrSen(double foreignAmount) =>
      CurrencyCatalog.convertToMyrSen(foreignAmount, myrPerUnit);

  String get formattedRate =>
      CurrencyCatalog.formatRate(currencyCode, myrPerUnit);

  String get sourceLabel =>
      isCachedFallback ? 'Cached · $provider' : 'Live · $provider';
}

class FxRatesSnapshot {
  /// Map of uppercase ISO currency code -> MYR per 1 unit of that currency.
  final Map<String, double> myrPerUnit;
  final String provider;
  final DateTime fetchedAt;
  final DateTime rateUpdatedAt;

  const FxRatesSnapshot({
    required this.myrPerUnit,
    required this.provider,
    required this.fetchedAt,
    required this.rateUpdatedAt,
  });
}

typedef FxHttpGet = Future<String> Function(Uri uri);

/// Fetches live currency exchange rates into MYR using free, keyless APIs:
///   1. Primary: ExchangeRate-API Open Access (160+ world currencies)
///   2. Fallback: Frankfurter API (European Central Bank rates)
///
/// Rates are cached in local SQLite (`exchange_rates_cache`) so conversions
/// keep working offline and avoid redundant network requests.
class ExchangeRateService {
  ExchangeRateService(
    this._db, {
    FxHttpGet? httpGet,
    Duration cacheTtl = const Duration(hours: 1),
    DateTime Function()? clock,
  }) : _httpGet = httpGet ?? _defaultHttpGet,
       _cacheTtl = cacheTtl,
       _clock = clock ?? DateTime.now;

  static final Uri openErApiUri = Uri.parse(
    'https://open.er-api.com/v6/latest/MYR',
  );
  static final Uri frankfurterUri = Uri.parse(
    'https://api.frankfurter.dev/v1/latest?base=MYR',
  );

  final AppDatabase _db;
  final FxHttpGet _httpGet;
  final Duration _cacheTtl;
  final DateTime Function() _clock;

  FxRatesSnapshot? _memory;
  Future<FxRatesSnapshot?>? _inFlight;

  static Future<String> _defaultHttpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 6));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }
      return await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 8));
    } finally {
      client.close(force: true);
    }
  }

  /// Returns a quote converting [currencyCode] into MYR, or `null` if neither
  /// live APIs nor the local cache have a rate for [currencyCode].
  Future<FxQuote?> getQuote(
    String currencyCode, {
    bool forceRefresh = false,
  }) async {
    final code = CurrencyCatalog.normalizeCode(currencyCode);
    final now = _clock();
    if (code == CurrencyCatalog.baseCurrency) {
      return FxQuote(
        currencyCode: CurrencyCatalog.baseCurrency,
        myrPerUnit: 1.0,
        provider: 'Base',
        fetchedAt: now,
        rateUpdatedAt: now,
      );
    }

    final snapshot = await _resolveSnapshot(
      requiredCode: code,
      forceRefresh: forceRefresh,
    );
    if (snapshot == null) return null;
    final rate = snapshot.snapshot.myrPerUnit[code];
    if (rate == null || !rate.isFinite || rate <= 0) return null;
    return FxQuote(
      currencyCode: code,
      myrPerUnit: rate,
      provider: snapshot.snapshot.provider,
      fetchedAt: snapshot.snapshot.fetchedAt,
      rateUpdatedAt: snapshot.snapshot.rateUpdatedAt,
      isCachedFallback: snapshot.isCachedFallback,
    );
  }

  /// Returns all known currency codes (combining common catalog + cached/live rates).
  Future<List<String>> getAvailableCurrencyCodes() async {
    final cached = _memory ?? await _loadFromDb();
    final set = <String>{
      for (final currency in CurrencyCatalog.common) currency.code,
      if (cached != null) ...cached.myrPerUnit.keys,
    };
    final sorted = set.toList()..sort();
    // Keep MYR and quick codes at the top in stable order.
    final quick = CurrencyCatalog.quickCodes.where(set.contains).toList();
    final rest = sorted.where((c) => !quick.contains(c)).toList();
    return [...quick, ...rest];
  }

  Future<FxRatesSnapshot?> getLatestRates({bool forceRefresh = false}) async {
    final resolved = await _resolveSnapshot(forceRefresh: forceRefresh);
    return resolved?.snapshot;
  }

  Future<FxRatesSnapshot?> refreshRates() => getLatestRates(forceRefresh: true);

  Future<({FxRatesSnapshot snapshot, bool isCachedFallback})?>
  _resolveSnapshot({String? requiredCode, bool forceRefresh = false}) async {
    final now = _clock();
    final cached = _memory ?? await _loadFromDb();
    if (cached != null) _memory = cached;

    final isFresh =
        cached != null && now.difference(cached.fetchedAt) <= _cacheTtl;
    final hasCode =
        requiredCode == null ||
        (cached?.myrPerUnit.containsKey(requiredCode) ?? false);

    if (!forceRefresh && isFresh && hasCode) {
      return (snapshot: cached, isCachedFallback: false);
    }

    final live = await _fetchLiveDeduped();
    if (live != null) {
      _memory = live;
      await _saveToDb(live);
      if (requiredCode == null || live.myrPerUnit.containsKey(requiredCode)) {
        return (snapshot: live, isCachedFallback: false);
      }
    }

    // Fall back to cached rate if live fetch failed or lacked a rare currency.
    if (cached != null &&
        (requiredCode == null || cached.myrPerUnit.containsKey(requiredCode))) {
      return (snapshot: cached, isCachedFallback: true);
    }
    return null;
  }

  Future<FxRatesSnapshot?> _fetchLiveDeduped() {
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = _fetchFromApis().whenComplete(() {
      _inFlight = null;
    });
    _inFlight = future;
    return future;
  }

  Future<FxRatesSnapshot?> _fetchFromApis() async {
    final primary = await _tryOpenErApi();
    if (primary != null) return primary;
    return _tryFrankfurter();
  }

  Future<FxRatesSnapshot?> _tryOpenErApi() async {
    try {
      final body = await _httpGet(openErApiUri);
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic> || json['result'] != 'success') {
        return null;
      }
      final rawRates = json['rates'];
      if (rawRates is! Map<String, dynamic>) return null;
      final rates = _invertFromMyrBase(rawRates);
      if (rates.length < 2) return null;
      final now = _clock();
      final updatedUnix = (json['time_last_update_unix'] as num?)?.toInt();
      final updatedAt =
          updatedUnix != null && updatedUnix > 0
              ? DateTime.fromMillisecondsSinceEpoch(
                updatedUnix * 1000,
                isUtc: true,
              ).toLocal()
              : now;
      return FxRatesSnapshot(
        myrPerUnit: rates,
        provider: 'ExchangeRate-API',
        fetchedAt: now,
        rateUpdatedAt: updatedAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<FxRatesSnapshot?> _tryFrankfurter() async {
    try {
      final body = await _httpGet(frankfurterUri);
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) return null;
      final rawRates = json['rates'];
      if (rawRates is! Map<String, dynamic>) return null;
      final rates = _invertFromMyrBase(rawRates);
      if (rates.length < 2) return null;
      final now = _clock();
      final dateStr = json['date'] as String?;
      final updatedAt =
          dateStr != null ? (DateTime.tryParse(dateStr) ?? now) : now;
      return FxRatesSnapshot(
        myrPerUnit: rates,
        provider: 'Frankfurter (ECB)',
        fetchedAt: now,
        rateUpdatedAt: updatedAt,
      );
    } catch (_) {
      return null;
    }
  }

  static Map<String, double> _invertFromMyrBase(Map<String, dynamic> rawRates) {
    final result = <String, double>{CurrencyCatalog.baseCurrency: 1.0};
    for (final entry in rawRates.entries) {
      final code = entry.key.trim().toUpperCase();
      if (code.length != 3) continue;
      final foreignPerMyr = (entry.value as num?)?.toDouble();
      if (foreignPerMyr == null || !foreignPerMyr.isFinite || foreignPerMyr <= 0) {
        continue;
      }
      result[code] =
          code == CurrencyCatalog.baseCurrency ? 1.0 : 1.0 / foreignPerMyr;
    }
    return result;
  }

  Future<FxRatesSnapshot?> _loadFromDb() async {
    try {
      final rows =
          await _db
              .customSelect('SELECT * FROM exchange_rates_cache')
              .get();
      if (rows.isEmpty) return null;
      final rates = <String, double>{CurrencyCatalog.baseCurrency: 1.0};
      var latestFetched = 0;
      var latestUpdated = 0;
      var provider = 'Cached';
      for (final row in rows) {
        final code = row.read<String>('currency_code').toUpperCase();
        final myrPerUnit = row.read<double>('myr_per_unit');
        if (!myrPerUnit.isFinite || myrPerUnit <= 0) continue;
        rates[code] = myrPerUnit;
        final fetched = row.read<int>('fetched_at');
        if (fetched >= latestFetched) {
          latestFetched = fetched;
          latestUpdated = row.read<int>('rate_updated_at');
          provider = row.read<String>('provider');
        }
      }
      if (rates.length < 2) return null;
      return FxRatesSnapshot(
        myrPerUnit: rates,
        provider: provider,
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(latestFetched),
        rateUpdatedAt: DateTime.fromMillisecondsSinceEpoch(latestUpdated),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveToDb(FxRatesSnapshot snapshot) async {
    try {
      await _db.transaction(() async {
        final fetchedMs = snapshot.fetchedAt.millisecondsSinceEpoch;
        final updatedMs = snapshot.rateUpdatedAt.millisecondsSinceEpoch;
        for (final entry in snapshot.myrPerUnit.entries) {
          await _db.customStatement(
            '''
            INSERT OR REPLACE INTO exchange_rates_cache (
              currency_code, myr_per_unit, provider, fetched_at, rate_updated_at
            ) VALUES (?, ?, ?, ?, ?)
          ''',
            [
              entry.key,
              entry.value,
              snapshot.provider,
              fetchedMs,
              updatedMs,
            ],
          );
        }
      });
    } catch (_) {
      // Never block conversion if cache persistence fails (e.g. closed DB).
    }
  }
}
