import 'package:drift/drift.dart' as drift;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/database_providers.dart';

class BiometricGuard extends ConsumerStatefulWidget {
  const BiometricGuard({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<BiometricGuard> createState() => _BiometricGuardState();
}

class _BiometricGuardState extends ConsumerState<BiometricGuard> {
  bool _isUnlocked = false;
  bool _isAuthenticating = false;
  String? _errorMessage;
  final LocalAuthentication _auth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _checkAndPromptBiometric();
    });
  }

  Future<void> _checkAndPromptBiometric() async {
    UserProfileTableData profile;
    try {
      profile = await ref.read(userProfileStreamProvider.future);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    if (!profile.biometricLockEnabled) {
      setState(() => _isUnlocked = true);
      return;
    }

    _authenticate();
  }

  Future<void> _authenticate() async {
    if (_isAuthenticating) return;
    setState(() {
      _isAuthenticating = true;
      _errorMessage = null;
    });

    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();

      if (canCheck || isSupported) {
        final didAuth = await _auth.authenticate(
          localizedReason: 'Authenticate to access DanBudget',
          options: const AuthenticationOptions(
            biometricOnly: false,
            stickyAuth: true,
          ),
        );
        if (mounted && didAuth) {
          SoundFx.play(Sfx.success);
          setState(() {
            _isUnlocked = true;
            _isAuthenticating = false;
          });
          return;
        } else if (mounted) {
          SoundFx.play(Sfx.error);
          setState(() {
            _errorMessage =
                'Authentication cancelled or unrecognized. Try again.';
          });
        }
      } else {
        if (mounted) {
          SoundFx.play(Sfx.error);
          setState(() {
            _errorMessage =
                'Device authentication is unavailable. Check your screen lock settings.';
          });
        }
      }
    } on PlatformException catch (e) {
      if (mounted) {
        SoundFx.play(Sfx.error);
        setState(() {
          _errorMessage = e.message ?? 'Authentication failed. Try again.';
        });
      }
    } catch (_) {
      if (mounted) {
        SoundFx.play(Sfx.error);
        setState(() {
          _errorMessage = 'Unable to verify your identity. Try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isAuthenticating = false);
      }
    }
  }

  Future<void> _disableBiometricLock() async {
    try {
      final didAuth = await _auth.authenticate(
        localizedReason: 'Authenticate to disable biometric protection',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (!didAuth) return;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Authenticate to disable the lock.')),
        );
      }
      return;
    }

    await ref
        .read(profileRepositoryProvider)
        .updateProfile(
          const UserProfileTableCompanion(
            biometricLockEnabled: drift.Value(false),
          ),
        );
    SoundFx.play(Sfx.success);
    if (mounted) {
      setState(() => _isUnlocked = true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Biometric lock disabled.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileStreamProvider);
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    return profileAsync.when(
      loading:
          () => AuroraBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: GlassPanel(
                  blur: true,
                  radius: 24,
                  padding: const EdgeInsets.all(24),
                  child: CircularProgressIndicator(color: colors.primary),
                ),
              ),
            ),
          ),
      error:
          (_, __) => AuroraBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: GlassPanel(
                    blur: true,
                    radius: 28,
                    padding: const EdgeInsets.all(24),
                    child: FilledButton.icon(
                      onPressed:
                          () => ref.invalidate(userProfileStreamProvider),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry loading profile'),
                    ),
                  ),
                ),
              ),
            ),
          ),
      data: (profile) {
        if (!profile.biometricLockEnabled || _isUnlocked) {
          return widget.child;
        }

        return AuroraBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: GlassPanel(
                      blur: true,
                      radius: 28,
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: _BreathingLockIcon(
                              color: colors.primary,
                              active:
                                  !_isUnlocked && profile.biometricLockEnabled,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            'DanBudget is locked',
                            textAlign: TextAlign.center,
                            style: text.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          if (_errorMessage != null)
                            InlineNote(
                              icon: Icons.warning_amber_rounded,
                              color: colors.warning,
                              text: _errorMessage!,
                            )
                          else
                            Text(
                              'Authenticate to unlock.',
                              textAlign: TextAlign.center,
                              style: text.bodyMedium?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          const SizedBox(height: 26),
                          PressableScale(
                            child: FilledButton.icon(
                              onPressed:
                                  _isAuthenticating ? null : _authenticate,
                              icon: const Icon(
                                Icons.lock_open_rounded,
                                size: 18,
                              ),
                              label: Text(
                                _isAuthenticating
                                    ? 'Authenticating…'
                                    : 'Unlock DanBudget',
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (kDebugMode)
                            TextButton(
                              onPressed:
                                  () => setState(() => _isUnlocked = true),
                              child: const Text('Bypass lock (debug only)'),
                            ),
                          TextButton(
                            onPressed:
                                _isAuthenticating
                                    ? null
                                    : _disableBiometricLock,
                            child: const Text('Disable biometric lock'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BreathingLockIcon extends StatefulWidget {
  const _BreathingLockIcon({required this.color, this.active = true});

  final Color color;
  final bool active;

  @override
  State<_BreathingLockIcon> createState() => _BreathingLockIconState();
}

class _BreathingLockIconState extends State<_BreathingLockIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  void _syncAnimation() {
    final shouldAnimate =
        widget.active && !MediaQuery.disableAnimationsOf(context);
    if (!shouldAnimate) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      if (_controller.value != 0.0) {
        _controller.value = 0.0;
      }
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _BreathingLockIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      _syncAnimation();
    }
  }

  @override
  void dispose() {
    _controller.stop();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = Icon(Icons.fingerprint_rounded, size: 44, color: widget.color);
    if (!widget.active || MediaQuery.disableAnimationsOf(context)) {
      return RepaintBoundary(child: _buildBadge(0.0, icon));
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: icon,
        builder: (context, child) {
          final t = Curves.easeInOutSine.transform(_controller.value);
          return _buildBadge(t, child!);
        },
      ),
    );
  }

  Widget _buildBadge(double t, Widget icon) {
    final scale = 1.0 + (t * 0.06);
    final fillAlpha = 0.12 + (t * 0.10);
    final borderAlpha = 0.30 + (t * 0.22);
    return Transform.scale(
      scale: scale,
      child: Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
          color: widget.color.withValues(alpha: fillAlpha),
          shape: BoxShape.circle,
          border: Border.all(
            color: widget.color.withValues(alpha: borderAlpha),
          ),
        ),
        child: icon,
      ),
    );
  }
}
