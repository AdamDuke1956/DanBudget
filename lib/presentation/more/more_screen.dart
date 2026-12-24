import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/feedback/sound_fx.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_icons.dart';
import '../../core/widgets/form_kit.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/ledger.dart';
import '../../core/widgets/surface_card.dart';
import '../../data/local/app_database.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/providers/database_providers.dart';
import '../../data/services/backup_file_service.dart';
import '../../data/services/backup_service.dart';
import '../home/widgets/pending_triage_sheet.dart';
import '../plan/widgets/salary_edit_sheet.dart';
import '../tax/tax_optimizer_screen.dart';
import 'widgets/checklist_section.dart';
import 'widgets/health_score_card.dart';
import 'widgets/notification_settings.dart';

final _versionProvider = FutureProvider((ref) => BackupService.version());
final _lastBackupProvider = FutureProvider((ref) async {
  final row =
      await ref
          .watch(databaseProvider)
          .customSelect('SELECT saved FROM backup_status WHERE id=1')
          .getSingleOrNull();
  return row == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(row.read<int>('saved'));
});

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(_lastBackupProvider).value;
    final version = ref.watch(_versionProvider).value;
    final mode = ref.watch(themeModeProvider);
    final textSize = ref.watch(textSizeProvider);
    final feedback = ref.watch(feedbackSettingsProvider);
    final colors = AppColors.of(context);
    final gutter = pageGutter(context);
    final text = Theme.of(context).textTheme;
    final bottomPadding = 24.0 + MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(dashboardStateProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error:
                  (_, __) => LoadFailure(
                    'Couldn’t load your profile.',
                    retry: () => ref.invalidate(dashboardStateProvider),
                  ),
              data: (state) {
                final profile = state.profile;
                final displayName =
                    profile.name.trim().isEmpty
                        ? 'Profile'
                        : profile.name.trim();
                final initial = displayName.characters.first.toUpperCase();

                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    16,
                    gutter,
                    bottomPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                    FadeSlideIn(
                      index: 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const LedgerHeading('More', page: true),
                          GlassPanel(
                            radius: 24,
                            tint: Color.alphaBlend(
                              colors.primary.withValues(
                                alpha: colors.isDark ? 0.14 : 0.06,
                              ),
                              colors.surface,
                            ),
                            borderColor: colors.primary.withValues(alpha: 0.42),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 52,
                                      height: 52,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: colors.primary,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        initial,
                                        style: text.headlineSmall?.copyWith(
                                          fontSize: 22,
                                          color: colors.onPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            displayName,
                                            style: text.titleLarge,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${state.employmentType.label} · Payday ${profile.paydayDayOfMonth == 31 ? 'Last day' : 'on day ${profile.paydayDayOfMonth}'}',
                                            style: text.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    Text(
                                      'Gross · ${state.netSalary.grossSalary.formatted}',
                                      style: text.bodyMedium?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        SoundFx.play(Sfx.tap);
                                        SalaryEditSheet.show(context, profile);
                                      },
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Edit profile'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      index: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const LedgerHeading('Display & comfort'),
                          SurfaceCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      AppIcons.badge(
                                        icon: Icons.text_fields_rounded,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Text size',
                                              style: text.titleMedium,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Make words and numbers bigger',
                                              style: text.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ChoicePills<AppTextSize>(
                                  options: {
                                    for (final size in AppTextSize.values)
                                      size: size.displayName,
                                  },
                                  selected: textSize,
                                  onChanged: (next) {
                                    ref
                                        .read(textSizeProvider.notifier)
                                        .setTextSize(next);
                                  },
                                ),
                                const Divider(height: 24),
                                for (final choice in [
                                  AppThemeMode.whiteRed,
                                  AppThemeMode.darkGreen,
                                ])
                                  RadioListTile<AppThemeMode>(
                                    value: choice,
                                    groupValue: mode,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      choice.displayName,
                                      style: text.titleMedium,
                                    ),
                                    secondary: AppIcons.badge(
                                      icon:
                                          choice.isDark
                                              ? Icons.dark_mode_outlined
                                              : Icons.light_mode_outlined,
                                      color:
                                          mode == choice
                                              ? colors.primary
                                              : colors.textSecondary,
                                    ),
                                    onChanged: (_) {
                                      SoundFx.play(Sfx.select);
                                      ref
                                          .read(themeModeProvider.notifier)
                                          .setTheme(choice);
                                    },
                                  ),
                                const Divider(height: 16),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  secondary: AppIcons.badge(
                                    icon:
                                        feedback.soundOn
                                            ? Icons.volume_up_rounded
                                            : Icons.volume_off_rounded,
                                    color:
                                        feedback.soundOn
                                            ? colors.primary
                                            : colors.textSecondary,
                                  ),
                                  title: Text(
                                    'Sound effects',
                                    style: text.titleMedium,
                                  ),
                                  subtitle: Text(
                                    'Tap & save audio cues',
                                    style: text.bodySmall,
                                  ),
                                  value: feedback.soundOn,
                                  onChanged:
                                      (v) => ref
                                          .read(
                                            feedbackSettingsProvider.notifier,
                                          )
                                          .setSoundOn(v),
                                ),
                                const Divider(height: 16),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  secondary: AppIcons.badge(
                                    icon: Icons.vibration_rounded,
                                    color:
                                        feedback.hapticsOn
                                            ? colors.primary
                                            : colors.textSecondary,
                                  ),
                                  title: Text(
                                    'Haptic feedback',
                                    style: text.titleMedium,
                                  ),
                                  subtitle: Text(
                                    'Subtle touch vibrations',
                                    style: text.bodySmall,
                                  ),
                                  value: feedback.hapticsOn,
                                  onChanged:
                                      (v) => ref
                                          .read(
                                            feedbackSettingsProvider.notifier,
                                          )
                                          .setHapticsOn(v),
                                ),
                                const Divider(height: 16),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  secondary: AppIcons.badge(
                                    icon: Icons.fingerprint_rounded,
                                    color:
                                        profile.biometricLockEnabled
                                            ? colors.primary
                                            : colors.textSecondary,
                                  ),
                                  title: Text(
                                    'Biometric lock',
                                    style: text.titleMedium,
                                  ),
                                  subtitle: Text(
                                    'Require biometrics on launch',
                                    style: text.bodySmall,
                                  ),
                                  value: profile.biometricLockEnabled,
                                  onChanged: (val) async {
                                    if (val) {
                                      try {
                                        final auth = LocalAuthentication();
                                        final canCheck =
                                            await auth.canCheckBiometrics;
                                        final isSupported =
                                            await auth.isDeviceSupported();

                                        if (!canCheck && !isSupported) {
                                          SoundFx.play(Sfx.error);
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Biometrics not enrolled or unavailable on this device.',
                                                  style: TextStyle(
                                                    color: colors.warning,
                                                  ),
                                                ),
                                              ),
                                            );
                                          }
                                          return;
                                        }

                                        final didAuth = await auth.authenticate(
                                          localizedReason:
                                              'Scan fingerprint or Face ID to confirm biometric lock',
                                          options: const AuthenticationOptions(
                                            stickyAuth: true,
                                            biometricOnly: false,
                                          ),
                                        );
                                        if (!didAuth) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Biometric confirmation cancelled.',
                                                ),
                                              ),
                                            );
                                          }
                                          return;
                                        }
                                      } catch (_) {
                                        SoundFx.play(Sfx.error);
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Couldn’t verify your identity. Check your screen lock settings.',
                                                style: TextStyle(
                                                  color: colors.danger,
                                                ),
                                              ),
                                            ),
                                          );
                                        }
                                        return;
                                      }
                                    }

                                    if (!context.mounted) return;
                                    SoundFx.play(Sfx.select);
                                    await ref
                                        .read(profileRepositoryProvider)
                                        .updateProfile(
                                          UserProfileTableCompanion(
                                            biometricLockEnabled: drift.Value(
                                              val,
                                            ),
                                          ),
                                        );
                                  },
                                ),
                                const Divider(height: 16),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  secondary: AppIcons.badge(
                                    icon: Icons.insights_rounded,
                                    color:
                                        profile.aiAdviceEnabled
                                            ? colors.accent
                                            : colors.textSecondary,
                                  ),
                                  title: Text(
                                    'Cashflow advice',
                                    style: text.titleMedium,
                                  ),
                                  subtitle: Text(
                                    'Budget tips on Plan tab',
                                    style: text.bodySmall,
                                  ),
                                  value: profile.aiAdviceEnabled,
                                  onChanged: (val) {
                                    SoundFx.play(Sfx.select);
                                    ref
                                        .read(profileRepositoryProvider)
                                        .updateProfile(
                                          UserProfileTableCompanion(
                                            aiAdviceEnabled: drift.Value(val),
                                          ),
                                        );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      index: 2,
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LedgerHeading('Auto-detect transactions'),
                          NotificationSettings(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      index: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const LedgerHeading('Financial tools'),
                          SurfaceCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: Column(
                              children: [
                                if (!state.employmentType.isIntern) ...[
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: AppIcons.badge(
                                      icon: Icons.receipt_long_rounded,
                                      color: colors.primary,
                                    ),
                                    title: const Text('Income tax (Form BE)'),
                                    subtitle: const Text(
                                      'Reliefs, receipts & estimate',
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                    ),
                                    onTap: () {
                                      SoundFx.play(Sfx.tap);
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder:
                                              (_) => const TaxOptimizerScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                  const Divider(),
                                ],
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: AppIcons.badge(
                                    icon: Icons.south_west_rounded,
                                    color: colors.success,
                                  ),
                                  title: const Text('Money in'),
                                  subtitle: const Text(
                                    'Log refunds or extra income',
                                  ),
                                  trailing: const Icon(Icons.add_rounded),
                                  onTap: () {
                                    SoundFx.play(Sfx.tap);
                                    PendingTriageSheet.showManualInflow(
                                      context,
                                    );
                                  },
                                ),
                                const Divider(),
                                HealthScoreCard(health: state.healthScore),
                                const Divider(),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  shape: const Border(),
                                  collapsedShape: const Border(),
                                  leading: AppIcons.badge(
                                    icon: Icons.checklist_rounded,
                                    color: colors.accent,
                                  ),
                                  title: const Text('First salary checklist'),
                                  children: const [
                                    Padding(
                                      padding: EdgeInsets.only(bottom: 12),
                                      child: ChecklistSection(),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      index: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const LedgerHeading('Backup'),
                          SurfaceCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (saved != null) ...[
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.verified_outlined,
                                        size: 16,
                                        color: colors.success,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Last file saved · ${DateFormat('d MMM yyyy HH:mm').format(saved)}',
                                          style: text.titleMedium?.copyWith(
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                InlineNote(
                                  icon: Icons.shield_outlined,
                                  color: colors.warning,
                                  text:
                                      'Back up locally before switching devices. Store the JSON file privately.',
                                ),
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    PressableScale(
                                      child: OutlinedButton.icon(
                                        onPressed: () {
                                          SoundFx.play(Sfx.tap);
                                          _exportDataAsJson(context, ref);
                                        },
                                        icon: const Icon(
                                          Icons.download_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Export backup'),
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () {
                                        SoundFx.play(Sfx.tap);
                                        _showRestoreDialog(context, ref);
                                      },
                                      icon: const Icon(
                                        Icons.restore_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Restore backup'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    FadeSlideIn(
                      index: 5,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          'DanBudget ${version ?? ''}',
                          style: text.bodySmall,
                        ),
                      ),
                    ),
                  ],
                ),
                );
              },
            ),
      ),
    );
  }

  Future<void> _exportDataAsJson(BuildContext context, WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    final taxRepo = ref.read(taxRepositoryProvider);
    final payload = await BackupService.exportToBackupPayload(
      db,
      buildVersion: ref.read(_versionProvider).value,
      taxRepo: taxRepo,
    );
    final jsonStr = payload.jsonString;
    final fileName = BackupFileService.buildFileName();

    if (!context.mounted) return;
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.shield_outlined, color: colors.primary),
                const SizedBox(width: 10),
                const Expanded(child: Text('Export backup')),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Your personal records are ready to save safely as a single file.',
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      raised: true,
                      child: Column(
                        children: [
                          LedgerRow('Accounts', '${payload.accountCount}'),
                          const Divider(),
                          LedgerRow('Expenses', '${payload.expenseCount}'),
                          const Divider(),
                          LedgerRow(
                            'Commitments',
                            '${payload.commitmentCount}',
                          ),
                          const Divider(),
                          LedgerRow(
                            'Daily plans',
                            '${payload.dailyPlanCount}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    InlineNote(
                      icon: Icons.folder_outlined,
                      color: colors.primary,
                      text:
                          'Saves as $fileName inside Downloads/DanBudget, or tap “Save as…” to pick another folder.',
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Close'),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: jsonStr));
                      SoundFx.play(Sfx.success);
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Copied backup to clipboard. For long backups, prefer saving the .json file.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('Copy'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await _saveBackupFile(
                        context,
                        ref,
                        jsonStr: jsonStr,
                        fileName: fileName,
                        usePicker: true,
                      );
                    },
                    icon: const Icon(Icons.folder_open_rounded, size: 15),
                    label: const Text('Save as…'),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await _saveBackupFile(
                        context,
                        ref,
                        jsonStr: jsonStr,
                        fileName: fileName,
                        usePicker: false,
                      );
                    },
                    icon: const Icon(Icons.save_alt_rounded, size: 16),
                    label: const Text('Save to Downloads'),
                  ),
                ],
              ),
            ],
          ),
    );
  }

  Future<void> _saveBackupFile(
    BuildContext context,
    WidgetRef ref, {
    required String jsonStr,
    required String fileName,
    required bool usePicker,
  }) async {
    try {
      final result =
          usePicker
              ? await BackupFileService.saveWithPicker(
                jsonContent: jsonStr,
                fileName: fileName,
              )
              : await BackupFileService.saveToDownloadsFolder(
                jsonContent: jsonStr,
                fileName: fileName,
              );

      if (!context.mounted) return;
      if (result.cancelled) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Save cancelled')));
        return;
      }

      if (result.saved) {
        await ref.read(databaseProvider).customStatement(
          'INSERT OR REPLACE INTO backup_status VALUES (1,?)',
          [DateTime.now().millisecondsSinceEpoch],
        );
        if (!context.mounted) return;
        ref.invalidate(_lastBackupProvider);
        SoundFx.play(Sfx.success);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup saved to ${result.location ?? fileName}'),
          ),
        );
      }
    } catch (e) {
      SoundFx.play(Sfx.error);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save backup file: $e')),
        );
      }
    }
  }

  Future<void> _showRestoreDialog(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<({String json, String? sourceLabel})>(
      context: context,
      builder: (_) => const _RestoreBackupDialog(),
    );
    if (!context.mounted || result == null) return;
    await _restoreDataFromJson(
      context,
      ref,
      result.json,
      sourceLabel: result.sourceLabel,
    );
  }

  Future<void> _restoreDataFromJson(
    BuildContext context,
    WidgetRef ref,
    String jsonText, {
    String? sourceLabel,
  }) async {
    late final Map<String, dynamic> incoming;
    late final BackupExportPayload current;
    try {
      incoming = BackupService.inspect(jsonText);
      current = await BackupService.exportToBackupPayload(
        ref.read(databaseProvider),
        buildVersion: ref.read(_versionProvider).value,
        taxRepo: ref.read(taxRepositoryProvider),
      );
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cannot read a complete, supported DanBudget backup.',
            ),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
    final outer = context;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: const Text('Restore backup?'),
            content: Text(
              'Replace local data with ${sourceLabel ?? "the pasted backup"}?\nExported ${incoming['exportedAt'] ?? "date unknown"}\n\nCurrent → Backup\nAccounts   ${current.accountCount} → ${incoming['accounts'].length}\nExpenses   ${current.expenseCount} → ${incoming['expenses'].length}\nClaims   ${current.taxClaimCount} → ${incoming['taxReceiptClaims']?.length ?? 0}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed:
                    () => _saveBackupFile(
                      outer,
                      ref,
                      jsonStr: current.jsonString,
                      fileName: BackupFileService.buildFileName(),
                      usePicker: true,
                    ),
                child: const Text('Save current copy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Restore'),
              ),
            ],
          ),
    );
    if (!context.mounted || confirmed != true) return;
    try {
      final db = ref.read(databaseProvider);
      final taxRepo = ref.read(taxRepositoryProvider);
      await BackupService.restoreFromJson(db, jsonText, taxRepo: taxRepo);
      SoundFx.play(Sfx.success);

      if (context.mounted) {
        final msg =
            sourceLabel != null
                ? 'Backup restored from $sourceLabel!'
                : 'Backup restored successfully! All data has been loaded.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Couldn’t restore the backup. Check that it is a valid DanBudget file.',
            ),
          ),
        );
      }
    }
  }
}

