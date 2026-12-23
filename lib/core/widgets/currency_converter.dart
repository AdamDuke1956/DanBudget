import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/services/exchange_rate_service.dart';
import '../../domain/engine/currency_catalog.dart';
import '../feedback/sound_fx.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/money.dart';
import 'glass.dart';

/// Compact horizontal currency selector with popular quick-pick chips and a
/// searchable picker for all world currencies supported by the live FX API.
class CurrencySelectorRow extends StatelessWidget {
  const CurrencySelectorRow({
    super.key,
    required this.selectedCode,
    required this.onChanged,
    this.availableCodes,
  });

  final String selectedCode;
  final ValueChanged<String> onChanged;
  final List<String>? availableCodes;

  static const _inlineCodes = ['MYR', 'USD', 'SGD', 'EUR', 'GBP', 'JPY'];

  Future<void> _pickOther(BuildContext context) async {
    final codes =
        availableCodes ?? [for (final c in CurrencyCatalog.common) c.code];
    final picked = await showGlassSheet<String>(
      context,
      builder:
          (_) => _CurrencyPickerSheet(selectedCode: selectedCode, codes: codes),
    );
    if (picked != null && picked != selectedCode) {
      SoundFx.play(Sfx.select);
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chips = <String>[
      ..._inlineCodes,
      if (!_inlineCodes.contains(selectedCode)) selectedCode,
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final code in chips)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(code),
                selected: selectedCode == code,
                visualDensity: VisualDensity.compact,
                onSelected: (_) {
                  if (selectedCode != code) {
                    SoundFx.play(Sfx.select);
                    onChanged(code);
                  }
                },
              ),
            ),
          ActionChip(
            avatar: const Icon(Icons.currency_exchange_rounded, size: 16),
            label: const Text('More'),
            visualDensity: VisualDensity.compact,
            onPressed: () => _pickOther(context),
          ),
        ],
      ),
    );
  }
}

class _CurrencyPickerSheet extends StatefulWidget {
  const _CurrencyPickerSheet({required this.selectedCode, required this.codes});

  final String selectedCode;
  final List<String> codes;

  @override
  State<_CurrencyPickerSheet> createState() => _CurrencyPickerSheetState();
}

class _CurrencyPickerSheetState extends State<_CurrencyPickerSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final query = _search.text.trim().toLowerCase();
    final filtered =
        widget.codes.where((code) {
          if (query.isEmpty) return true;
          final info = CurrencyCatalog.info(code);
          return info.code.toLowerCase().contains(query) ||
              info.name.toLowerCase().contains(query) ||
              info.symbol.toLowerCase().contains(query);
        }).toList();

    return GlassSheetScaffold(
      title: 'Select currency',
      subtitle: 'Live exchange rate converted to MYR',
      leadingIcon: Icons.currency_exchange_rounded,
      children: [
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Search currency (USD, SGD, JPY, Euro…)',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.48,
          child: ListView.separated(
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final info = CurrencyCatalog.info(filtered[index]);
              final selected = info.code == widget.selectedCode;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        selected
                            ? colors.primary.withValues(alpha: 0.16)
                            : colors.glassFill,
                    border: Border.all(
                      color: selected ? colors.primary : colors.glassBorder,
                    ),
                  ),
                  child: Text(
                    info.symbol.length <= 3 ? info.symbol : info.code,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? colors.primary : colors.textPrimary,
                    ),
                  ),
                ),
                title: Text('${info.code} · ${info.name}'),
                trailing:
                    selected
                        ? Icon(Icons.check_rounded, color: colors.primary)
                        : null,
                onTap: () => Navigator.pop(context, info.code),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Displays the live foreign-currency -> MYR conversion summary, rate metadata,
/// refresh action, and an optional custom-MYR toggle.
class LiveFxConversionCard extends StatelessWidget {
  const LiveFxConversionCard({
    super.key,
    required this.currencyCode,
    required this.foreignAmount,
    required this.quote,
    required this.loading,
    required this.onRefresh,
    this.customMyrSen,
    this.editingCustomMyr = false,
    this.onToggleCustomMyr,
  });

  final String currencyCode;
  final double? foreignAmount;
  final FxQuote? quote;
  final bool loading;
  final VoidCallback onRefresh;
  final int? customMyrSen;
  final bool editingCustomMyr;
  final VoidCallback? onToggleCustomMyr;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final convertedSen =
        customMyrSen ??
        (foreignAmount != null && foreignAmount! > 0 && quote != null
            ? quote!.convertToMyrSen(foreignAmount!)
            : null);

    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      tint: colors.primary.withValues(alpha: colors.isDark ? 0.10 : 0.08),
      borderColor: colors.primary.withValues(alpha: 0.28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.currency_exchange_rounded,
                size: 16,
                color: colors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  convertedSen != null
                      ? '≈ ${Money(convertedSen).formatted}'
                      : loading
                      ? 'Fetching live $currencyCode → MYR rate…'
                      : quote != null
                      ? 'Enter $currencyCode amount to convert'
                      : 'Couldn’t fetch live $currencyCode rate',
                  style:
                      convertedSen != null
                          ? AppTypography.moneyAmount(
                            fontSize: 18,
                            color: colors.primary,
                          )
                          : text.titleSmall,
                ),
              ),
              if (onToggleCustomMyr != null)
                TextButton(
                  onPressed: onToggleCustomMyr,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(editingCustomMyr ? 'Use live rate' : 'Edit RM'),
                ),
              IconButton(
                tooltip: 'Refresh exchange rate',
                visualDensity: VisualDensity.compact,
                onPressed: loading ? null : onRefresh,
                icon:
                    loading
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.refresh_rounded, size: 18),
              ),
            ],
          ),
          if (quote != null)
            Text(
              '${quote!.formattedRate} · ${quote!.sourceLabel} · ${DateFormat('d MMM').format(quote!.rateUpdatedAt)}',
              style: text.bodySmall,
            )
          else if (!loading)
            Text(
              'Check your internet connection or tap Edit RM to enter the billed Ringgit amount.',
              style: text.bodySmall?.copyWith(color: colors.warning),
            ),
        ],
      ),
    );
  }
}
