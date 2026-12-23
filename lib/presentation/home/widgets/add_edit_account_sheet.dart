import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/malaysian_bank_apps.dart';

class MalaysianAccountPreset {
  final String name;
  final String type; // 'bank', 'ewallet', 'cash', 'savings'
  final String icon;
  final int colorHex;

  const MalaysianAccountPreset({
    required this.name,
    required this.type,
    required this.icon,
    required this.colorHex,
  });
}

const List<MalaysianAccountPreset> kMalaysianPresets = [
  MalaysianAccountPreset(
    name: 'Maybank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFFFFC107,
  ),
  MalaysianAccountPreset(
    name: 'Bank Islam (BIMB)',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFFC00000,
  ),
  MalaysianAccountPreset(
    name: 'CIMB Bank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFFED1C24,
  ),
  MalaysianAccountPreset(
    name: 'BSN (Bank Simpanan)',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFF0072CE,
  ),
  MalaysianAccountPreset(
    name: 'Public Bank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFFDC143C,
  ),
  MalaysianAccountPreset(
    name: 'RHB Bank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFF005696,
  ),
  MalaysianAccountPreset(
    name: 'Hong Leong Bank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFFB22222,
  ),
  MalaysianAccountPreset(
    name: 'AmBank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFFED1B24,
  ),
  MalaysianAccountPreset(
    name: 'Bank Rakyat',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFFFF6600,
  ),
  MalaysianAccountPreset(
    name: 'Bank Muamalat',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFF008080,
  ),
  MalaysianAccountPreset(
    name: 'GXBank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFF6C5CE7,
  ),
  MalaysianAccountPreset(
    name: 'Boost Bank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFFFF4757,
  ),
  MalaysianAccountPreset(
    name: 'AEON Bank',
    type: 'bank',
    icon: 'bank',
    colorHex: 0xFF8E44AD,
  ),
  MalaysianAccountPreset(
    name: 'Touch \'n Go eWallet',
    type: 'ewallet',
    icon: 'ewallet',
    colorHex: 0xFF0070BA,
  ),
  MalaysianAccountPreset(
    name: 'GrabPay',
    type: 'ewallet',
    icon: 'ewallet',
    colorHex: 0xFF00B14F,
  ),
  MalaysianAccountPreset(
    name: 'ShopeePay',
    type: 'ewallet',
    icon: 'ewallet',
    colorHex: 0xFFEE4D2D,
  ),
  MalaysianAccountPreset(
    name: 'Boost eWallet',
    type: 'ewallet',
    icon: 'ewallet',
    colorHex: 0xFFEE2737,
  ),
  MalaysianAccountPreset(
    name: 'BigPay',
    type: 'ewallet',
    icon: 'ewallet',
    colorHex: 0xFF00A3E0,
  ),
  MalaysianAccountPreset(
    name: 'MAE by Maybank',
    type: 'ewallet',
    icon: 'ewallet',
    colorHex: 0xFFFFBB00,
  ),
  MalaysianAccountPreset(
    name: 'Cash in Wallet',
    type: 'cash',
    icon: 'cash',
    colorHex: 0xFF2ECC71,
  ),
  MalaysianAccountPreset(
    name: 'ASB / Tabung Haji',
    type: 'savings',
    icon: 'savings',
    colorHex: 0xFF28C76F,
  ),
];

const _accentSwatches = [
  0xFFFFC107,
  0xFF0070BA,
  0xFF00B14F,
  0xFFED1C24,
  0xFF6C5CE7,
  0xFF008080,
  0xFFEE4D2D,
  0xFF8E44AD,
];

class AddEditAccountSheet extends ConsumerStatefulWidget {
  final AccountsTableData? existingAccount;

  const AddEditAccountSheet({super.key, this.existingAccount});

  static Future<void> show(BuildContext context, {AccountsTableData? account}) {
    return showGlassSheet<void>(
      context,
      builder: (_) => AddEditAccountSheet(existingAccount: account),
    );
  }

  @override
  ConsumerState<AddEditAccountSheet> createState() =>
      _AddEditAccountSheetState();
}

class _AddEditAccountSheetState extends ConsumerState<AddEditAccountSheet> {
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController();

  String _selectedType = 'bank'; // 'bank', 'ewallet', 'cash', 'savings'
  String _selectedIcon = 'bank';
  int _selectedColorHex = 0xFFFFC107;
  bool _isLiquidOnHand = true;
  bool _isDefault = false;
  bool _isCustomInput = false;
  String? _linkedPackageName;
  bool _linkSelected = false;
  String? _nameError;
  String? _balanceError;

