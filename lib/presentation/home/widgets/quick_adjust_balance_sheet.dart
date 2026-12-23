import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/database_providers.dart';

class QuickAdjustBalanceSheet extends ConsumerStatefulWidget {
  final AccountsTableData? initialAccount;

  const QuickAdjustBalanceSheet({super.key, this.initialAccount});

  static Future<void> show(
    BuildContext context, {
    AccountsTableData? initialAccount,
  }) {
    return showGlassSheet<void>(
      context,
      builder: (_) => QuickAdjustBalanceSheet(initialAccount: initialAccount),
    );
  }

  @override
  ConsumerState<QuickAdjustBalanceSheet> createState() =>
      _QuickAdjustBalanceSheetState();
}

class _QuickAdjustBalanceSheetState
    extends ConsumerState<QuickAdjustBalanceSheet> {
  late int? _selectedAccountId;
  String _reason = 'Balance update';
  final _amountController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.initialAccount?.id;
    if (widget.initialAccount != null) {
      _amountController.text = (widget.initialAccount!.balanceSen / 100)
          .toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  String _accountLabel(AccountsTableData account) {
    final cleaned = cleanLabel(account.name);
    return cleaned.isNotEmpty ? cleaned : account.name;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final accountsAsync = ref.watch(accountsStreamProvider);

    return accountsAsync.when(
      loading:
          () => const GlassSheetScaffold(
            title: 'Update balance',
            leadingIcon: Icons.tune_rounded,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
      error:
          (_, __) => GlassSheetScaffold(
            title: 'Update balance',
            leadingIcon: Icons.tune_rounded,
            children: [
              Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(accountsStreamProvider),
                  child: const Text('Reload accounts'),
                ),
              ),
            ],
          ),
      data: (accounts) {
        if (accounts.isEmpty) {
          return const GlassSheetScaffold(
            title: 'Update balance',
            leadingIcon: Icons.tune_rounded,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No accounts available.'),
              ),
            ],
          );
        }

        final selectedAccount = accounts.firstWhere(
          (a) => a.id == _selectedAccountId,
          orElse: () => accounts.first,
        );

        if (_selectedAccountId == null) {
          _selectedAccountId = selectedAccount.id;
          if (_amountController.text.isEmpty) {
            _amountController.text = (selectedAccount.balanceSen / 100)
                .toStringAsFixed(2);
          }
        }

        final currentSen = selectedAccount.balanceSen;
        final inputSen =
            Money.tryParse(_amountController.text)?.sen ?? currentSen;
        final deltaSen = inputSen - currentSen;

        return GlassSheetScaffold(
          title: 'Update balance',
          subtitle: 'Match your recorded balance to your bank or wallet.',
          leadingIcon: Icons.tune_rounded,
          bottom: SaveButton(
            label: 'Save balance',
            onValidate: () {
              final parsed = Money.tryParse(_amountController.text.trim());
              if (parsed == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a valid balance'),
                  ),
                );
                return false;
              }
              return true;
            },
            onPressed: () async {
              final parsedRinggit = Money.tryParse(
                _amountController.text.trim(),
              );
              if (parsedRinggit == null) return;

              final newSen = parsedRinggit.sen;
              await ref
                  .read(accountRepositoryProvider)
                  .setAccountBalance(
                    selectedAccount.id,
                    newSen,
                    reason: _reason,
                  );

              if (context.mounted) {
                final displayName = _accountLabel(selectedAccount);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '$displayName updated to ${Money(newSen).formatted}',
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
            },
          ),
          children: [
            AmountHeroField(
              controller: _amountController,
              label: 'Actual balance',
              hint: '0.00',
              onChanged: (_) => setState(() {}),
              footer: Column(
                children: [
                  Text(
                    'Recorded balance · ${Money(currentSen).formatted}',
                    textAlign: TextAlign.center,
                    style: text.bodySmall,
                  ),
                  if (deltaSen != 0) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (deltaSen > 0 ? colors.success : colors.danger)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (deltaSen > 0 ? colors.success : colors.danger)
                              .withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        'Adjustment · ${deltaSen > 0 ? "+" : "−"}${Money(deltaSen.abs()).formatted}',
                        style: text.bodySmall?.copyWith(
                          color: deltaSen > 0 ? colors.success : colors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FormSection(
              title: 'Account & reason',
              children: [
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  itemHeight: null,
                  value: selectedAccount.id,
                  decoration: const InputDecoration(labelText: 'Account'),
                  items: [
                    for (final account in accounts)
                      DropdownMenuItem(
                        value: account.id,
                        child: Row(
                          children: [
                            Icon(
                              AppIcons.getAccountIcon(account.type),
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _accountLabel(account),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    SoundFx.play(Sfx.select);
                    final account = accounts.firstWhere((a) => a.id == value);
                    setState(() {
                      _selectedAccountId = value;
                      _amountController.text = (account.balanceSen / 100)
                          .toStringAsFixed(2);
                    });
                  },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _reason,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: [
                    for (final reason in [
                      'Balance update',
                      'Opening balance',
                      'Missing transaction',
                      'Correction',
                    ])
                      DropdownMenuItem(value: reason, child: Text(reason)),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    SoundFx.play(Sfx.select);
                    setState(() => _reason = value);
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            const InlineNote(
              text: 'This correction changes cash without adding a purchase.',
            ),
          ],
        );
      },
    );
  }
}
