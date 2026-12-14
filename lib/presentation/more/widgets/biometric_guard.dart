import 'package:drift/drift.dart' as drift;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import '../../../core/theme/app_colors.dart';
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
      _checkAndPromptBiometric();
    });
  }

  Future<void> _checkAndPromptBiometric() async {
    final profile = await ref.read(userProfileStreamProvider.future);
    if (!mounted) return;
    if (!profile.biometricLockEnabled) {
      if (mounted) setState(() => _isUnlocked = true);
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
          setState(() {
            _isUnlocked = true;
            _isAuthenticating = false;
          });
          return;
        } else if (mounted) {
          setState(() {
            _errorMessage =
                'Authentication cancelled or unrecognized. Try again.';
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _errorMessage =
                'Device authentication is unavailable. Check your screen lock settings.';
          });
        }
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message ?? 'Authentication failed. Try again.';
        });
      }
    } catch (_) {
      if (mounted) {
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Authenticate to disable the lock.')),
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
    if (mounted) {
      setState(() => _isUnlocked = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceHigh,
          content: Text(
            'Biometric lock disabled.',
            style: TextStyle(color: AppColors.textPrimary),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileStreamProvider);

    return profileAsync.when(
      loading:
          () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
      error:
          (_, __) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => ref.invalidate(userProfileStreamProvider),
                child: const Text('Retry loading profile'),
              ),
            ),
          ),
      data: (profile) {
        if (!profile.biometricLockEnabled || _isUnlocked) {
          return widget.child;
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Icons.fingerprint,
                        size: 56,
                        color: AppColors.of(context).primary,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'DanBudget is locked',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage ?? 'Authenticate to see your finances.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color:
                              _errorMessage == null
                                  ? AppColors.textSecondary
                                  : AppColors.warning,
                        ),
                      ),
                      const SizedBox(height: 32),
                      FilledButton(
                        onPressed: _isAuthenticating ? null : _authenticate,
                        child: Text(
                          _isAuthenticating
                              ? 'Authenticating…'
                              : 'Unlock DanBudget',
                        ),
                      ),
                      if (kDebugMode)
                        TextButton(
                          onPressed: () => setState(() => _isUnlocked = true),
                          child: const Text('Bypass lock (debug only)'),
                        ),
                      TextButton(
                        onPressed:
                            _isAuthenticating ? null : _disableBiometricLock,
                        child: const Text('Disable biometric lock'),
                      ),
                    ],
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
