import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/animated_counter.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/database_providers.dart';

class ChecklistSection extends ConsumerWidget {
  const ChecklistSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checklistAsync = ref.watch(checklistStreamProvider);
    final colors = AppColors.of(context);

    return checklistAsync.when(
      loading:
          () => Semantics(
            label: 'Loading goals',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: const [
                GlassShimmerSkeleton(width: 120, height: 12, radius: 6),
                SizedBox(height: 10),
                GlassShimmerSkeleton(height: 6, radius: 6),
                SizedBox(height: 16),
                GlassShimmerSkeleton(height: 44, radius: 12),
                SizedBox(height: 10),
                GlassShimmerSkeleton(height: 44, radius: 12),
              ],
            ),
          ),
      error:
          (_, __) => LoadFailure(
            'Couldn’t load goals.',
            retry: () => ref.invalidate(checklistStreamProvider),
          ),
      data: (items) {
        final completedCount = items.where((i) => i.isCompleted).length;
        final totalCount = items.length;
        final progress = totalCount > 0 ? completedCount / totalCount : 0.0;
        final allComplete = totalCount > 0 && completedCount == totalCount;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                AnimatedCountText(
                  value: completedCount.toDouble(),
                  builder: (v) => '${v.round()} of $totalCount complete',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: allComplete ? colors.success : colors.textSecondary,
                    fontWeight: allComplete ? FontWeight.w700 : null,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _editGoal(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add goal'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            AnimatedProgressBar(
              value: progress,
              color: allComplete ? colors.success : colors.primary,
              backgroundColor: colors.glassFill,
              height: 6,
              borderRadius: 6,
              showGlow: true,
            ),
            const SizedBox(height: 12),
            ...items.map(
              (item) => _ChecklistItemTile(
                key: ValueKey(item.id),
                item: item,
                onEdit: () => _editGoal(context, item),
                onDelete: () => _delete(context, ref, item),
              ),
            ),
          ],
        );
      },
    );
  }

  void _editGoal(BuildContext context, [ChecklistItemsTableData? item]) {
    showGlassSheet<void>(context, builder: (_) => _GoalForm(item: item));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ChecklistItemsTableData item,
  ) async {
    final colors = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            scrollable: true,
            title: const Text('Delete goal?'),
            content: Text('Remove “${item.title}” from your checklist?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text('Delete', style: TextStyle(color: colors.danger)),
              ),
            ],
          ),
    );
    if (!context.mounted || confirmed != true) return;
    try {
      await ref.read(checklistRepositoryProvider).deleteItem(item.id);
      SoundFx.play(Sfx.delete);
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t delete this goal. Try again.'),
          ),
        );
      }
    }
  }

}

