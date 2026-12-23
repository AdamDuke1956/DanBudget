import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/services/exchange_rate_service.dart';
import '../../../domain/engine/currency_catalog.dart';
import '../../home/widgets/pending_triage_sheet.dart';

class NotificationSettings extends ConsumerStatefulWidget {
  const NotificationSettings({super.key});

  @override
  ConsumerState<NotificationSettings> createState() =>
      _NotificationSettingsState();
}

class _NotificationSettingsState extends ConsumerState<NotificationSettings>
    with WidgetsBindingObserver {
  bool _enabled = false;
  bool _granted = false;
  bool _connected = false;
  bool _unrestricted = false;
  bool _busy = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final service = ref.read(notificationCaptureServiceProvider);
    if (!service.isSupportedPlatform) return;
    final enabled = await service.isCaptureEnabled();
    final granted = await service.isPermissionGranted();
    final connected = await service.isListenerConnected();
    final unrestricted = await service.isBatteryOptimizationIgnored();
    if (!mounted) return;
    setState(() {
      _enabled = enabled;
      _granted = granted;
      _connected = connected;
      _unrestricted = unrestricted;
      _loaded = true;
    });
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _openSettings({bool battery = false}) async {
    SoundFx.play(Sfx.tap);
    final service = ref.read(notificationCaptureServiceProvider);
    final opened =
        battery
            ? await service.openBatteryOptimizationSettings()
            : await service.openListenerSettings();
    if (!opened) _message('Couldn’t open Android settings.');
  }

  Future<void> _toggle(bool enabled) async {
    if (_busy) return;
    SoundFx.play(Sfx.select);
    setState(() => _busy = true);
    final service = ref.read(notificationCaptureServiceProvider);
    await service.setCaptureEnabled(enabled);
    if (!mounted) return;
    await _refresh();
    if (!mounted) return;
    setState(() => _busy = false);
    if (_enabled != enabled) {
      SoundFx.play(Sfx.error);
      _message('Couldn’t update detection. Try again.');
    } else if (enabled && !_granted) {
      await _openSettings();
    }
  }

  Future<void> _simulate() async {
    if (_busy) return;
    final sample = await showGlassSheet<_Sample>(
      context,
      builder:
          (context) => GlassSheetScaffold(
            title: 'Test notification detector',
            subtitle: 'Try a sample Malaysian bank or e-wallet alert',
            leadingIcon: Icons.notifications_active_outlined,
            trailing: IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded),
            ),
            children: [
              const InlineNote(
                text:
                    'Confirming a sample records it in your ledger. Choose Ignore to dismiss it.',
              ),
              const SizedBox(height: 14),
              FormSection(
                title: 'Sample alerts',
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                children: [
                  for (final (i, sample) in _samples.indexed) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(sample.label),
                      subtitle: Text(sample.text),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        SoundFx.play(Sfx.select);
                        Navigator.pop(context, sample);
                      },
                    ),
                    if (i < _samples.length - 1) const Divider(),
                  ],
                ],
              ),
            ],
          ),
    );
    if (!mounted || sample == null) return;
    setState(() => _busy = true);
    final service = ref.read(notificationCaptureServiceProvider);
    final sync = ref.read(notificationSyncControllerProvider.notifier);
    final timestamp = DateTime.now();
    try {
      await service.injectSampleNotification(
        packageName: sample.packageName,
        title: sample.title,
        text: sample.text,
        timestamp: timestamp,
      );
      if (sample.receipt case final receipt?) {
        await service.injectSampleNotification(
          packageName: receipt.packageName,
          title: receipt.title,
          text: receipt.text,
          timestamp: timestamp,
        );
      }
      final added = await sync.syncNow();
      if (!mounted) return;
      // Re-read after commit even if Home has a cached empty inbox.
      ref.invalidate(pendingTransactionsStreamProvider);
      final pending = await ref.read(pendingTransactionsStreamProvider.future);
      if (!mounted) return;
      if (pending.isEmpty) {
        _message(
          added == 0 ? 'No new sample detected. Try again.' : 'Inbox is empty.',
        );
        return;
      }
      await PendingTriageSheet.show(context);
    } catch (_) {
      SoundFx.play(Sfx.error);
      _message('Couldn’t load the sample. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(notificationCaptureServiceProvider);
    if (!service.isSupportedPlatform) {
      return SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Notification access is available only on Android. Live currency conversion, frequent presets and smart categories work on this device.',
              ),
            ),
            const Divider(),
            LedgerRow(
              'Live currency rates (MYR)',
              'View rates',
              detail: 'USD, SGD, EUR, GBP, JPY & 150+ currencies',
              onTap: () => _showRatesSheet(context),
            ),
          ],
        ),
      );
    }
    final colors = AppColors.of(context);
    ref.listen(notificationSyncControllerProvider, (_, next) {
      if (!next.isLoading) _refresh();
    });
    final rules = ref.watch(merchantRulesStreamProvider);
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Detect bank & e-wallet notifications'),
            subtitle: const Text(
              'Review MYR & foreign-currency alerts on Home. Notifications stay on this device; only live FX rates are fetched.',
            ),
            value: _enabled,
            onChanged: _loaded && !_busy ? _toggle : null,
          ),
          const Divider(),
          LedgerRow(
            'Android Notification Access',
            !_loaded
                ? 'Checking…'
                : !_granted
                ? 'Permission required'
                : !_enabled
                ? 'Granted'
                : _connected
                ? 'Connected'
                : 'Disconnected',
            detail:
                _enabled && _granted && !_connected
                    ? 'If this persists, turn Android notification access off and back on.'
                    : null,
            color:
                _granted && (!_enabled || _connected)
                    ? colors.success
                    : colors.warning,
            onTap: () => _openSettings(),
          ),
          const Divider(),
          LedgerRow(
            'Background reliability',
            !_loaded
                ? 'Checking…'
                : _unrestricted
                ? 'Unrestricted'
                : 'Battery restricted',
            detail:
                'On Samsung, Xiaomi or Oppo, allow DanBudget to run in the background.',
            color: _unrestricted ? colors.success : colors.warning,
            onTap: () => _openSettings(battery: true),
          ),
          const Divider(),
          LedgerRow(
            'Learned merchant rules',
            rules.hasError ? 'Retry' : '${rules.value?.length ?? 0} saved',
            onTap:
                () => showGlassSheet<void>(
                  context,
                  builder: (_) => const _MerchantRulesSheet(),
                ),
          ),
          const Divider(),
          LedgerRow(
            'Live currency rates (MYR)',
            'View rates',
            detail: 'Auto-converts USD & foreign transactions to MYR',
            onTap: () => _showRatesSheet(context),
          ),
          const Divider(),
          LedgerRow(
            'Test notification detector',
            'Try sample',
            onTap: _busy ? null : _simulate,
          ),
        ],
      ),
    );
  }

  void _showRatesSheet(BuildContext context) {
    showGlassSheet<void>(context, builder: (_) => const _LiveRatesSheet());
  }
}

