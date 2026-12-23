import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/allocation_engine.dart';
import '../../../domain/engine/employment_type.dart';

class AdjustPlanSheet extends ConsumerStatefulWidget {
  final UserProfileTableData profile;
  final Money netSalary;
  final Money totalCommitments;

  const AdjustPlanSheet({
    super.key,
    required this.profile,
    required this.netSalary,
    required this.totalCommitments,
  });

  static Future<void> show(
    BuildContext context, {
    required UserProfileTableData profile,
    required Money netSalary,
    required Money totalCommitments,
  }) {
    return showGlassSheet(
      context,
      builder:
          (_) => AdjustPlanSheet(
            profile: profile,
            netSalary: netSalary,
            totalCommitments: totalCommitments,
          ),
    );
  }

  @override
  ConsumerState<AdjustPlanSheet> createState() => _AdjustPlanSheetState();
}

class _AdjustPlanSheetState extends ConsumerState<AdjustPlanSheet> {
  late String _selectedPreset;
  late double _needsPct;
  late double _wantsPct;
  late double _savingsPct;
  late double _givingPct;

  @override
  void initState() {
    super.initState();
    _selectedPreset = widget.profile.budgetPreset;

    final isIntern = widget.profile.employmentType == 'intern';
    final active = AllocationPreset.getPreset(
      presetKey: _selectedPreset,
      type: isIntern ? EmploymentType.intern : EmploymentType.fullTime,
      customNeeds: widget.profile.customNeedsRatio,
      customWants: widget.profile.customWantsRatio,
      customSavings: widget.profile.customSavingsRatio,
      customGiving: widget.profile.customGivingRatio,
    );

    _needsPct = (active.needs * 100).roundToDouble();
    _wantsPct = (active.wants * 100).roundToDouble();
    _savingsPct = (active.savings * 100).roundToDouble();
    _givingPct = (active.giving * 100).roundToDouble();
  }

  void _applyPreset(String key) {
    setState(() {
      _selectedPreset = key;
      final isIntern = widget.profile.employmentType == 'intern';

      if (key == 'recommended') {
        final p =
            isIntern ? AllocationPreset.intern : AllocationPreset.fullTime;
        _needsPct = (p.needs * 100).roundToDouble();
        _wantsPct = (p.wants * 100).roundToDouble();
        _savingsPct = (p.savings * 100).roundToDouble();
        _givingPct = (p.giving * 100).roundToDouble();
      } else if (key == 'fire_saver') {
        final p =
            isIntern
                ? AllocationPreset.fireIntern
                : AllocationPreset.fireFullTime;
        _needsPct = (p.needs * 100).roundToDouble();
        _wantsPct = (p.wants * 100).roundToDouble();
        _savingsPct = (p.savings * 100).roundToDouble();
        _givingPct = (p.giving * 100).roundToDouble();
      } else if (key == 'lean') {
        final p =
            isIntern
                ? AllocationPreset.leanIntern
                : AllocationPreset.leanFullTime;
        _needsPct = (p.needs * 100).roundToDouble();
        _wantsPct = (p.wants * 100).roundToDouble();
        _savingsPct = (p.savings * 100).roundToDouble();
        _givingPct = (p.giving * 100).roundToDouble();
      }
    });
  }

  double get _totalSum => _needsPct + _wantsPct + _savingsPct + _givingPct;

  void _autoBalance() {
    SoundFx.play(Sfx.select);
    final diff = 100.0 - _totalSum;
    setState(() {
      if (_wantsPct + diff >= 5) {
        _wantsPct += diff;
      } else if (_savingsPct + diff >= 5) {
        _savingsPct += diff;
      } else if (_needsPct + diff >= 0) {
        _needsPct += diff;
      } else {
        var excess = -diff;
        double reduce(double value) {
          final reduction = excess.clamp(0.0, value);
          excess -= reduction;
          return value - reduction;
        }

        _wantsPct = reduce(_wantsPct);
        _savingsPct = reduce(_savingsPct);
        _needsPct = reduce(_needsPct);
        _givingPct = reduce(_givingPct);
      }
    });
  }