class _ChecklistItemTile extends ConsumerStatefulWidget {
  const _ChecklistItemTile({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final ChecklistItemsTableData item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  ConsumerState<_ChecklistItemTile> createState() => _ChecklistItemTileState();
}

class _ChecklistItemTileState extends ConsumerState<_ChecklistItemTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _popController;
  late final Animation<double> _popScale;
  int _burstTrigger = 0;

  @override
  void initState() {
    super.initState();
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _popScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.2,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.2,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 55,
      ),
    ]).animate(_popController);
  }

  @override
  void dispose() {
    _popController.dispose();
    super.dispose();
  }

  Future<void> _toggle(bool? value) async {
    final next = value ?? false;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    try {
      await ref
          .read(checklistRepositoryProvider)
          .toggleItem(widget.item.id, next);
      SoundFx.play(next ? Sfx.success : Sfx.select);
      if (mounted && next && !reduceMotion) {
        setState(() => _burstTrigger++);
        _popController.forward(from: 0.0);
      }
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Couldn’t update this goal. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 200);

    final checkbox = Checkbox(
      semanticLabel: item.title,
      value: item.isCompleted,
      onChanged: _toggle,
    );

    return Column(
      children: [
        const Divider(),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          collapsedShape: const Border(),
          leading: CelebrationBurst(
            trigger: _burstTrigger,
            color: colors.success,
            secondaryColor: colors.primary,
            radius: 24,
            child:
                reduceMotion
                    ? checkbox
                    : AnimatedBuilder(
                      animation: _popScale,
                      child: checkbox,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: _popScale.value,
                          child: child,
                        );
                      },
                    ),
          ),
          title: AnimatedOpacity(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            opacity: item.isCompleted ? 0.68 : 1.0,
            child: AnimatedDefaultTextStyle(
              duration: animDuration,
              curve: Curves.easeOutCubic,
              style: (text.bodyMedium ?? const TextStyle()).copyWith(
                decoration:
                    item.isCompleted
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                decorationColor: colors.textSecondary,
                color:
                    item.isCompleted ? colors.textSecondary : colors.textPrimary,
              ),
              child: Text(item.title),
            ),
          ),
          subtitle: AnimatedOpacity(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            opacity: item.isCompleted ? 0.72 : 1.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _categories[item.category.toLowerCase()] ?? item.category,
                  style: text.bodySmall,
                ),
                if (item.targetDate != null)
                  Text(
                    _formatTargetDateBadge(item.targetDate!, item.isCompleted),
                    style: text.bodySmall?.copyWith(
                      color: _targetDateColor(
                        colors,
                        item.targetDate!,
                        item.isCompleted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(item.description, style: text.bodySmall),
              ),
            Wrap(
              spacing: 8,
              children: [
                TextButton(onPressed: widget.onEdit, child: const Text('Edit')),
                TextButton(
                  onPressed: widget.onDelete,
                  child: Text('Delete', style: TextStyle(color: colors.danger)),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _formatTargetDateBadge(DateTime targetDate, bool isCompleted) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(targetDate.year, targetDate.month, targetDate.day);
    final diff = target.difference(today).inDays;

    final dateStr = _formatDate(targetDate);
    if (isCompleted) {
      return 'Target: $dateStr';
    }
    if (diff < 0) {
      return 'Overdue ($dateStr)';
    } else if (diff == 0) {
      return 'Due today';
    } else if (diff == 1) {
      return 'Due tomorrow';
    } else {
      return 'Target: $dateStr ($diff d)';
    }
  }

  Color _targetDateColor(
    AppPalette colors,
    DateTime targetDate,
    bool isCompleted,
  ) {
    if (isCompleted) return colors.textSecondary;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(targetDate.year, targetDate.month, targetDate.day);
    final diff = target.difference(today).inDays;
    if (diff < 0) return colors.danger;
    if (diff <= 7) return colors.accent;
    return colors.primary;
  }
}

const _categories = {
  'statutory': 'KWSP / LHDN',
  'banking': 'Banking and cards',
  'savings': 'Savings and emergency fund',
  'debt': 'Loans and debt',
  'protection': 'Protection and takaful',
};

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm({this.item});
  final ChecklistItemsTableData? item;
  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  late final _title = TextEditingController(text: widget.item?.title);
  late final _description = TextEditingController(
    text: widget.item?.description,
  );
  late String _category = widget.item?.category.toLowerCase() ?? 'banking';
  late DateTime? _date = widget.item?.targetDate;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = ref.read(checklistRepositoryProvider);
    final item = widget.item;
    if (item == null) {
      await repo.addItem(
        title: _title.text.trim(),
        category: _category,
        description: _description.text.trim(),
        targetDate: _date,
      );
    } else {
      await repo.updateItem(
        id: item.id,
        title: _title.text.trim(),
        category: _category,
        description: _description.text.trim(),
        targetDate: _date,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final initial = _date ?? DateTime.now().add(const Duration(days: 30));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(DateTime(2020)) ? initial : DateTime(2020),
      lastDate: initial.isAfter(DateTime(2035)) ? initial : DateTime(2035),
    );
    if (mounted && picked != null) {
      SoundFx.play(Sfx.select);
      setState(() => _date = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.item != null;
    final categoryOptions = <String, String>{
      ..._categories,
      if (!_categories.containsKey(_category)) _category: _category,
    };

    return GlassSheetScaffold(
      title: editing ? 'Edit goal' : 'Add goal',
      subtitle: 'Track an important milestone',
      leadingIcon: Icons.checklist_rounded,
      trailing: IconButton(
        tooltip: 'Close',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.close_rounded),
      ),
      bottom: SaveButton(
        label: editing ? 'Save changes' : 'Add goal',
        onPressed: _title.text.trim().isEmpty ? null : _save,
      ),
      children: [
        FormSection(
          title: 'Goal details',
          children: [
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Goal'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FormSection(
          title: 'Category',
          children: [
            ChoicePills<String>(
              options: categoryOptions,
              selected: _category,
              onChanged: (value) => setState(() => _category = value),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FormSection(
          title: 'Target date',
          children: [
            if (_date != null)
              Row(
                children: [
                  Expanded(
                    child: DateField(
                      label: 'Target date',
                      date: _date!,
                      onChanged: (picked) => setState(() => _date = picked),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Clear target date',
                    onPressed: () {
                      SoundFx.play(Sfx.select);
                      setState(() => _date = null);
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.event_outlined),
                  label: const Text('Set target date'),
                  onPressed: _pickDate,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
