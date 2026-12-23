import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/feedback/sound_fx.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/animated_counter.dart';
import '../../core/widgets/form_kit.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/ledger.dart';
import '../../core/widgets/save_button.dart';
import '../../core/widgets/surface_card.dart';
import '../../data/providers/database_providers.dart';
import '../../data/providers/tax_provider.dart';
import '../../data/services/backup_service.dart';
import '../../domain/engine/lhdn_tax_engine.dart';
import 'widgets/log_tax_receipt_sheet.dart';
import 'widgets/tax_profile_edit_sheet.dart';

class TaxOptimizerScreen extends ConsumerStatefulWidget {
  const TaxOptimizerScreen({super.key});

  @override
  ConsumerState<TaxOptimizerScreen> createState() => _TaxOptimizerScreenState();
}

class _TaxOptimizerScreenState extends ConsumerState<TaxOptimizerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _showCalcDetails = false;
  final TextEditingController _simDescCtrl = TextEditingController(
    text: 'Home broadband bill',
  );
  final TextEditingController _simAmountCtrl = TextEditingController(
    text: '100',
  );

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _simDescCtrl.dispose();
    _simAmountCtrl.dispose();
    super.dispose();
  }

  void _openEditProfileSheet(TaxDashboardData data) {
    final defaultAnnualPcb = Money(data.monthlyPayslip.pcbTax.sen * 12);
    showGlassSheet<void>(
      context,
      builder:
          (_) => TaxProfileEditSheet(
            initialProfile: data.taxProfile,
            defaultAnnualPcb: defaultAnnualPcb,
          ),
    );
  }

  void _openLogReceiptSheet(
    TaxDashboardData data, {
    LhdnReliefBucket? initialBucket,
    String? initialTitle,
    Money? initialAmount,
  }) {
    showGlassSheet<void>(
      context,
      builder:
          (_) => LogTaxReceiptSheet(
            assessmentYear: data.assessmentYear,
            currentInput: data.taxInput,
            initialBucket: initialBucket,
            initialTitle: initialTitle,
            initialAmount: initialAmount,
          ),
    );
  }

  Future<void> _copyEFilingSummary(TaxDashboardData data) async {
    final r = data.taxResult;
    var versionSuffix = '';
    try {
      final raw = await BackupService.version();
      final clean = raw.split('+').first.trim();
      if (clean.isNotEmpty) {
        versionSuffix = ' v$clean';
      }
    } catch (_) {}
    final buffer =
        StringBuffer()
          ..writeln(
            '=== LHDN FORM BE SUMMARY (YA ${data.assessmentYear}) — DANBUDGET$versionSuffix ===',
          )
          ..writeln(
            '1. Total Annual Gross Income: ${r.totalGrossIncome.formatted}',
          )
          ..writeln(
            '2. Total Statutory Reliefs (Pelepasan Cukai): -${r.totalStatutoryReliefs.formatted}',
          )
          ..writeln(
            '3. Chargeable Income (Pendapatan Bercukai): ${r.chargeableIncome.formatted}',
          )
          ..writeln(
            '4. Calculated Tax (Marginal Bracket ${r.marginalRatePercentLabel}): ${r.calculatedTaxBeforeRebates.formatted}',
          )
          ..writeln(
            '5. Total Rebates (Individual RM400 + Zakat 1:1): -${r.totalTaxRebates.formatted}',
          )
          ..writeln('   Final Tax Charged: ${r.finalCalculatedTax.formatted}')
          ..writeln('   PCB Paid: ${r.annualPcbPaid.formatted}')
          ..writeln(
            r.isRefund
                ? '6. Estimated Tax Refund: +${r.estimatedRefund.formatted}'
                : '6. Additional Tax Payable: -${r.additionalTaxPayable.formatted}',
          )
          ..writeln('\n--- STATUTORY RELIEF BUCKETS ---');

    for (final b in r.buckets) {
      buffer.writeln('- ${b.formatCapStatus(short: false)}');
    }
    buffer.writeln('\n${r.complianceReminder}');

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    SoundFx.play(Sfx.success);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('LHDN Form BE e-Filing summary copied to clipboard!'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final taxAsync = ref.watch(taxDashboardProvider);
    final selectedYear = ref.watch(selectedTaxYearProvider);
    final currentYear = DateTime.now().year;
    final years = [currentYear - 1, currentYear, currentYear + 1];

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: Text('Income tax', style: text.titleLarge),
        actions: [
          Center(
            child: GlassPanel(
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              borderColor: colors.primary.withValues(alpha: 0.3),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value:
                      years.contains(selectedYear) ? selectedYear : currentYear,
                  isDense: true,
                  dropdownColor: colors.surfaceHigh,
                  iconEnabledColor: colors.primary,
                  style: text.labelLarge?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  items:
                      years
                          .map(
                            (y) => DropdownMenuItem<int>(
                              value: y,
                              child: Text('YA $y'),
                            ),
                          )
                          .toList(),
                  onChanged: (y) {
                    if (y != null) {
                      SoundFx.play(Sfx.select);
                      ref.read(selectedTaxYearProvider.notifier).setYear(y);
                    }
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: colors.primary,
          unselectedLabelColor: colors.textSecondary,
          indicatorColor: colors.primary,
          dividerColor: colors.glassBorder,
          labelStyle: text.labelLarge?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          tabs: const [
            Tab(text: 'Summary'),
            Tab(text: 'Receipts'),
            Tab(text: 'Brackets & advice'),
          ],
        ),
      ),
      body: AuroraBackground(
        child: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: taxAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error:
                    (_, __) => LoadFailure(
                      'Couldn’t load your tax estimate.',
                      retry: () {
                        ref.invalidate(taxYearProfileStreamProvider);
                        ref.invalidate(taxReceiptClaimsStreamProvider);
                      },
                    ),
                data:
                    (data) => TabBarView(
                      controller: _tabController,
                      children: [
                        _buildOverviewAndReliefsTab(context, colors, data),
                        _buildClassifierAndSimulatorTab(context, colors, data),
                        _buildAdvisorAndBracketsTab(context, colors, data),
                      ],
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewAndReliefsTab(
    BuildContext context,
    AppPalette colors,
    TaxDashboardData data,
  ) {
    final r = data.taxResult;
    final text = Theme.of(context).textTheme;
    final gutter = pageGutter(context);
    final heroTone =
        r.netRefundOrPayable.sen == 0
            ? colors.primary
            : r.isRefund
            ? colors.success
            : colors.warning;

    return ListView(
      padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 32),
      children: [
        FadeSlideIn(
          index: 0,
          child: GlassPanel(
            radius: 24,
            padding: const EdgeInsets.all(20),
            borderColor: heroTone.withValues(alpha: 0.32),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                heroTone.withValues(alpha: colors.isDark ? 0.14 : 0.10),
                colors.glassFill,
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'LHDN Form BE · ${r.netRefundOrPayable.sen == 0
                      ? "No balance due"
                      : r.isRefund
                      ? "Estimated refund"
                      : "Estimated payable"}',
                  style: text.titleMedium?.copyWith(color: heroTone),
                ),
                const SizedBox(height: 6),
                LedgerAmount(
                  (r.isRefund ? r.estimatedRefund : r.additionalTaxPayable).sen,
                  primary: true,
                ),
                const SizedBox(height: 6),
                Text(
                  'Marginal rate ${r.marginalRatePercentLabel} · Effective rate ${(r.effectiveTaxRate * 100).toStringAsFixed(1)}%',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PressableScale(
                      child: FilledButton.icon(
                        onPressed: () => _openLogReceiptSheet(data),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add receipt'),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _openEditProfileSheet(data),
                      child: const Text('Edit tax profile'),
                    ),
                    IconButton(
                      tooltip: 'Copy Form BE summary',
                      onPressed: () => _copyEFilingSummary(data),
                      icon: const Icon(Icons.copy_outlined),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        FadeSlideIn(
          index: 1,
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LedgerHeading(
                  'Tax calculation',
                  action: TextButton.icon(
                    key: const Key('tax_calc_details_toggle'),
                    onPressed: () {
                      SoundFx.play(Sfx.select);
                      setState(() => _showCalcDetails = !_showCalcDetails);
                    },
                    icon: AnimatedRotation(
                      turns: _showCalcDetails ? 0.5 : 0.0,
                      duration:
                          MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                      child: const Icon(Icons.expand_more_rounded, size: 18),
                    ),
                    label: Text(_showCalcDetails ? 'Hide details' : 'Details'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
                _StepRow(
                  step: '1',
                  label: 'Annual gross income',
                  sublabel:
                      'Base ${data.taxInput.annualBaseSalary.formattedCompact} + Bonus ${data.taxInput.annualBonuses.formattedCompact} + Allowances ${data.taxInput.annualTaxableAllowances.formattedCompact} + Other ${data.taxInput.annualOtherIncome.formattedCompact}',
                  value: r.totalGrossIncome.formatted,
                  showDetails: _showCalcDetails,
                  colors: colors,
                ),
                _StepRow(
                  step: '2',
                  label: 'Statutory reliefs',
                  sublabel: 'Capped claimable categories (Pelepasan Cukai)',
                  value: '-${r.totalStatutoryReliefs.formatted}',
                  valueColor: colors.success,
                  showDetails: _showCalcDetails,
                  colors: colors,
                ),
                const Divider(height: 16),
                _StepRow(
                  step: '3',
                  label: 'Chargeable income',
                  sublabel: 'Gross income minus statutory reliefs',
                  value: r.chargeableIncome.formatted,
                  isBold: true,
                  showDetails: _showCalcDetails,
                  colors: colors,
                ),
                _StepRow(
                  step: '4',
                  label: 'Tax before rebates',
                  sublabel: 'Marginal bracket ${r.marginalRatePercentLabel}',
                  value: r.calculatedTaxBeforeRebates.formatted,
                  showDetails: _showCalcDetails,
                  colors: colors,
                ),
                _StepRow(
                  step: '5',
                  label: 'Tax rebates',
                  sublabel:
                      'Individual ${r.individualRebate.formattedCompact} ${r.qualifiesForIndividualRebate ? "(<= RM35k)" : "(> RM35k)"} · Zakat ${r.zakatRebateApplied.formattedCompact}',
                  value: '-${r.totalTaxRebates.formatted}',
                  valueColor: colors.success,
                  showDetails: _showCalcDetails,
                  colors: colors,
                ),
                const Divider(height: 16),
                _StepRow(
                  step: '6',
                  label:
                      r.netRefundOrPayable.sen == 0
                          ? 'Tax balance'
                          : r.isRefund
                          ? 'Estimated refund'
                          : 'Tax payable',
                  sublabel:
                      'PCB paid (${r.annualPcbPaid.formatted}) − Final tax (${r.finalCalculatedTax.formatted})',
                  value:
                      r.netRefundOrPayable.sen == 0
                          ? Money.zero.formatted
                          : r.isRefund
                          ? '+${r.estimatedRefund.formatted}'
                          : '-${r.additionalTaxPayable.formatted}',
                  valueColor: r.isRefund ? colors.success : colors.warning,
                  isBold: true,
                  showDetails: _showCalcDetails,
                  colors: colors,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        const FadeSlideIn(index: 2, child: LedgerHeading('Reliefs and limits')),
        for (final (idx, b) in r.buckets.indexed)
          FadeSlideIn(
            index: (idx + 3).clamp(0, 8),
            child: _ReliefBucketCard(
              utilization: b,
              marginalRate: r.marginalTaxRate,
              colors: colors,
              onTapAddReceipt:
                  b.bucket == LhdnReliefBucket.individualAndDependent
                      ? null
                      : () => _openLogReceiptSheet(data, initialBucket: b.bucket),
            ),
          ),
      ],
    );
  }

  Widget _buildClassifierAndSimulatorTab(
    BuildContext context,
    AppPalette colors,
    TaxDashboardData data,
  ) {
    final text = Theme.of(context).textTheme;
    final gutter = pageGutter(context);
    final simAmount = Money.tryParse(_simAmountCtrl.text) ?? Money.zero;
    final simDesc = _simDescCtrl.text.trim();
    final validItem = simDesc.isNotEmpty && simAmount.sen > 0;
    final impact = LhdnTaxEngine.simulateExpenseImpact(
      currentInput: data.taxInput,
      description: simDesc,
      amount: simAmount,
    );

    const presets = <(String, String)>[
      ('ChatGPT Plus AI Subscription', '95'),
      ('Claude Pro AI Subscription', '95'),
      ('GitHub Copilot Personal', '45'),
      ('Unifi Home Broadband Bill', '139'),
      ('Yonex Badminton Racket', '220'),
      ('Nike Running Shoes', '350'),
      ('Full Health Screening Checkup', '300'),
      ('Dental Scaling & Treatment', '180'),
      ('PRS Voluntary Contribution', '500'),
      ('Simpan SSPN Prime Deposit', '1000'),
      ('Zakat Pendapatan Fitrah', '250'),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 32),
      children: [
        FadeSlideIn(
          index: 0,
          child: GlassPanel(
            radius: 22,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AppIcons.badge(
                      icon: Icons.calculate_outlined,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Estimate tax relief', style: text.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            'Test an item to check its relief bucket & tax saved.',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children:
                        presets.map((preset) {
                          final isSelected = _simDescCtrl.text == preset.$1;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              backgroundColor:
                                  isSelected
                                      ? colors.primary.withValues(alpha: 0.18)
                                      : colors.glassFill,
                              side: BorderSide(
                                color:
                                    isSelected
                                        ? colors.primary
                                        : colors.glassBorder,
                              ),
                              label: Text(
                                '${preset.$1} (RM${preset.$2})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight:
                                      isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                  color:
                                      isSelected
                                          ? colors.primary
                                          : colors.textSecondary,
                                ),
                              ),
                              onPressed: () {
                                SoundFx.play(Sfx.select);
                                setState(() {
                                  _simDescCtrl.text = preset.$1;
                                  _simAmountCtrl.text = preset.$2;
                                });
                              },
                            ),
                          );
                        }).toList(),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('tax_sim_desc_field'),
                  controller: _simDescCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Receipt item'),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('tax_sim_amount_field'),
                  controller: _simAmountCtrl,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    prefixText: 'RM ',
                  ),
                ),
                const SizedBox(height: 16),
                if (!validItem)
                  const InlineNote(
                    text:
                        'Enter an item and a positive amount to estimate the relief.',
                  )
                else
                  GlassPanel(
                    radius: 18,
                    padding: const EdgeInsets.all(14),
                    tint: (impact.classification.isExcludedWarn
                            ? colors.danger
                            : colors.primary)
                        .withValues(alpha: colors.isDark ? 0.10 : 0.07),
                    borderColor:
                        impact.classification.isExcludedWarn
                            ? colors.danger.withValues(alpha: 0.45)
                            : colors.primary.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ProtocolItem(
                          badge: 'Category',
                          content:
                              impact.classification.isExcludedWarn
                                  ? 'NOT ELIGIBLE — Excluded under LHDN Sports & Fitness rules (sports shoes/apparel).'
                                  : impact.classification.isZakatRebate
                                  ? 'Zakat / Fitrah (Section 6A(3) 1:1 Direct Tax Rebate)'
                                  : impact.classification.bucket != null
                                  ? '${impact.classification.bucket!.title} • ${impact.classification.subBucketTitle ?? ""}'
                                  : 'Not a statutory LHDN relief category',
                          color:
                              impact.classification.isExcludedWarn
                                  ? colors.danger
                                  : colors.primary,
                          colors: colors,
                        ),
                        const SizedBox(height: 8),
                        _ProtocolItem(
                          badge: 'Available relief',
                          content: impact.capStatusSummary,
                          color: colors.success,
                          colors: colors,
                        ),
                        const SizedBox(height: 8),
                        _ProtocolItem(
                          badge: 'Estimated tax saved',
                          content: impact.marginalImpactStatement,
                          color: colors.textPrimary,
                          colors: colors,
                        ),
                        if (impact.actionableSuggestion != null) ...[
                          const SizedBox(height: 8),
                          _ProtocolItem(
                            badge: 'Tip',
                            content: impact.actionableSuggestion!,
                            color: colors.warning,
                            colors: colors,
                          ),
                        ],
                        if (impact.classification.bucket != null &&
                            !impact.classification.isExcludedWarn) ...[
                          const SizedBox(height: 14),
                          SaveButton(
                            label: 'Save receipt · ${simAmount.formatted}',
                            onPressed: () async {
                              await ref
                                  .read(taxRepositoryProvider)
                                  .addReceiptClaim(
                                    assessmentYear: data.assessmentYear,
                                    title: simDesc,
                                    amountSen: simAmount.sen,
                                    bucket: impact.classification.bucket!,
                                    subBucketId:
                                        impact.classification.subBucketId,
                                    isAutoClassified: true,
                                  );
                              if (!context.mounted) return;
                              if (simDesc == _simDescCtrl.text.trim() &&
                                  Money.tryParse(_simAmountCtrl.text) ==
                                      simAmount) {
                                setState(() {
                                  _simDescCtrl.clear();
                                  _simAmountCtrl.clear();
                                });
                              }
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Saved “$simDesc” for YA ${data.assessmentYear}.',
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (data.unloggedCandidates.isNotEmpty) ...[
          FadeSlideIn(
            index: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LedgerHeading(
                  'From your expenses (${data.unloggedCandidates.length})',
                ),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, cand)
                          in data.unloggedCandidates.indexed) ...[
                        Builder(
                          key: ValueKey(cand.expenseWithCategory.expense.id),
                          builder: (context) {
                            final exp = cand.expenseWithCategory.expense;
                            final cls = cand.classification;
                            final expMoney = Money(exp.amountSen);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                LedgerRow(
                                  exp.note ?? 'Expense',
                                  expMoney.formatted,
                                  detail:
                                      cls.subBucketTitle ??
                                      cls.bucket?.shortTitle ??
                                      'Check eligibility',
                                  color: cls.isExcludedWarn ? colors.danger : null,
                                ),
                                if (cls.bucket != null && !cls.isExcludedWarn)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: SaveButton(
                                      label: 'Claim expense',
                                      onPressed: () async {
                                        await ref
                                            .read(taxRepositoryProvider)
                                            .addReceiptClaim(
                                              assessmentYear:
                                                  data.assessmentYear,
                                              expenseId: exp.id,
                                              title: exp.note ?? 'Expense',
                                              amountSen: exp.amountSen,
                                              bucket: cls.bucket!,
                                              subBucketId: cls.subBucketId,
                                              claimedDate: exp.date,
                                              isAutoClassified: true,
                                            );
                                      },
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        if (i < data.unloggedCandidates.length - 1)
                          const Divider(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        FadeSlideIn(
          index: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LedgerHeading(
                'Saved receipts (${data.receiptClaims.length})',
                action: TextButton.icon(
                  onPressed: () => _openLogReceiptSheet(data),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add receipt'),
                ),
              ),
              if (data.receiptClaims.isEmpty)
                GlassPanel(
                  radius: 20,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      AppIcons.badge(
                        icon: Icons.receipt_long_outlined,
                        color: colors.textSecondary,
                        size: 24,
                        containerSize: 48,
                        borderRadius: 14,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No receipts for YA ${data.assessmentYear}.',
                        textAlign: TextAlign.center,
                        style: text.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add a receipt or save one from the estimator.',
                        textAlign: TextAlign.center,
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                )
              else
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      for (final (i, claim) in data.receiptClaims.indexed) ...[
                        Builder(
                          builder: (context) {
                            final money = Money(claim.amountSen);
                            final dateStr = DateFormat(
                              'd MMM y',
                            ).format(claim.claimedDate);
                            return Row(
                              children: [
                                Expanded(
                                  child: LedgerRow(
                                    claim.title,
                                    money.formatted,
                                    detail: [
                                      claim.bucket.shortTitle,
                                      dateStr,
                                      if (claim.receiptRef.isNotEmpty)
                                        claim.receiptRef,
                                    ].join(' · '),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove receipt',
                                  onPressed: () async {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder:
                                          (dialog) => AlertDialog(
                                            scrollable: true,
                                            title: const Text(
                                              'Remove receipt?',
                                            ),
                                            content: Text(
                                              'Remove “${claim.title}” (${money.formatted}) from YA ${data.assessmentYear}? This updates your tax estimate and keeps the original expense.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed:
                                                    () => Navigator.pop(
                                                      dialog,
                                                      false,
                                                    ),
                                                child: const Text('Cancel'),
                                              ),
                                              TextButton(
                                                onPressed:
                                                    () => Navigator.pop(
                                                      dialog,
                                                      true,
                                                    ),
                                                child: Text(
                                                  'Remove',
                                                  style: TextStyle(
                                                    color: colors.danger,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                    );
                                    if (confirmed != true || !context.mounted) {
                                      return;
                                    }
                                    try {
                                      await ref
                                          .read(taxRepositoryProvider)
                                          .deleteReceiptClaim(claim.id);
                                      SoundFx.play(Sfx.delete);
                                    } catch (_) {
                                      SoundFx.play(Sfx.error);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Couldn’t remove receipt. Try again.',
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        if (i < data.receiptClaims.length - 1) const Divider(),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdvisorAndBracketsTab(
    BuildContext context,
    AppPalette colors,
    TaxDashboardData data,
  ) {
    final r = data.taxResult;
    final text = Theme.of(context).textTheme;
    final gutter = pageGutter(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 32),
      children: [
        FadeSlideIn(
          index: 0,
          child: GlassPanel(
            radius: 20,
            padding: const EdgeInsets.all(16),
            tint: colors.warning.withValues(alpha: colors.isDark ? 0.12 : 0.08),
            borderColor: colors.warning.withValues(alpha: 0.35),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcons.badge(
                  icon: Icons.verified_user_outlined,
                  color: colors.warning,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('7-year receipt rule', style: text.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        r.complianceReminder,
                        style: text.bodySmall?.copyWith(height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const FadeSlideIn(index: 1, child: LedgerHeading('Tax guidance')),
        for (final (idx, adv) in r.advisories.indexed)
          FadeSlideIn(
            index: (idx + 2).clamp(0, 8),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassPanel(
                radius: 20,
                padding: const EdgeInsets.all(16),
                borderColor:
                    adv.isWarning
                        ? colors.warning.withValues(alpha: 0.42)
                        : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          adv.isWarning
                              ? Icons.warning_amber_rounded
                              : Icons.lightbulb_outline_rounded,
                          size: 19,
                          color: adv.isWarning ? colors.warning : colors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            adv.title,
                            style: text.titleMedium?.copyWith(fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                    if (adv.estimatedMaxTaxSaved.sen > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: colors.success.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          'Save up to ${adv.estimatedMaxTaxSaved.formattedCompact}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.success,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      adv.message,
                      style: text.bodySmall?.copyWith(height: 1.42),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        FadeSlideIn(
          index: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LedgerHeading('Resident Tax Brackets (0% – 30%)'),
              Text(
                'Your chargeable income (${r.chargeableIncome.formatted}) is taxed in bands:',
                style: text.bodySmall,
              ),
              const SizedBox(height: 10),
              GlassPanel(
                radius: 20,
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Column(
                    children: [
                      for (final (i, band)
                          in LhdnTaxEngine.residentBrackets.indexed)
                        Builder(
                          builder: (context) {
                            final activeSlice =
                                r.bracketSlices
                                    .where((s) => s.bracket.label == band.label)
                                    .firstOrNull;
                            final isMarginalBand =
                                (band.rate - r.marginalTaxRate).abs() <
                                    0.0001 &&
                                r.chargeableIncome.sen > band.lowerSen;
                            final ratePct = (band.rate * 100).toStringAsFixed(
                              band.rate * 100 ==
                                      (band.rate * 100).roundToDouble()
                                  ? 0
                                  : 1,
                            );

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    isMarginalBand
                                        ? colors.primary.withValues(alpha: 0.14)
                                        : Colors.transparent,
                                border:
                                    i <
                                            LhdnTaxEngine
                                                    .residentBrackets
                                                    .length -
                                                1
                                        ? Border(
                                          bottom: BorderSide(
                                            color: colors.glassBorder,
                                          ),
                                        )
                                        : null,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          band.label,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight:
                                                isMarginalBand
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                            color:
                                                isMarginalBand
                                                    ? colors.primary
                                                    : colors.textPrimary,
                                          ),
                                        ),
                                        if (activeSlice != null)
                                          Text(
                                            'Taxed: ${activeSlice.taxableAmount.formattedCompact}',
                                            style: text.bodySmall?.copyWith(
                                              fontSize: 11.5,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 1,
                                    child: Text(
                                      '$ratePct%',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color:
                                            isMarginalBand
                                                ? colors.primary
                                                : colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      activeSlice != null
                                          ? activeSlice.taxAmount.formatted
                                          : 'RM 0.00',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight:
                                            activeSlice != null
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color:
                                            activeSlice != null
                                                ? colors.textPrimary
                                                : colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  final String step;
  final String label;
  final String sublabel;
  final String value;
  final Color? valueColor;
  final bool isBold;
  final bool showDetails;
  final AppPalette colors;

  const _StepRow({
    required this.step,
    required this.label,
    required this.sublabel,
    required this.value,
    this.valueColor,
    this.isBold = false,
    required this.showDetails,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                '$step. $label',
                style: TextStyle(
                  fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  color: valueColor ?? colors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          AnimatedDisclosure(
            expanded: showDetails,
            duration: const Duration(milliseconds: 200),
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                sublabel,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReliefBucketCard extends StatefulWidget {
  final BucketUtilization utilization;
  final double marginalRate;
  final AppPalette colors;
  final VoidCallback? onTapAddReceipt;

  const _ReliefBucketCard({
    required this.utilization,
    required this.marginalRate,
    required this.colors,
    this.onTapAddReceipt,
  });

  @override
  State<_ReliefBucketCard> createState() => _ReliefBucketCardState();
}

class _ReliefBucketCardState extends State<_ReliefBucketCard> {
  bool _showRule = false;

  @override
  Widget build(BuildContext context) {
    final u = widget.utilization;
    final colors = widget.colors;
    final text = Theme.of(context).textTheme;
    final barColor =
        u.isSaturated
            ? colors.warning
            : u.progress >= 0.75
            ? colors.primary
            : colors.success;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassPanel(
        radius: 20,
        padding: const EdgeInsets.all(16),
        borderColor:
            u.isSaturated ? colors.warning.withValues(alpha: 0.45) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    u.bucket.title,
                    style: text.titleMedium?.copyWith(fontSize: 14),
                  ),
                ),
                IconButton(
                  tooltip: _showRule ? 'Hide relief rules' : 'Relief rules',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    SoundFx.play(Sfx.select);
                    setState(() => _showRule = !_showRule);
                  },
                  icon: Icon(
                    _showRule
                        ? Icons.info_rounded
                        : Icons.info_outline_rounded,
                    size: 19,
                    color: _showRule ? colors.primary : colors.textSecondary,
                  ),
                ),
                if (widget.onTapAddReceipt != null)
                  IconButton(
                    tooltip: 'Add receipt for ${u.bucket.title}',
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onTapAddReceipt,
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      color: colors.primary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              u.formatCapStatus(short: true),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: barColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 8),
            AnimatedProgressBar(
              value: u.progress,
              color: barColor,
              backgroundColor: colors.glassFill,
              height: 7,
              borderRadius: 6,
            ),
            if (u.excessUnclaimable.sen > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Cap reached: ${u.excessUnclaimable.formatted} over ${u.annualCap.formattedCompact} earns no extra relief.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.warning,
                ),
              ),
            ],
            if (u.subBuckets.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children:
                    u.subBuckets.map((sub) {
                      final hasCap = sub.subCap != null;
                      final label =
                          hasCap
                              ? '${sub.title}: ${sub.claimedAmount.formattedCompact}/${sub.subCap!.formattedCompact}'
                              : '${sub.title}: ${sub.rawSpent.formattedCompact}';
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.glassFill,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: colors.glassBorder),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textSecondary,
                          ),
                        ),
                      );
                    }).toList(),
              ),
            ],
            AnimatedDisclosure(
              expanded: _showRule,
              duration: const Duration(milliseconds: 200),
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  u.bucket.ruleSummary,
                  style: text.bodySmall?.copyWith(fontSize: 12, height: 1.35),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProtocolItem extends StatelessWidget {
  final String badge;
  final String content;
  final Color color;
  final AppPalette colors;

  const _ProtocolItem({
    required this.badge,
    required this.content,
    required this.color,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          badge.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          content,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: color,
            height: 1.38,
          ),
        ),
      ],
    );
  }
}
