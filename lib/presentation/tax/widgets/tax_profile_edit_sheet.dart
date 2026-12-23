import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/repositories/tax_repository.dart';
import '../../../domain/engine/lhdn_tax_engine.dart';

class TaxProfileEditSheet extends ConsumerStatefulWidget {
  final TaxYearProfileData initialProfile;
  final Money defaultAnnualPcb;

  const TaxProfileEditSheet({
    super.key,
    required this.initialProfile,
    required this.defaultAnnualPcb,
  });

  @override
  ConsumerState<TaxProfileEditSheet> createState() =>
      _TaxProfileEditSheetState();
}

class _TaxProfileEditSheetState extends ConsumerState<TaxProfileEditSheet> {
  late final TextEditingController _bonusCtrl;
  late final TextEditingController _otherIncomeCtrl;
  late final TextEditingController _pcbOverrideCtrl;
  late final TextEditingController _zakatCtrl;

  late final TextEditingController _volEpfCtrl;
  late final TextEditingController _lifeInsCtrl;
  late final TextEditingController _medInsCtrl;
  late final TextEditingController _prsCtrl;
  late final TextEditingController _sspnCtrl;

  late final TextEditingController _higherEdCtrl;
  late final TextEditingController _upskillingCtrl;
  late final TextEditingController _housingInterestCtrl;

  late final TextEditingController _aiCtrl;
  late final TextEditingController _internetCtrl;
  late final TextEditingController _booksCtrl;
  late final TextEditingController _devicesCtrl;
  late final TextEditingController _coursesCtrl;

  late final TextEditingController _sportsEqCtrl;
  late final TextEditingController _sportsGymCtrl;
  late final TextEditingController _sportsCompCtrl;

  late final TextEditingController _medSeriousCtrl;
  late final TextEditingController _medCheckupCtrl;
  late final TextEditingController _medDentalCtrl;
  late final TextEditingController _medVaccineCtrl;

  late HousingLoanTier _housingTier;
  late bool _useCustomPcb;

  String _senToInput(int sen) {
    if (sen <= 0) return '';
    final rm = sen / 100.0;
    return rm == rm.roundToDouble()
        ? rm.toInt().toString()
        : rm.toStringAsFixed(2);
  }

  int _inputToSen(String text) {
    final parsed = Money.tryParse(text);
    return parsed?.sen ?? 0;
  }

  @override
  void initState() {
    super.initState();
    final p = widget.initialProfile;
    _useCustomPcb = p.annualPcbOverrideSen != null;
    _housingTier = p.housingLoanTier;

    _bonusCtrl = TextEditingController(text: _senToInput(p.annualBonusSen));
    _otherIncomeCtrl = TextEditingController(
      text: _senToInput(p.annualOtherIncomeSen),
    );
    _pcbOverrideCtrl = TextEditingController(
      text:
          p.annualPcbOverrideSen != null
              ? _senToInput(p.annualPcbOverrideSen!)
              : _senToInput(widget.defaultAnnualPcb.sen),
    );
    _zakatCtrl = TextEditingController(text: _senToInput(p.zakatFitrahSen));

    _volEpfCtrl = TextEditingController(text: _senToInput(p.voluntaryEpfSen));
    _lifeInsCtrl = TextEditingController(text: _senToInput(p.lifeInsuranceSen));
    _medInsCtrl = TextEditingController(
      text: _senToInput(p.medicalInsuranceSen),
    );
    _prsCtrl = TextEditingController(text: _senToInput(p.prsAnnuitySen));
    _sspnCtrl = TextEditingController(text: _senToInput(p.sspnNetSavingsSen));

    _higherEdCtrl = TextEditingController(
      text: _senToInput(p.higherEducationSen),
    );
    _upskillingCtrl = TextEditingController(text: _senToInput(p.upskillingSen));
    _housingInterestCtrl = TextEditingController(
      text: _senToInput(p.housingLoanInterestSen),
    );

    _aiCtrl = TextEditingController(text: _senToInput(p.lifestyleAiSen));
    _internetCtrl = TextEditingController(
      text: _senToInput(p.lifestyleInternetSen),
    );
    _booksCtrl = TextEditingController(text: _senToInput(p.lifestyleBooksSen));
    _devicesCtrl = TextEditingController(
      text: _senToInput(p.lifestyleDevicesSen),
    );
    _coursesCtrl = TextEditingController(
      text: _senToInput(p.lifestyleCoursesSen),
    );

    _sportsEqCtrl = TextEditingController(
      text: _senToInput(p.sportsEquipmentSen),
    );
    _sportsGymCtrl = TextEditingController(
      text: _senToInput(p.sportsGymFacilitySen),
    );
    _sportsCompCtrl = TextEditingController(
      text: _senToInput(p.sportsCompetitionSen),
    );

    _medSeriousCtrl = TextEditingController(
      text: _senToInput(p.medicalSeriousFertilitySen),
    );
    _medCheckupCtrl = TextEditingController(
      text: _senToInput(p.medicalCheckupMentalSen),
    );
    _medDentalCtrl = TextEditingController(
      text: _senToInput(p.medicalDentalSen),
    );
    _medVaccineCtrl = TextEditingController(
      text: _senToInput(p.medicalVaccinationSen),
    );
  }

