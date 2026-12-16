import 'package:flutter/material.dart';
import '../../../core/widgets/save_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/database_providers.dart';

class QuickAdjustBalanceSheet extends ConsumerStatefulWidget {
  final AccountsTableData? initialAccount;

  const QuickAdjustBalanceSheet({super.key, this.initialAccount});

  static Future<void> show(
    BuildContext context, {
    AccountsTableData? initialAccount,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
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

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsStreamProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return accountsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:
          (_, __) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(accountsStreamProvider),
              child: const Text('Reload accounts'),
            ),
          ),
      data: (accounts) {
        if (accounts.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: const Text('No accounts available.'),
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

        return Container(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 24 + bottomInset,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.outline,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  'Update balance',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  itemHeight: null,
                  value: selectedAccount.id,
                  decoration: const InputDecoration(labelText: 'Account'),
                  items: [
                    for (final account in accounts)
                      DropdownMenuItem(
                        value: account.id,
                        child: Text(account.name),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    final account = accounts.firstWhere((a) => a.id == value);
                    setState(() {
                      _selectedAccountId = value;
                      _amountController.text = (account.balanceSen / 100)
                          .toStringAsFixed(2);
                    });
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _amountController,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Actual balance',
                    prefixText: 'RM ',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _reason,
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
                  onChanged:
                      (value) => setState(() => _reason = value ?? _reason),
                ),
                const Text(
                  'This correction changes cash without adding a purchase.',
                ),
                Text('Recorded balance · ${Money(currentSen).formatted}'),
                if (deltaSen != 0)
                  Text(
                    'Adjustment · ${deltaSen > 0 ? "+" : "−"}${Money(deltaSen.abs()).formatted}',
                  ),
                const SizedBox(height: 20),
                SaveButton(
                  label: 'Save balance',
                  onPressed: () async {
                    final text = _amountController.text.trim();
                    final parsedRinggit = Money.tryParse(text);
                    if (parsedRinggit == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please enter a valid balance'),
                        ),
                      );
                      return;
                    }

                    final newSen = parsedRinggit.sen;
                    await ref
                        .read(accountRepositoryProvider)
                        .setAccountBalance(
                          selectedAccount.id,
                          newSen,
                          reason: _reason,
                        );

                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppColors.surfaceHigh,
                          content: Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '${selectedAccount.name} updated to ${Money(newSen).formatted}',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