class _LiveRatesSheet extends ConsumerStatefulWidget {
  const _LiveRatesSheet();

  @override
  ConsumerState<_LiveRatesSheet> createState() => _LiveRatesSheetState();
}

class _LiveRatesSheetState extends ConsumerState<_LiveRatesSheet> {
  FxRatesSnapshot? _snapshot;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load(forceRefresh: false);
  }

  Future<void> _load({required bool forceRefresh}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final service = ref.read(exchangeRateServiceProvider);
    final snapshot = await service.getLatestRates(forceRefresh: forceRefresh);
    if (!mounted) return;
    setState(() {
      _snapshot = snapshot ?? _snapshot;
      _loading = false;
      _failed = snapshot == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final codes =
        CurrencyCatalog.quickCodes
            .where((c) => c != CurrencyCatalog.baseCurrency)
            .toList();

    final availableCodes = [
      if (_snapshot != null)
        for (final code in codes)
          if (_snapshot!.myrPerUnit.containsKey(code)) code,
    ];

    return GlassSheetScaffold(
      title: 'Live MYR rates',
      subtitle:
          _snapshot != null
              ? '${_snapshot!.provider} · Updated ${DateFormat('d MMM yyyy').format(_snapshot!.rateUpdatedAt)}'
              : 'Reference exchange rates',
      leadingIcon: Icons.currency_exchange_rounded,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Refresh rates',
            onPressed:
                _loading
                    ? null
                    : () {
                      SoundFx.play(Sfx.tap);
                      _load(forceRefresh: true);
                    },
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      children: [
        if (_loading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        if (_failed && _snapshot == null)
          InlineNote(
            icon: Icons.cloud_off_rounded,
            color: colors.warning,
            text:
                'Couldn’t reach the live currency API. Check your internet connection and tap refresh.',
          ),
        if (_snapshot != null && availableCodes.isNotEmpty)
          FormSection(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            children: [
              for (final (i, code) in availableCodes.indexed) ...[
                LedgerRow(
                  '$code · ${CurrencyCatalog.info(code).name}',
                  CurrencyCatalog.formatRate(
                    code,
                    _snapshot!.myrPerUnit[code]!,
                  ),
                ),
                if (i < availableCodes.length - 1) const Divider(),
              ],
            ],
          ),
      ],
    );
  }
}

class _MerchantRulesSheet extends ConsumerWidget {
  const _MerchantRulesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesStreamProvider).value ?? [];
    final names = {
      for (final category in categories) category.id: cleanLabel(category.name),
    };
    return GlassSheetScaffold(
      title: 'Learned merchant rules',
      subtitle: 'Auto-assigned categories from your past confirmations',
      leadingIcon: Icons.auto_fix_high_rounded,
      trailing: IconButton(
        tooltip: 'Close',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.close_rounded),
      ),
      children: ref
          .watch(merchantRulesStreamProvider)
          .when<List<Widget>>(
            loading: () => const [LinearProgressIndicator()],
            error:
                (_, __) => [
                  TextButton.icon(
                    onPressed: () => ref.invalidate(merchantRulesStreamProvider),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry loading rules'),
                  ),
                ],
            data:
                (rules) => [
                  if (rules.isEmpty)
                    const InlineNote(text: 'No saved merchants yet.')
                  else
                    FormSection(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      children: [
                        for (final (i, rule) in rules.indexed) ...[
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(cleanLabel(rule.displayLabel)),
                            subtitle: Text(
                              names[rule.categoryId] ??
                                  cleanLabel(rule.categoryId),
                            ),
                            trailing: IconButton(
                              tooltip:
                                  'Delete rule for ${cleanLabel(rule.displayLabel)}',
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(
                                        pendingTransactionRepositoryProvider,
                                      )
                                      .deleteMerchantRule(rule.merchantKey);
                                  SoundFx.play(Sfx.delete);
                                } catch (_) {
                                  SoundFx.play(Sfx.error);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Couldn’t delete this rule.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                          if (i < rules.length - 1) const Divider(),
                        ],
                      ],
                    ),
                ],
          ),
    );
  }
}