  @override
  void dispose() {
    for (final c in [
      _bonusCtrl,
      _otherIncomeCtrl,
      _pcbOverrideCtrl,
      _zakatCtrl,
      _volEpfCtrl,
      _lifeInsCtrl,
      _medInsCtrl,
      _prsCtrl,
      _sspnCtrl,
      _higherEdCtrl,
      _upskillingCtrl,
      _housingInterestCtrl,
      _aiCtrl,
      _internetCtrl,
      _booksCtrl,
      _devicesCtrl,
      _coursesCtrl,
      _sportsEqCtrl,
      _sportsGymCtrl,
      _sportsCompCtrl,
      _medSeriousCtrl,
      _medCheckupCtrl,
      _medDentalCtrl,
      _medVaccineCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final updated = widget.initialProfile.copyWith(
      annualBonusSen: _inputToSen(_bonusCtrl.text),
      annualOtherIncomeSen: _inputToSen(_otherIncomeCtrl.text),
      annualPcbOverrideSen:
          _useCustomPcb ? _inputToSen(_pcbOverrideCtrl.text) : null,
      clearPcbOverride: !_useCustomPcb,
      zakatFitrahSen: _inputToSen(_zakatCtrl.text),
      voluntaryEpfSen: _inputToSen(_volEpfCtrl.text),
      lifeInsuranceSen: _inputToSen(_lifeInsCtrl.text),
      medicalInsuranceSen: _inputToSen(_medInsCtrl.text),
      prsAnnuitySen: _inputToSen(_prsCtrl.text),
      sspnNetSavingsSen: _inputToSen(_sspnCtrl.text),
      higherEducationSen: _inputToSen(_higherEdCtrl.text),
      upskillingSen: _inputToSen(_upskillingCtrl.text),
      housingLoanTier: _housingTier,
      housingLoanInterestSen:
          _housingTier == HousingLoanTier.none
              ? 0
              : _inputToSen(_housingInterestCtrl.text),
      lifestyleAiSen: _inputToSen(_aiCtrl.text),
      lifestyleInternetSen: _inputToSen(_internetCtrl.text),
      lifestyleBooksSen: _inputToSen(_booksCtrl.text),
      lifestyleDevicesSen: _inputToSen(_devicesCtrl.text),
      lifestyleCoursesSen: _inputToSen(_coursesCtrl.text),
      sportsEquipmentSen: _inputToSen(_sportsEqCtrl.text),
      sportsGymFacilitySen: _inputToSen(_sportsGymCtrl.text),
      sportsCompetitionSen: _inputToSen(_sportsCompCtrl.text),
      medicalSeriousFertilitySen: _inputToSen(_medSeriousCtrl.text),
      medicalCheckupMentalSen: _inputToSen(_medCheckupCtrl.text),
      medicalDentalSen: _inputToSen(_medDentalCtrl.text),
      medicalVaccinationSen: _inputToSen(_medVaccineCtrl.text),
      updatedAt: DateTime.now(),
    );

    await ref.read(taxRepositoryProvider).saveTaxYearProfile(updated);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    return GlassSheetScaffold(
      title: 'YA ${widget.initialProfile.assessmentYear} tax profile',
      subtitle: 'Income adjustments, PCB override & statutory reliefs',
      leadingIcon: Icons.tune_rounded,
      trailing: IconButton(
        tooltip: 'Close',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.close_rounded),
      ),
      bottom: SaveButton(label: 'Save tax profile', onPressed: _save),
      children: [
        FormSection(
          title: '1. Annual Income, PCB & Zakat Rebate',
          caption:
              'Base salary & statutory EPF/SOCSO/EIS sync automatically from your Plan payslip.',
          children: [
            _MoneyField(
              label: 'Annual Bonuses (RM)',
              hint: '0.00',
              controller: _bonusCtrl,
            ),
            _MoneyField(
              label: 'Other Taxable Income (RM)',
              hint: 'Freelance, commissions, side income',
              controller: _otherIncomeCtrl,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Override Annual PCB Paid (Potongan Cukai Bulanan)',
                style: text.titleMedium?.copyWith(fontSize: 13.5),
              ),
              subtitle: Text(
                'Default from payslip: ${widget.defaultAnnualPcb.formatted}/year',
                style: text.bodySmall,
              ),
              value: _useCustomPcb,
              onChanged: (val) {
                SoundFx.play(Sfx.select);
                setState(() => _useCustomPcb = val);
              },
            ),
            if (_useCustomPcb) ...[
              const SizedBox(height: 8),
              _MoneyField(
                label: 'Total PCB Deducted for the Year (EA Form) (RM)',
                hint: '0.00',
                controller: _pcbOverrideCtrl,
              ),
            ],
            const SizedBox(height: 4),
            _MoneyField(
              label: 'Zakat / Fitrah Paid (1:1 Direct Tax Rebate) (RM)',
              hint: 'Deducts 100% ringgit-for-ringgit from tax',
              controller: _zakatCtrl,
              isLast: true,
            ),
          ],
        ),
        const SizedBox(height: 16),
        FormSection(
          title: '2. Insurance, Retirement & SSPN Reliefs',
          caption:
              'Strict statutory caps are automatically enforced by the engine.',
          children: [
            _MoneyField(
              label: 'Voluntary EPF (KWSP i-Saraan / Self Top-Up) (RM)',
              hint: 'Shares RM4,000 EPF sub-cap with statutory EPF',
              controller: _volEpfCtrl,
            ),
            _MoneyField(
              label: 'Life Insurance / Family Takaful Premiums (RM)',
              hint: 'Up to RM3,000 (+ unutilized EPF up to RM7,000 total)',
              controller: _lifeInsCtrl,
            ),
            _MoneyField(
              label: 'Medical & Education Insurance / Takaful (RM)',
              hint: 'Capped at RM4,000',
              controller: _medInsCtrl,
            ),
            _MoneyField(
              label: 'Private Retirement Scheme (PRS) / Deferred Annuity (RM)',
              hint: 'Capped at RM3,000',
              controller: _prsCtrl,
            ),
            _MoneyField(
              label: 'SSPN Net Savings (Deposits minus Withdrawals) (RM)',
              hint: 'Capped at RM8,000',
              controller: _sspnCtrl,
              isLast: true,
            ),
          ],
        ),
        const SizedBox(height: 16),
        FormSection(
          title: '3. Self Education & First-Time Homebuyer Loan',
          caption: 'Education capped at RM7,000 (Upskilling sub-cap RM2,000).',
          children: [
            _MoneyField(
              label: 'Higher Education / Professional Qualifications (RM)',
              hint: 'Masters, PhD, or approved courses (up to RM7,000)',
              controller: _higherEdCtrl,
            ),
            _MoneyField(
              label: 'Upskilling & Self-Enhancement Courses (RM)',
              hint: 'Sub-capped at RM2,000 within RM7,000 Education pot',
              controller: _upskillingCtrl,
            ),
            DropdownButtonFormField<HousingLoanTier>(
              value: _housingTier,
              isExpanded: true,
              dropdownColor: colors.surfaceHigh,
              decoration: const InputDecoration(
                labelText: 'First-Time Homebuyer Housing Loan Interest Tier',
              ),
              items:
                  HousingLoanTier.values
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: Text(t.label, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
              onChanged: (val) {
                if (val != null) {
                  SoundFx.play(Sfx.select);
                  setState(() => _housingTier = val);
                }
              },
            ),
            if (_housingTier != HousingLoanTier.none) ...[
              const SizedBox(height: 12),
              _MoneyField(
                label: 'Annual Housing Loan Interest Paid (RM)',
                hint: 'Capped at ${_housingTier.annualCap.formatted}',
                controller: _housingInterestCtrl,
                isLast: true,
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        FormSection(
          title: '4. Direct Lifestyle, Sports & Medical Totals',
          caption:
              'Optional base totals in addition to itemized receipts logged in the Receipt Classifier.',
          children: [
            _MoneyField(
              label:
                  'Lifestyle: AI Subscriptions (ChatGPT, Claude, Copilot) (RM)',
              hint: 'Shares RM2,500 Gaya Hidup cap',
              controller: _aiCtrl,
            ),
            _MoneyField(
              label: 'Lifestyle: Home Broadband & Mobile Internet (RM)',
              hint: 'Shares RM2,500 Gaya Hidup cap',
              controller: _internetCtrl,
            ),
            _MoneyField(
              label: 'Lifestyle: Books, Journals & Magazines (RM)',
              hint: 'Shares RM2,500 Gaya Hidup cap',
              controller: _booksCtrl,
            ),
            _MoneyField(
              label: 'Lifestyle: Smartphone, Tablet, PC / Laptop (RM)',
              hint: 'Shares RM2,500 Gaya Hidup cap',
              controller: _devicesCtrl,
            ),
            _MoneyField(
              label: 'Lifestyle: Hobby / Self-Improvement Courses (RM)',
              hint: 'Shares RM2,500 Gaya Hidup cap',
              controller: _coursesCtrl,
            ),
            _MoneyField(
              label: 'Sports: Equipment (Excludes Shoes/Apparel) (RM)',
              hint: 'Shares RM1,000 Sports cap',
              controller: _sportsEqCtrl,
            ),
            _MoneyField(
              label: 'Sports: Gym Membership & Facility Rental (RM)',
              hint: 'Shares RM1,000 Sports cap',
              controller: _sportsGymCtrl,
            ),
            _MoneyField(
              label: 'Sports: Competition Registration Fees (RM)',
              hint: 'Shares RM1,000 Sports cap',
              controller: _sportsCompCtrl,
            ),
            _MoneyField(
              label: 'Medical: Serious Diseases & Fertility (RM)',
              hint: 'Shares RM10,000 Medical cap',
              controller: _medSeriousCtrl,
            ),
            _MoneyField(
              label: 'Medical: Full Checkup / Mental Health / COVID (RM)',
              hint: 'Sub-capped at RM1,000',
              controller: _medCheckupCtrl,
            ),
            _MoneyField(
              label: 'Medical: Dental Treatment (RM)',
              hint: 'Sub-capped at RM1,000',
              controller: _medDentalCtrl,
            ),
            _MoneyField(
              label: 'Medical: Vaccinations (RM)',
              hint: 'Sub-capped at RM1,000',
              controller: _medVaccineCtrl,
              isLast: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _MoneyField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool isLast;

  const _MoneyField({
    required this.label,
    required this.hint,
    required this.controller,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixText: 'RM ',
        ),
      ),
    );
  }
}
