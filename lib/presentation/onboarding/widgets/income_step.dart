import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/glass.dart';
import '../../../domain/engine/employment_type.dart';
import '../../../domain/engine/net_salary_calculator.dart';
import 'onboarding_widgets.dart';

/// Step 3 - monthly allowance (intern) or gross salary (full-time).
class IncomeStep extends StatelessWidget {
  const IncomeStep({
    super.key,
    required this.employmentType,
    required this.controller,
    required this.onChanged,
    required this.onPresetSelected,
    required this.epfRate,
    required this.onEpfRateChanged,
  });

  final EmploymentType employmentType;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<int> onPresetSelected;
  final double epfRate;
  final ValueChanged<double> onEpfRateChanged;

  static const List<int> internPresets = [500, 800, 900, 1200];
  static const List<int> fullTimePresets = [2800, 3000, 3500, 4500];

  /// Parses the typed amount in ringgit; null when empty / invalid.
  static double? parseRinggit(String text) {
    final cleaned = text.trim().replaceAll(',', '');
    return double.tryParse(cleaned);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isIntern = employmentType.isIntern;
    final presets = isIntern ? internPresets : fullTimePresets;
    final amount = parseRinggit(controller.text) ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingStepHeader(
          icon: isIntern ? Icons.school_rounded : Icons.work_rounded,
          title:
              isIntern
                  ? "What's your monthly allowance?"
                  : "What's your monthly salary?",
          subtitle:
              isIntern
                  ? 'The amount you receive from your internship each month.'
                  : 'Your gross basic salary before EPF, SOCSO, EIS and tax.',
        ),
        const SizedBox(height: 24),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(14),
          borderColor: colors.primary.withValues(alpha: 0.28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colors.primary.withValues(alpha: colors.isDark ? 0.10 : 0.08),
              colors.glassFill,
            ],
          ),
          child: TextField(
            key: const Key('onboarding_income_field'),
            controller: controller,
            onChanged: onChanged,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              LengthLimitingTextInputFormatter(9),
            ],
            style: AppTypography.moneyAmount(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
            decoration: onboardingInputDecoration(
              label: isIntern ? 'Monthly Allowance' : 'Gross Monthly Salary',
              prefixText: 'RM ',
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in presets)
              OnboardingChip(
                label: 'RM ${_withCommas(p)}',
                selected: amount == p.toDouble(),
                onTap: () => onPresetSelected(p),
              ),
          ],
        ),
        const SizedBox(height: 20),
        if (isIntern)
          OnboardingInfoPill(
            icon: Icons.verified_rounded,
            text:
                amount > 0
                    ? 'No statutory deductions. You take home the full ${Money.fromRinggit(amount).formatted}.'
                    : 'No statutory deductions. You take home your full allowance.',
          )
        else ...[
          GlassPanel(
            radius: 20,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EPF (KWSP) employee contribution',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OnboardingChip(
                      label: '11% Standard',
                      selected: epfRate == 0.11,
                      onTap: () => onEpfRateChanged(0.11),
                    ),
                    OnboardingChip(
                      label: '9% Reduced',
                      selected: epfRate == 0.09,
                      onTap: () => onEpfRateChanged(0.09),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _TakeHomePreview(amount: amount, epfRate: epfRate),
        ],
      ],
    );
  }

  static String _withCommas(int v) {
    final s = v.toString();
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }
}

class _TakeHomePreview extends StatelessWidget {
  const _TakeHomePreview({required this.amount, required this.epfRate});

  final double amount;
  final double epfRate;

  @override
  Widget build(BuildContext context) {
    final result = NetSalaryCalculator.calculate(
      grossSalary: Money.fromRinggit(amount),
      employmentType: EmploymentType.fullTime,
      epfRate: epfRate,
    );

    return OnboardingInfoPill(
      icon: Icons.account_balance_wallet_rounded,
      text:
          'Estimated take-home: ${result.netSalary.formatted} after ${result.totalDeductions.formatted} in EPF, SOCSO, EIS and tax.',
    );
  }
}