const _mae = 'com.maybank2u.life';
const _tng = 'my.com.tngdigital.ewallet';
const _wise = 'com.transferwise.android';
const _paypal = 'com.paypal.android.p2pmobile';

class _Sample {
  const _Sample(
    this.label,
    this.packageName,
    this.title,
    this.text, {
    this.receipt,
  });
  final String label;
  final String packageName;
  final String title;
  final String text;
  final ({String packageName, String title, String text})? receipt;
}

const _samples = [
  _Sample(
    'MAE Card (USD — ChatGPT Plus)',
    _mae,
    'Maybank2u: Card Transaction',
    "You've just spent USD 20.00 at OPENAI *CHATGPT SUBSCR with your Maybank Debit Card Visa ending XXXX. View your receipt now.",
  ),
  _Sample(
    'Wise Card (SGD)',
    _wise,
    'Card payment',
    'You spent 18.50 SGD at YA KUN KAYA TOAST.',
  ),
  _Sample(
    'MAE Card (JPY)',
    _mae,
    'Maybank2u: Card Transaction',
    "You've just spent JPY 1,500 at LAWSON TOKYO with your Maybank Debit Card Visa ending XXXX.",
  ),
  _Sample(
    'PayPal incoming (USD)',
    _paypal,
    'PayPal',
    "You've received \$50.00 USD from Acme Client.",
  ),
  _Sample(
    'MAE incoming transfer',
    _mae,
    'Maybank2u: Funds Received',
    "You've just received RM 150.00 in your account ending ***2222. REF: SAMPLE",
  ),
  _Sample(
    'MAE → BIMB transfer',
    _mae,
    'Maybank2u: Transfer',
    "You've transferred RM 100.00 to ALEX TAN's BANK ISLAM MALAYSIA account ending ****1111. REF: SAMPLE",
    receipt: (
      packageName: 'com.bankislam.bimbmobile',
      title: 'Bank Islam Transaction Alert',
      text:
          'BIMB: RM100.00 received from *Maybank Berhad via DuitNow Transfer to account **1111 on 01Jan25 09:00:11.',
    ),
  ),
  _Sample(
    'TNG eWallet → MAE transfer',
    _tng,
    'DuitNow Transfer is successful!',
    'You have successfully transferred RM 20.00 to ALEX TAN.',
    receipt: (
      packageName: _mae,
      title: 'Maybank2u: Funds Received',
      text:
          "You've just received RM 20.00 in your account ending ***2222. REF: 20250101TNGDMYNBSAMPLE",
    ),
  ),
  _Sample('MAE Scan & Pay', _mae, 'Scan & Pay', 'RM15.00 to Restoran Lunch'),
  _Sample(
    'MAE Google Play purchase',
    _mae,
    'Maybank2u: Card Transaction',
    "You've just spent RM 4.90 at GOOGLE*SILVER PALACE with your Maybank Debit Card Visa ending XXXX. View your receipt now.",
  ),
  _Sample(
    'MAE DuitNow QR',
    _mae,
    'MAE',
    'You have paid RM 14.90 to ZUS COFFEE via DuitNow QR.',
  ),
  _Sample(
    'BIMB Debit',
    'com.bankislam.bimbmobile',
    'BIMB Mobile',
    'RM 50.00 debited at PETRONAS STATION KL via Debit Card.',
  ),
  _Sample(
    'TNG eWallet RFID',
    _tng,
    "Touch 'n Go eWallet",
    'Payment of RM 6.50 at PLUS RFID Toll was successful.',
  ),
  _Sample(
    'MAE → TNG Reload Pair',
    _mae,
    'MAE',
    'Transfer RM 100.00 to Touch n Go eWallet successful',
    receipt: (
      packageName: _tng,
      title: "Touch 'n Go eWallet",
      text: 'Reload of RM 100.00 successful',
    ),
  ),
  _Sample(
    'MAE Tax-Eligible Purchase',
    _mae,
    'MAE',
    'You have paid RM 89.90 to POPULAR BOOKSTORE via DuitNow QR.',
  ),
];
