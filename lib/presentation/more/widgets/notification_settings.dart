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

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(notificationCaptureServiceProvider);
    final text = Theme.of(context).textTheme;
    if (!service.isSupportedPlatform) {
      return SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Automatic bank alert reading is available on Android. Live currency rates still work here.',
                style: text.bodyMedium,
              ),
            ),
            const Divider(),
            LedgerRow(
              'Live currency rates (MYR)',
              'View rates',
              detail: '150+ currencies',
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
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Detect bank & e-wallet alerts',
              style: text.titleMedium,
            ),
            subtitle: Text(
              'Reads payment alerts privately on your phone.',
              style: text.bodySmall,
            ),
            value: _enabled,
            onChanged: _loaded && !_busy ? _toggle : null,
          ),
          const Divider(),
          LedgerRow(
            'Notification access',
            !_loaded
                ? 'Checking…'
                : !_granted
                ? 'Permission needed'
                : !_enabled
                ? 'Allowed'
                : _connected
                ? 'Connected'
                : 'Disconnected',
            detail:
                _enabled && _granted && !_connected
                    ? 'Tap to turn notification access off and back on.'
                    : 'Tap to review phone permission',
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
                : 'Restricted',
            detail: 'Allow background activity so alerts are not missed.',
            color: _unrestricted ? colors.success : colors.warning,
            onTap: () => _openSettings(battery: true),
          ),
          const Divider(),
          LedgerRow(
            'Saved merchant categories',
            rules.hasError ? 'Retry' : '${rules.value?.length ?? 0} saved',
            detail: 'Auto-fills categories from your past choices',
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
            detail: 'Converts foreign spending to MYR automatically',
            onTap: () => _showRatesSheet(context),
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
                'Couldn’t reach the live currency service. Check your internet connection and tap refresh.',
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
      title: 'Saved merchant categories',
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