  bool _validate() {
    if (_totalSum != 100.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Allocation total is ${_totalSum.toInt()}%. Please balance to 100%.',
          ),
        ),
      );
      return false;
    }
    return true;
  }

  Future<void> _savePlan() async {
    await ref
        .read(profileRepositoryProvider)
        .updateBudgetPlan(
          budgetPreset: _selectedPreset,
          customNeedsRatio: _needsPct / 100.0,
          customWantsRatio: _wantsPct / 100.0,
          customSavingsRatio: _savingsPct / 100.0,
          customGivingRatio: _givingPct / 100.0,
        );

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Budget allocation updated!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isIntern = widget.profile.employmentType == 'intern';

    final needsRinggit = widget.netSalary.scale(_needsPct / 100.0);
    final wantsRinggit = widget.netSalary.scale(_wantsPct / 100.0);
    final savingsRinggit = widget.netSalary.scale(_savingsPct / 100.0);
    final givingRinggit = widget.netSalary.scale(_givingPct / 100.0);

    final commitmentsExceedNeeds =
        widget.totalCommitments.sen > 0 &&
        widget.totalCommitments.sen > needsRinggit.sen;

    final isBalanced = _totalSum == 100.0;
    final statusTone = isBalanced ? colors.success : colors.danger;

    return GlassSheetScaffold(
      title: 'Adjust plan',
      subtitle:
          'Split your monthly ${isIntern ? "allowance" : "take-home pay"} of ${widget.netSalary.formatted}',
      leadingIcon: Icons.pie_chart_rounded,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: statusTone.withValues(alpha: colors.isDark ? 0.16 : 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: statusTone.withValues(alpha: 0.38)),
        ),
        child: Text(
          '${_totalSum.toInt()}% allocated',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: statusTone,
          ),
        ),
      ),
      bottom: SaveButton(
        label: isBalanced ? 'Save plan' : 'Balance to 100% to save',
        onValidate: _validate,
        onPressed: isBalanced ? _savePlan : null,
      ),
      children: [
        FormSection(
          title: 'Presets',
          children: [
            ChoicePills<String>(
              options: const {
                'recommended': 'Recommended',
                'fire_saver': 'FIRE saver',
                'lean': 'Lean',
                'custom': 'Custom',
              },
              selected: _selectedPreset,
              iconBuilder:
                  (key) => switch (key) {
                    'recommended' => Icons.recommend_rounded,
                    'fire_saver' => Icons.savings_rounded,
                    'lean' => Icons.shield_rounded,
                    _ => Icons.tune_rounded,
                  },
              onChanged: _applyPreset,
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ColoredBox(
                color: colors.glassFill,
                child: SizedBox(
                  height: 12,
                  child: Row(
                    children: [
                      if (_needsPct > 0)
                        Expanded(
                          flex: _needsPct.toInt(),
                          child: Container(color: colors.needs),
                        ),
                      if (_wantsPct > 0)
                        Expanded(
                          flex: _wantsPct.toInt(),
                          child: Container(color: colors.wants),
                        ),
                      if (_savingsPct > 0)
                        Expanded(
                          flex: _savingsPct.toInt(),
                          child: Container(color: colors.savings),
                        ),
                      if (_givingPct > 0)
                        Expanded(
                          flex: _givingPct.toInt(),
                          child: Container(color: colors.giving),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (commitmentsExceedNeeds) ...[
          const SizedBox(height: 12),
          InlineNote(
            icon: Icons.info_outline_rounded,
            color: colors.warning,
            text:
                'Fixed loans (${widget.totalCommitments.formatted}) exceed this cap (${needsRinggit.formatted}). Needs will auto-expand.',
          ),
        ],
        const SizedBox(height: 16),
        FormSection(
          title: 'Allocation split',
          children: [
            _buildSliderRow(
              name: 'Needs',
              pct: _needsPct,
              amount: needsRinggit,
              color: colors.needs,
              onChanged: (val) {
                setState(() {
                  _selectedPreset = 'custom';
                  _needsPct = val;
                });
              },
            ),
            _buildSliderRow(
              name: 'Wants',
              pct: _wantsPct,
              amount: wantsRinggit,
              color: colors.wants,
              onChanged: (val) {
                setState(() {
                  _selectedPreset = 'custom';
                  _wantsPct = val;
                });
              },
            ),
            _buildSliderRow(
              name: 'Savings',
              pct: _savingsPct,
              amount: savingsRinggit,
              color: colors.savings,
              onChanged: (val) {
                setState(() {
                  _selectedPreset = 'custom';
                  _savingsPct = val;
                });
              },
            ),
            _buildSliderRow(
              name: 'Giving',
              pct: _givingPct,
              amount: givingRinggit,
              color: colors.giving,
              onChanged: (val) {
                setState(() {
                  _selectedPreset = 'custom';
                  _givingPct = val;
                });
              },
            ),
            if (!isBalanced) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _autoBalance,
                icon: const Icon(Icons.auto_fix_high_rounded, size: 17),
                label: const Text('Auto-Balance to 100%'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.primary,
                  side: BorderSide(color: colors.primary),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildSliderRow({
    required String name,
    required double pct,
    required Money amount,
    required Color color,
    required ValueChanged<double> onChanged,
  }) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LedgerRow(
          '$name · ${pct.toInt()}%',
          amount.formatted,
          icon: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: color,
            thumbColor: color,
            inactiveTrackColor: colors.outline.withValues(alpha: 0.45),
            overlayColor: color.withValues(alpha: 0.16),
            trackHeight: 4,
          ),
          child: Slider(
            semanticFormatterCallback: (value) => '$name ${value.round()}%',
            value: pct.clamp(0.0, 100.0),
            min: 0,
            max: 100,
            divisions: 20, // 5% increments
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