class _RestoreBackupDialog extends StatefulWidget {
  const _RestoreBackupDialog();

  @override
  State<_RestoreBackupDialog> createState() => _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends State<_RestoreBackupDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _showPasteField = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.restore_page_outlined, color: colors.primary),
          const SizedBox(width: 10),
          const Expanded(child: Text('Restore Backup')),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pick your saved DanBudget backup file to restore your records.',
                style: text.bodyMedium,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  try {
                    final picked = await BackupFileService.pickJsonFile();
                    if (picked.cancelled || !picked.picked) return;
                    final content = picked.content?.trim() ?? '';
                    if (content.isEmpty) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Selected backup file is empty.'),
                          ),
                        );
                      }
                      return;
                    }
                    if (context.mounted) {
                      Navigator.of(
                        context,
                      ).pop((json: content, sourceLabel: picked.fileName));
                    }
                  } catch (e) {
                    SoundFx.play(Sfx.error);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Could not open backup file: $e'),
                        ),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.upload_file_rounded, size: 20),
                label: const Text('Choose .json File'),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () {
                  SoundFx.play(Sfx.select);
                  setState(() => _showPasteField = !_showPasteField);
                },
                icon: Icon(
                  _showPasteField
                      ? Icons.expand_less_rounded
                      : Icons.paste_rounded,
                  size: 18,
                ),
                label: Text(
                  _showPasteField
                      ? 'Hide paste option'
                      : 'Or paste backup text',
                ),
              ),
              AnimatedDisclosure(
                expanded: _showPasteField,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    TextField(
                      controller: _controller,
                      maxLines: 4,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Paste backup text here…',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final clip = await Clipboard.getData('text/plain');
                          if (clip?.text != null && mounted) {
                            SoundFx.play(Sfx.select);
                            _controller.text = clip!.text!;
                          }
                        },
                        icon: const Icon(Icons.paste_rounded, size: 18),
                        label: const Text('Paste from Clipboard'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        if (_showPasteField)
          FilledButton(
            onPressed: () {
              final raw = _controller.text.trim();
              if (raw.isEmpty) return;
              Navigator.of(context).pop((json: raw, sourceLabel: null));
            },
            child: const Text('Review backup'),
          ),
      ],
    );
  }
}
