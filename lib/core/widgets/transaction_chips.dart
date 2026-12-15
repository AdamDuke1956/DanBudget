import 'package:flutter/material.dart';

import '../../data/local/app_database.dart';

class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.categories,
    required this.selected,
    required this.onChanged,
    this.caption,
  });

  final List<ExpenseCategoriesTableData> categories;
  final String selected;
  final ValueChanged<String> onChanged;
  final String? caption;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        caption ?? 'Category',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 8,
        children: [
          for (final category in categories)
            ChoiceChip(
              label: Text('${category.icon} ${category.name}'),
              selected: category.id == selected,
              showCheckmark: false,
              onSelected: (_) => onChanged(category.id),
            ),
        ],
      ),
    ],
  );
}

class AccountChips extends StatelessWidget {
  const AccountChips({
    super.key,
    required this.label,
    required this.accounts,
    required this.selected,
    required this.onChanged,
    this.allowUnlinked = false,
  });

  final String label;
  final List<AccountsTableData> accounts;
  final int? selected;
  final ValueChanged<int?> onChanged;
  final bool allowUnlinked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            if (allowUnlinked)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('No linked account'),
                  selected: selected == null,
                  onSelected: (_) => onChanged(null),
                ),
              ),
            for (final account in accounts)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('${account.icon} ${account.name}'),
                  selected: account.id == selected,
                  onSelected: (_) => onChanged(account.id),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
