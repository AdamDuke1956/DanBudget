import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' as drift;
import 'package:local_auth/local_auth.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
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
    final gutter = pageGutter(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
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
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const LedgerHeading('More', page: true),
                      SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            LedgerHeading(
                              profile.name.isEmpty ? 'Profile' : profile.name,
                              action: TextButton.icon(
                                onPressed:
                                    () =>
                                        SalaryEditSheet.show(context, profile),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Edit profile'),
                              ),
                            ),
                            Text(
                              '${state.employmentType.label} · Payday · ${profile.paydayDayOfMonth == 31 ? 'Last day' : profile.paydayDayOfMonth}',
                              style: text.bodySmall,
                            ),
                            Text(
                              'Gross income · ${state.netSalary.grossSalary.formatted}',
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const LedgerHeading('Appearance and security'),
                      SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final choice in AppThemeMode.values)
                              RadioListTile<AppThemeMode>(
                                value: choice,
                                groupValue: mode,
                                contentPadding: EdgeInsets.zero,
                                title: Text(choice.displayName),
                                secondary: Icon(
                                  choice.isDark
                                      ? Icons.dark_mode_outlined
                                      : Icons.light_mode_outlined,
                                ),
                                onChanged:
                                    (_) => ref
                                        .read(themeModeProvider.notifier)
                                        .setTheme(choice),
                              ),
                            const Divider(),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Biometric lock',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                'Authenticate when opening DanBudget',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              activeColor: AppColors.primary,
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
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            backgroundColor:
                                                AppColors.surfaceHigh,
                                            content: Text(
                                              'Biometrics not enrolled or unavailable on this device.',
                                              style: TextStyle(
                                                color: AppColors.warning,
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
                                          SnackBar(
                                            backgroundColor:
                                                AppColors.surfaceHigh,
                                            content: Text(
                                              'Biometric confirmation cancelled.',
                                              style: TextStyle(
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                      return;
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          backgroundColor:
                                              AppColors.surfaceHigh,
                                          content: Text(
                                            'Couldn’t verify your identity. Check your screen lock settings.',
                                            style: TextStyle(
                                              color: AppColors.danger,
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                    return;
                                  }
                                }

                                if (!context.mounted) return;
                                await ref
                                    .read(profileRepositoryProvider)
                                    .updateProfile(
                                      UserProfileTableCompanion(
                                        biometricLockEnabled: drift.Value(val),
                                      ),
                                    );
                              },
                            ),
                            Divider(
                              color: AppColors.outline.withValues(alpha: 0.5),
                              height: 16,
                            ),

                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Cashflow advice',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                'Show budget advice on the Plan tab',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              activeColor: AppColors.primary,
                              value: profile.aiAdviceEnabled,
                              onChanged: (val) {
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
                      const SizedBox(height: 24),
                      const LedgerHeading('Auto-detect transactions'),
                      const NotificationSettings(),
                      const SizedBox(height: 24),
                      const LedgerHeading('Financial tools'),
                      SurfaceCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            if (!state.employmentType.isIntern) ...[
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Income tax (Form BE)'),
                                subtitle: const Text(
                                  'Reliefs, receipts and tax estimate',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap:
                                    () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder:
                                            (_) => const TaxOptimizerScreen(),
                                      ),
                                    ),
                              ),
                              const Divider(),
                            ],
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Money in'),
                              subtitle: const Text(
                                'Record a refund, payback or extra income',
                              ),
                              trailing: const Icon(Icons.add),
                              onTap:
                                  () => PendingTriageSheet.showManualInflow(
                                    context,
                                  ),
                            ),
                            const Divider(),
                            HealthScoreCard(health: state.healthScore),
                            const Divider(),
                            const ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              shape: Border(),
                              collapsedShape: Border(),
                              title: Text('First salary checklist'),
                              children: [ChecklistSection()],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const LedgerHeading('Backup'),
                      if (saved != null)
                        Text(
                          'Last file saved · ${DateFormat('d MMM yyyy HH:mm').format(saved)}',
                        ),
                      const Text(
                        'Anyone with the JSON file can read your records. Store it privately.',
                      ),
                      Text(
                        'Save a copy of your local data before changing devices or uninstalling DanBudget.',
                        style: text.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _exportDataAsJson(context, ref),
                            icon: const Icon(Icons.download_outlined, size: 18),
                            label: const Text('Export backup'),
                          ),
                          TextButton.icon(
                            onPressed: () => _showRestoreDialog(context, ref),
                            icon: const Icon(Icons.restore, size: 18),
                            label: const Text('Restore backup'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text('DanBudget ${version ?? ''}', style: text.bodySmall),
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
    final previewStr =
        jsonStr.length > 3000
            ? '${jsonStr.substring(0, 3000)}\n...\n[Full ${jsonStr.length} chars will be saved to $fileName]'
            : jsonStr;

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(Icons.shield_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Export backup',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Backup ready: ${payload.accountCount} accounts, ${payload.expenseCount} expenses, ${payload.commitmentCount} commitments, and ${payload.dailyPlanCount} daily plans.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.folder_outlined,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Save $fileName to Downloads/DanBudget or choose another folder.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      height: 120,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          previewStr,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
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
                    child: Text(
                      'Close',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: jsonStr));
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
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: BorderSide(color: AppColors.cardBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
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
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup saved to ${result.location ?? fileName}'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save backup file: $e')),
        );
      }
    }
  }

  void _showRestoreDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(Icons.restore_page_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Restore Backup',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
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
                      'Choose a saved .json backup file from Downloads/DanBudget (or any folder) to restore your data.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () async {
                        try {
                          final picked = await BackupFileService.pickJsonFile();
                          if (picked.cancelled || !picked.picked) return;
                          final content = picked.content?.trim() ?? '';
                          if (content.isEmpty) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Selected backup file is empty.',
                                  ),
                                ),
                              );
                            }
                            return;
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (context.mounted) {
                            await _restoreDataFromJson(
                              context,
                              ref,
                              content,
                              sourceLabel: picked.fileName,
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Could not open backup file: $e'),
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Choose .json File'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Or paste JSON text below:',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller,
                      maxLines: 5,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Paste JSON backup here...',
                        hintStyle: TextStyle(
                          color: AppColors.textSecondary.withValues(alpha: 0.5),
                        ),
                        filled: true,
                        fillColor: AppColors.surfaceHigh,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () async {
                          final clip = await Clipboard.getData('text/plain');
                          if (clip?.text != null) {
                            controller.text = clip!.text!;
                          }
                        },
                        icon: const Icon(Icons.paste_rounded, size: 16),
                        label: const Text(
                          'Paste from Clipboard',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              OutlinedButton(
                onPressed: () async {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  Navigator.of(ctx).pop();
                  await _restoreDataFromJson(context, ref, text);
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Review backup'),
              ),
            ],
          ),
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

      if (context.mounted) {
        final msg =
            sourceLabel != null
                ? 'Backup restored from $sourceLabel!'
                : 'Backup restored successfully! All data has been loaded.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Couldn’t restore the backup. Check that it is a valid DanBudget file.',
            ),
          ),
        );
      }
    }
  }
}
