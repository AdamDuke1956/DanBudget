import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/pending_transaction_repository.dart';
import '../services/notification_capture_service.dart';
import 'database_providers.dart';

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
    if (!service.isSupportedPlatform) return 0;
    final repository = ref.read(pendingTransactionRepositoryProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final raw = await service.drainCapturedNotifications();
      if (raw.isEmpty) return 0;
      final count = await repository.ingestCapturedNotifications(raw);
      await service.acknowledgeCapturedNotifications();
      return count;
    });
    if (ref.mounted) state = result;
    return result.value ?? 0;
  }
}
