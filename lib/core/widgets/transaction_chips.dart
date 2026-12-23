import 'package:flutter/material.dart';

import '../../data/local/app_database.dart';
import '../feedback/sound_fx.dart';
import '../theme/app_colors.dart';
import '../utils/app_icons.dart';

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
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          caption ?? 'Category',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in categories)
              ChoiceChip(
                avatar: Icon(
                  AppIcons.getCategoryIcon(category.id),
                  size: 16,
                  color:
                      category.id == selected
                          ? colors.primary
                          : colors.textSecondary,
                ),
                label: Text(category.name),
                selected: category.id == selected,
                showCheckmark: false,
                onSelected: (_) {
                  if (category.id != selected) {
                    SoundFx.play(Sfx.select);
                    onChanged(category.id);
                  }
                },
              ),
          ],
        ),
      ],
    );
  }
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
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              if (allowUnlinked)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(
                      Icons.link_off_rounded,
                      size: 16,
                      color:
                          selected == null
                              ? colors.primary
                              : colors.textSecondary,
                    ),
                    label: const Text('No linked account'),
                    selected: selected == null,
                    showCheckmark: false,
                    onSelected: (_) {
                      if (selected != null) {
                        SoundFx.play(Sfx.select);
                        onChanged(null);
                      }
                    },
                  ),
                ),
              for (final account in accounts)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(
                      AppIcons.getAccountIcon(account.type),
                      size: 16,
                      color:
                          account.id == selected
                              ? colors.primary
                              : colors.textSecondary,
                    ),
                    label: Text(account.name),
                    selected: account.id == selected,
                    showCheckmark: false,
                    onSelected: (_) {
                      if (account.id != selected) {
                        SoundFx.play(Sfx.select);
                        onChanged(account.id);
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
