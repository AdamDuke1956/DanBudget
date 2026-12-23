import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback/sound_fx.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/glass.dart';
import '../../data/providers/database_providers.dart';
import '../../domain/engine/employment_type.dart';
import '../../domain/engine/net_salary_calculator.dart';
import 'widgets/employment_step.dart';
import 'widgets/income_step.dart';
import 'widgets/name_step.dart';
import 'widgets/onboarding_widgets.dart';
import 'widgets/payday_step.dart';

/// First-run wizard: name -> employment type -> income -> payday & starters.
///
/// On completion the profile is saved with `isOnboarded = true`; the root
/// router (`AppRoot`) reacts to the profile stream and swaps in the main app.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const int _totalSteps = 4;
  static const int _lastStep = _totalSteps - 1;
  static const Duration _pageDuration = Duration(milliseconds: 220);

  final PageController _pageController = PageController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _incomeController = TextEditingController();

  int _step = 0;
  bool _saving = false;

  EmploymentType? _employmentType;
  double _epfRate = 0.11;
  int _payday = 25;

  /// True once the user typed / tapped an amount, so we stop overwriting it
  /// with the default when they switch employment type.
  bool _incomeEdited = false;
  final _opening = TextEditingController();
  final Set<String> _starterIds = {};

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _opening.dispose();
    _incomeController.dispose();
    super.dispose();
  }

  double get _incomeRinggit =>
      IncomeStep.parseRinggit(_incomeController.text) ?? 0;

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _nameController.text.trim().isNotEmpty;
      case 1:
        return _employmentType != null;
      case 2:
        final amount = _incomeRinggit;
        return amount > 0 && amount <= 999999;
      default:
        return true;
    }
  }

  Money get _netIncome {
    final type = _employmentType ?? EmploymentType.intern;
    return NetSalaryCalculator.calculate(
      grossSalary: Money.fromRinggit(_incomeRinggit),
      employmentType: type,
      epfRate: _epfRate,
    ).netSalary;
  }

  void _onEmploymentSelected(EmploymentType type) {
    setState(() {
      _employmentType = type;
      if (!_incomeEdited) {
        _incomeController.text = type.isIntern ? '900' : '3000';
      }
    });
  }

  void _onIncomeChanged(String _) => setState(() => _incomeEdited = true);

  void _onIncomePreset(int ringgit) {
    setState(() {
      _incomeEdited = true;
      _incomeController.text = ringgit.toString();
    });
  }

  void _onStarterToggled(String id) {
    setState(() {
      if (!_starterIds.add(id)) _starterIds.remove(id);
    });
  }

  Future<void> _goToStep(int step) async {
    FocusScope.of(context).unfocus();
    SoundFx.play(Sfx.select);
    setState(() => _step = step);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(step);
      return;
    }
    await _pageController.animateToPage(
      step,
      duration: _pageDuration,
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _next() async {
    if (!_canContinue || _saving) return;
    if (_step < _lastStep) {
      await _goToStep(_step + 1);
    } else {
      await _finish();
    }
  }

  Future<void> _back() async {
    if (_step == 0 || _saving) return;
    await _goToStep(_step - 1);
  }

  Future<void> _finish() async {
    final type = _employmentType;
    if (type == null) return;

    final opening = Money.tryParse(_opening.text);
    if (_opening.text.trim().isNotEmpty && opening == null) {
      SoundFx.play(Sfx.error);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid balance or leave it blank.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);

    try {
      await ref
          .read(profileRepositoryProvider)
          .completeOnboarding(
            name: _nameController.text,
            employmentType: type,
            incomeSen: Money.fromRinggit(_incomeRinggit).sen,
            paydayDayOfMonth: _payday,
            epfRate: _epfRate,
            openingBalanceSen: opening?.sen,
            starterCommitments:
                kStarterOptions
                    .where((o) => _starterIds.contains(o.id))
                    .map((o) => o.toCommitment())
                    .toList(),
          );
      SoundFx.play(Sfx.success);
      // Success: the profile stream emits isOnboarded = true and AppRoot
      // swaps this screen out, so there is nothing else to do here.
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't save your setup. Please try again."),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AuroraBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  children: [
                    _buildTopBar(context),
                    Expanded(
                      child: PageView(
                        controller: _pageController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          _StepPage(
                            child: NameStep(
                              controller: _nameController,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: _next,
                            ),
                          ),
                          _StepPage(
                            child: EmploymentStep(
                              selected: _employmentType,
                              onSelected: _onEmploymentSelected,
                            ),
                          ),
                          _StepPage(
                            child: IncomeStep(
                              employmentType:
                                  _employmentType ?? EmploymentType.intern,
                              controller: _incomeController,
                              onChanged: _onIncomeChanged,
                              onPresetSelected: _onIncomePreset,
                              epfRate: _epfRate,
                              onEpfRateChanged:
                                  (v) => setState(() => _epfRate = v),
                            ),
                          ),
                          _StepPage(
                            child: PaydayStep(
                              opening: _opening,
                              employmentType:
                                  _employmentType ?? EmploymentType.intern,
                              netIncome: _netIncome,
                              payday: _payday,
                              onPaydayChanged:
                                  (v) => setState(() => _payday = v),
                              selectedStarterIds: _starterIds,
                              onStarterToggled: _onStarterToggled,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildBottomBar(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final colors = AppColors.of(context);
    final animDuration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 20, 4),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: AnimatedOpacity(
              duration: animDuration,
              opacity: _step == 0 ? 0 : 1,
              child: IconButton(
                key: const Key('onboarding_back_button'),
                tooltip: 'Previous step',
                onPressed: _step == 0 ? null : _back,
                icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
              ),
            ),
          ),
          Expanded(
            child: OnboardingProgressBar(
              currentStep: _step,
              totalSteps: _totalSteps,
            ),
          ),
          const SizedBox(width: 12),
          AnimatedSwitcher(
            duration: animDuration,
            child: Text(
              '${_step + 1}/$_totalSteps',
              key: ValueKey(_step),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final colors = AppColors.of(context);
    final isLast = _step == _lastStep;
    final enabled = _canContinue && !_saving;
    final animDuration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: SizedBox(
        width: double.infinity,
        child: PressableScale(
          child: FilledButton(
            key: const Key('onboarding_continue_button'),
            onPressed: enabled ? _next : null,
            child: AnimatedSwitcher(
              duration: animDuration,
              child:
                  _saving
                      ? SizedBox(
                        key: const ValueKey('saving'),
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: colors.onPrimary,
                        ),
                      )
                      : Text(
                        isLast ? 'Create budget' : 'Continue',
                        key: ValueKey(isLast),
                        textAlign: TextAlign.center,
                      ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Each step scrolls independently when the keyboard is visible.
class _StepPage extends StatelessWidget {
  const _StepPage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: child,
    );
  }
}
