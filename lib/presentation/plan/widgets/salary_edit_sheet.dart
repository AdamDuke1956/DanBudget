import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/employment_type.dart';

class SalaryEditSheet extends ConsumerStatefulWidget {
  const SalaryEditSheet({super.key, required this.profile});

  final UserProfileTableData profile;

  static Future<void> show(BuildContext context, UserProfileTableData profile) {
    return showGlassSheet(
      context,
      builder: (_) => SalaryEditSheet(profile: profile),
    );
  }

  @override
  ConsumerState<SalaryEditSheet> createState() => _SalaryEditSheetState();
}

class _SalaryEditSheetState extends ConsumerState<SalaryEditSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _grossSalaryController;
  late final TextEditingController _allowancesController;
  late final TextEditingController _paydayController;
  late double _epfRate;
  late EmploymentType _employmentType;
  String? _incomeError;

  bool get _isIntern => _employmentType.isIntern;

  @override
  void initState() {
    super.initState();
    _employmentType = EmploymentType.fromStorage(widget.profile.employmentType);
    _nameController = TextEditingController(text: widget.profile.name);
    _grossSalaryController = TextEditingController(
      text: (widget.profile.grossSalarySen / 100).toStringAsFixed(0),
    );
    _allowancesController = TextEditingController(
      text: (widget.profile.fixedAllowanceSen / 100).toStringAsFixed(0),
    );
    _paydayController = TextEditingController(
      text: widget.profile.paydayDayOfMonth.toString(),
    );
    // Interns are stored with a 0% EPF rate; fall back to the standard 11%
    // so switching to Full-Time starts from a sensible value.
    _epfRate = widget.profile.epfRate > 0 ? widget.profile.epfRate : 0.11;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _grossSalaryController.dispose();
    _allowancesController.dispose();
    _paydayController.dispose();
    super.dispose();
  }

  bool _validate() {
    final gross = Money.tryParse(_grossSalaryController.text);
    final allowance =
        _isIntern || _allowancesController.text.trim().isEmpty
            ? Money.zero
            : Money.tryParse(_allowancesController.text);
    final payday = int.tryParse(_paydayController.text.trim());
    if (gross == null ||
        gross.sen <= 0 ||
        allowance == null ||
        payday == null ||
        payday < 1 ||
        payday > 31) {
      setState(() {
        _incomeError =
            gross == null || gross.sen <= 0 ? 'Enter a positive amount' : null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a positive income, valid allowances and a payday from 1 to 31.',
          ),
        ),
      );
      return false;
    }
    if (_incomeError != null) {
      setState(() => _incomeError = null);
    }
    return true;
  }

  Future<void> _save() async {
    final gross = Money.tryParse(_grossSalaryController.text)!;
    final allowance =
        _isIntern || _allowancesController.text.trim().isEmpty
            ? Money.zero
            : Money.tryParse(_allowancesController.text)!;
    final payday = int.parse(_paydayController.text.trim());
    final name = _nameController.text.trim();

    await ref
        .read(profileRepositoryProvider)
        .updateSalary(
          name: name.isEmpty ? widget.profile.name : name,
          employmentType: _employmentType,
          grossSalarySen: gross.sen,
          // Allowances only apply to salaried staff; an intern's allowance
          // IS the income figure.
          fixedAllowanceSen: _isIntern ? 0 : allowance.sen,
          epfRate: _isIntern ? 0.0 : _epfRate,
          hasSocso: !_isIntern,
          hasEis: !_isIntern,
          paydayDayOfMonth: payday,
        );

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Updated profile & income settings')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    return GlassSheetScaffold(
      title: 'Profile and income',
      subtitle:
          _isIntern
              ? 'Intern allowances are take-home: no EPF, SOCSO or EIS deductions.'
              : 'Malaysian EPF, SOCSO, EIS & PCB are calculated automatically.',
      leadingIcon: Icons.badge_rounded,
      trailing: IconButton(
        tooltip: 'Close',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.close_rounded),
      ),
      bottom: SaveButton(
        label: 'Save profile',
        onValidate: _validate,
        onPressed: _save,
      ),
      children: [
        AmountHeroField(
          controller: _grossSalaryController,
          prefix: 'RM',
          label: '${_employmentType.incomeLabel} (RM)',
          hint: '0',
          errorText: _incomeError,
          onChanged: (_) {
            if (_incomeError != null) {
              setState(() => _incomeError = null);
            }
          },
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Profile',
          children: [
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              maxLength: 24,
              decoration: InputDecoration(
                labelText: 'Your Name',
                counterText: '',
                prefixIcon: Icon(
                  Icons.person_rounded,
                  color: colors.primary,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Employment Status',
              style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ChoicePills<EmploymentType>(
              options: {
                for (final type in EmploymentType.values) type: type.label,
              },
              selected: _employmentType,
              iconBuilder:
                  (type) =>
                      type.isIntern ? Icons.school_rounded : Icons.work_rounded,
              onChanged: (type) => setState(() => _employmentType = type),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Pay schedule & deductions',
          children: [
            if (!_isIntern) ...[
              TextField(
                controller: _allowancesController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Fixed Allowances (Transport / Phone)',
                  prefixText: 'RM ',
                  prefixIcon: Icon(
                    Icons.card_giftcard_rounded,
                    color: colors.accent,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _paydayController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Payday (1–31, 31 = last day)',
                prefixIcon: Icon(
                  Icons.calendar_month_rounded,
                  color: colors.primary,
                  size: 20,
                ),
              ),
            ),
            if (!_isIntern) ...[
              const SizedBox(height: 14),
              Text(
                'EPF (KWSP) Employee Contribution Rate',
                style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ChoicePills<int>(
                options: const {11: '11% (Standard)', 9: '9% (Reduced)'},
                selected: (_epfRate * 100).round(),
                iconBuilder: (_) => Icons.account_balance_rounded,
                onChanged: (pct) => setState(() => _epfRate = pct / 100.0),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
