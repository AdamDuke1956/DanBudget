import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/pending_transaction_repository.dart';
import '../services/exchange_rate_service.dart';
import '../services/notification_capture_service.dart';
import 'database_providers.dart';

final exchangeRateServiceProvider = Provider<ExchangeRateService>(
  (ref) => ExchangeRateService(ref.watch(databaseProvider)),
);

final fxQuoteProvider = FutureProvider.family<FxQuote?, String>(
  (ref, currencyCode) =>
      ref.watch(exchangeRateServiceProvider).getQuote(currencyCode),
);

final pendingTransactionRepositoryProvider = Provider(
  (ref) => PendingTransactionRepository(ref.watch(databaseProvider)),
);

final notificationCaptureServiceProvider = Provider(
  (ref) => NotificationCaptureService(),
);

final pendingTransactionsStreamProvider = StreamProvider(
  (ref) =>
      ref
          .watch(pendingTransactionRepositoryProvider)
          .watchPendingTransactions(),
);

final pendingCountProvider = Provider<int>(
  (ref) => ref.watch(pendingTransactionsStreamProvider).value?.length ?? 0,
);

final merchantRulesStreamProvider = StreamProvider(
  (ref) => ref.watch(pendingTransactionRepositoryProvider).watchMerchantRules(),
);

final accountPackageLinksStreamProvider = StreamProvider(
  (ref) =>
      ref
          .watch(pendingTransactionRepositoryProvider)
          .watchAccountPackageLinks(),
);

final frequentExpensePresetsStreamProvider = StreamProvider(
  (ref) =>
      ref
          .watch(pendingTransactionRepositoryProvider)
          .watchFrequentExpensePresets(),
);

final recentInflowsStreamProvider = StreamProvider(
  (ref) => ref.watch(pendingTransactionRepositoryProvider).watchRecentInflows(),
);

final allInflowsStreamProvider = StreamProvider(
  (ref) => ref
      .watch(pendingTransactionRepositoryProvider)
      .watchRecentInflows(limit: -1),
);

final notificationSyncControllerProvider =
    NotifierProvider<NotificationSyncController, AsyncValue<int>>(
      NotificationSyncController.new,
    );

class NotificationSyncController extends Notifier<AsyncValue<int>> {
  Future<int> _tail = Future.value(0);

  @override
  AsyncValue<int> build() => const AsyncData(0);

  // Serialize drains so a resume and a sample injection cannot acknowledge
  // each other's batches. Each request gets a turn to pick up new arrivals.
  Future<int> syncNow() {
    _tail = _tail.then((_) => _sync());
    return _tail;
  }

  Future<int> _sync() async {
    if (!ref.mounted) return 0;
    final service = ref.read(notificationCaptureServiceProvider);
    final repository = ref.read(pendingTransactionRepositoryProvider);
    final fxService = ref.read(exchangeRateServiceProvider);
    if (!service.isSupportedPlatform) {
      try {
        await repository.refreshPendingForeignConversions(fxService);
      } catch (_) {}
      return 0;
    }
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final raw = await service.drainCapturedNotifications();
      var count = 0;
      if (raw.isNotEmpty) {
        count = await repository.ingestCapturedNotifications(
          raw,
          fxService: fxService,
        );
        await service.acknowledgeCapturedNotifications();
      }
      await repository.refreshPendingForeignConversions(fxService);
      return count;
    });
    if (ref.mounted) state = result;
    return result.value ?? 0;
  }
}