  @override
  void initState() {
    super.initState();
    if (widget.existingAccount != null) {
      final a = widget.existingAccount!;
      _nameController.text =
          cleanLabel(a.name).isNotEmpty ? cleanLabel(a.name) : a.name;
      _balanceController.text = (a.balanceSen / 100).toStringAsFixed(2);
      _selectedType = a.type;
      _selectedIcon =
          (a.icon.trim().isEmpty || containsEmoji(a.icon)) ? a.type : a.icon;
      _selectedColorHex = a.colorHex;
      _isLiquidOnHand = a.isLiquidOnHand;
      _isDefault = a.isDefault;
      _isCustomInput = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  void _selectPreset(MalaysianAccountPreset preset) {
    SoundFx.play(Sfx.select);
    setState(() {
      _nameController.text = preset.name;
      _selectedType = preset.type;
      _linkedPackageName = MalaysianBankApps.defaultPackageForPresetName(
        preset.name,
      );
      _linkSelected = true;
      _selectedIcon = preset.type;
      _selectedColorHex = preset.colorHex;
      _isCustomInput = false;
      _nameError = null;
    });
  }

  bool _validate() {
    final name = _nameController.text.trim();
    final balanceText = _balanceController.text.trim().replaceAll(',', '');
    final ringgit = balanceText.isEmpty ? 0.0 : double.tryParse(balanceText);

    String? nameErr;
    String? balErr;
    if (name.isEmpty) {
      nameErr = 'Please select or enter an account name';
    }
    if (ringgit == null || !(ringgit * 100).isFinite) {
      balErr = 'Enter a valid balance.';
    }
    if (nameErr != null || balErr != null) {
      setState(() {
        _nameError = nameErr;
        _balanceError = balErr;
      });
      return false;
    }
    return true;
  }

  Future<void> _saveAccount() async {
    final name = cleanLabel(_nameController.text.trim());
    final effectiveName = name.isNotEmpty ? name : _nameController.text.trim();
    final balanceText = _balanceController.text.trim().replaceAll(',', '');
    final ringgit = balanceText.isEmpty ? 0.0 : double.parse(balanceText);
    final balanceSen = Money.fromRinggit(ringgit).sen;

    final repo = ref.read(accountRepositoryProvider);
    final automation = ref.read(pendingTransactionRepositoryProvider);
    final existing = widget.existingAccount;
    final packageName = _linkedPackageName;
    final iconKey =
        containsEmoji(_selectedIcon) || _selectedIcon.isEmpty
            ? _selectedType
            : _selectedIcon;

    await ref.read(databaseProvider).transaction(() async {
      final int accountId;
      if (existing != null) {
        accountId = existing.id;
        final updated = await repo.updateAccount(
          id: accountId,
          name: effectiveName,
          type: _selectedType,
          icon: iconKey,
          colorHex: _selectedColorHex,
          isDefault: _isDefault,
          isLiquidOnHand: _isLiquidOnHand,
        );
        if (!updated) throw StateError('Account missing');
        if (existing.balanceSen != balanceSen) {
          await repo.setAccountBalance(accountId, balanceSen);
        }
      } else {
        accountId = await repo.addAccount(
          name: effectiveName,
          type: _selectedType,
          initialBalanceSen: balanceSen,
          icon: iconKey,
          colorHex: _selectedColorHex,
          isDefault: _isDefault,
          isLiquidOnHand: _isLiquidOnHand,
        );
      }
      await automation.setAccountPackageLink(accountId, packageName);
    });

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.existingAccount != null
                ? 'Updated "$effectiveName"'
                : 'Added "$effectiveName" to Money on Hand',
          ),
        ),
      );
    }
  }

  Future<void> _deleteAccount() async {
    final existing = widget.existingAccount!;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = AppColors.of(ctx);
        return AlertDialog(
          scrollable: true,
          title: const Text('Delete Account'),
          content: Text(
            'Are you sure you want to delete "${existing.name}"? Only accounts without transactions can be deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm == true && mounted) {
      final id = existing.id;
      final accounts = ref.read(accountRepositoryProvider);
      final automation = ref.read(pendingTransactionRepositoryProvider);
      try {
        await ref.read(databaseProvider).transaction(() async {
          await automation.setAccountPackageLink(id, null);
          await accounts.deleteAccount(id);
        });
        SoundFx.play(Sfx.delete);
      } on StateError {
        SoundFx.play(Sfx.error);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Keep accounts with transaction history. You can exclude this account from cash on hand.',
              ),
            ),
          );
        }
        return;
      }
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Deleted "${existing.name}"')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final existing = widget.existingAccount;
    final links = ref.watch(accountPackageLinksStreamProvider);
    final linkReady = existing == null || _linkSelected || links.hasValue;
    if (existing != null && !_linkSelected && links.hasValue) {
      _linkedPackageName = links.requireValue[existing.id];
    }
    final showApp =
        ref.watch(notificationCaptureServiceProvider).isSupportedPlatform ||
        (existing != null &&
            (_selectedType == 'bank' || _selectedType == 'ewallet'));
    final presetsForType =
        kMalaysianPresets.where((p) => p.type == _selectedType).toList();

    return GlassSheetScaffold(
      title: existing != null ? 'Edit account' : 'Add account',
      subtitle:
          'Track cash across Malaysian banks, e-wallets, or physical money.',
      leadingIcon: AppIcons.getAccountIcon(_selectedType),
      trailing:
          existing != null
              ? IconButton(
                icon: Icon(Icons.delete_outline_rounded, color: colors.danger),
                onPressed: _deleteAccount,
                tooltip: 'Delete Account',
              )
              : null,
      bottom: SaveButton(
        label: existing != null ? 'Save changes' : 'Add account',
        onValidate: _validate,
        onPressed: linkReady ? _saveAccount : null,
      ),
      children: [
        AmountHeroField(
          controller: _balanceController,
          label: 'Current Balance',
          hint: '0.00',
          errorText: _balanceError,
          onChanged: (_) {
            if (_balanceError != null) {
              setState(() => _balanceError = null);
            }
          },
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Account type',
          children: [
            ChoicePills<String>(
              options: const {
                'bank': 'Bank',
                'ewallet': 'E-Wallet',
                'cash': 'Cash',
                'savings': 'Savings',
              },
              selected: _selectedType,
              iconBuilder: AppIcons.getAccountIcon,
              onChanged: (type) {
                setState(() {
                  _selectedType = type;
                  _selectedIcon = type;
                  if (type == 'cash' || type == 'savings') {
                    _linkedPackageName = null;
                    _linkSelected = true;
                  }
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Choose a bank or e-wallet',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in presetsForType)
                  _PresetTile(
                    name: preset.name,
                    icon: AppIcons.getAccountIcon(preset.type),
                    accentColor: Color(preset.colorHex),
                    selected:
                        !_isCustomInput && _nameController.text == preset.name,
                    onTap: () => _selectPreset(preset),
                  ),
                _PresetTile(
                  name: 'Other / Custom',
                  icon: Icons.edit_note_rounded,
                  accentColor: colors.primary,
                  selected: _isCustomInput,
                  onTap: () {
                    SoundFx.play(Sfx.select);
                    setState(() {
                      _isCustomInput = true;
                      _nameController.clear();
                      _linkedPackageName = null;
                      _linkSelected = true;
                      _nameError = null;
                    });
                  },
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Account details',
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Account / Wallet Name',
                hintText: 'e.g. Maybank M2U, CIMB Clicks, BIMB, TnG',
                errorText: _nameError,
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(8),
                  child: AppIcons.badge(
                    icon: AppIcons.getAccountIcon(_selectedType),
                    color: Color(_selectedColorHex),
                    size: 18,
                    containerSize: 32,
                    borderRadius: 10,
                  ),
                ),
              ),
              onChanged: (_) {
                setState(() {
                  _isCustomInput = true;
                  _nameError = null;
                });
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final hex in _accentSwatches)
                  GestureDetector(
                    onTap: () {
                      SoundFx.play(Sfx.select);
                      setState(() => _selectedColorHex = hex);
                    },
                    child: AnimatedContainer(
                      duration:
                          MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(hex),
                        border: Border.all(
                          color:
                              _selectedColorHex == hex
                                  ? colors.textPrimary
                                  : Colors.transparent,
                          width: 2.2,
                        ),
                      ),
                      child:
                          _selectedColorHex == hex
                              ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              )
                              : null,
                    ),
                  ),
              ],
            ),
            if (!linkReady && links.hasError) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed:
                    () => ref.invalidate(accountPackageLinksStreamProvider),
                child: const Text('Reload app links'),
              ),
            ] else if (showApp && linkReady) ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: ValueKey(_linkedPackageName),
                value: _linkedPackageName ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Auto-detect app'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('None')),
                  for (final app in MalaysianBankApps.all)
                    DropdownMenuItem(
                      value: app.packageName,
                      child: Text(app.shortName),
                    ),
                  if (_linkedPackageName != null &&
                      MalaysianBankApps.byPackage(_linkedPackageName!) == null)
                    DropdownMenuItem(
                      value: _linkedPackageName,
                      child: Text(_linkedPackageName!),
                    ),
                ],
                onChanged:
                    (value) => setState(() {
                      _linkedPackageName = value == '' ? null : value;
                      _linkSelected = true;
                    }),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Preferences',
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Include in Total Money on Hand',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(
                'Keep turned ON for liquid cash. Turn OFF for locked savings (e.g. ASB/FD).',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              value: _isLiquidOnHand,
              activeColor: colors.primary,
              onChanged: (val) {
                SoundFx.play(Sfx.select);
                setState(() => _isLiquidOnHand = val);
              },
            ),
            const Divider(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Set as Default Account',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(
                'Default account selected when logging new expenses.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              value: _isDefault,
              activeColor: colors.primary,
              onChanged: (val) {
                SoundFx.play(Sfx.select);
                setState(() => _isDefault = val);
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.name,
    required this.icon,
    required this.accentColor,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final IconData icon;
  final Color accentColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return GlassPanel(
      radius: 14,
      blur: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      tint:
          selected
              ? accentColor.withValues(alpha: colors.isDark ? 0.22 : 0.14)
              : colors.glassFill,
      borderColor: selected ? accentColor : colors.glassBorder,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcons.badge(
            icon: icon,
            color: accentColor,
            size: 15,
            containerSize: 26,
            borderRadius: 8,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? colors.textPrimary : colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
