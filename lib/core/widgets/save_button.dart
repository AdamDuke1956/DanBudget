import 'dart:async';

import 'package:flutter/material.dart';

import '../feedback/sound_fx.dart';
import '../theme/app_colors.dart';
import 'glass.dart';

/// Keeps a submitted form mounted on failure and prevents repeated writes.
class SaveButton extends StatefulWidget {
  const SaveButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.onValidate,
  });

  final String label;
  final Future<void> Function()? onPressed;
  final bool Function()? onValidate;

  @override
  State<SaveButton> createState() => _SaveButtonState();
}

enum _SaveState { idle, saving, saved }

class _SaveButtonState extends State<SaveButton> {
  _SaveState _state = _SaveState.idle;
  bool _failed = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _submit() async {
    final save = widget.onPressed;
    if (_state == _SaveState.saving || save == null) return;
    if (widget.onValidate != null && !widget.onValidate!()) {
      SoundFx.play(Sfx.error);
      return;
    }
    _resetTimer?.cancel();
    setState(() {
      _state = _SaveState.saving;
      _failed = false;
    });
    try {
      await save();
      SoundFx.play(Sfx.success);
      if (mounted) {
        setState(() => _state = _SaveState.saved);
        _resetTimer = Timer(const Duration(milliseconds: 900), () {
          if (mounted && _state == _SaveState.saved) {
            setState(() => _state = _SaveState.idle);
          }
        });
      }
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (mounted) {
        setState(() {
          _failed = true;
          _state = _SaveState.idle;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180);

    final Widget content = switch (_state) {
      _SaveState.idle => Text(
        widget.label,
        key: const ValueKey('idle'),
        textAlign: TextAlign.center,
      ),
      _SaveState.saving => Row(
        key: const ValueKey('saving'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: colors.onPrimary,
            ),
          ),
          const SizedBox(width: 10),
          const Text('Saving…'),
        ],
      ),
      _SaveState.saved => Row(
        key: const ValueKey('saved'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_rounded, size: 19, color: colors.onPrimary),
          const SizedBox(width: 6),
          const Text('Saved'),
        ],
      ),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_failed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Couldn’t save changes. Check your entries and try again.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        PressableScale(
          child: FilledButton(
            onPressed:
                _state == _SaveState.saving || widget.onPressed == null
                    ? null
                    : _submit,
            child: AnimatedSwitcher(
              duration: animDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) {
                if (reduceMotion) return child;
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.92,
                      end: 1.0,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: content,
            ),
          ),
        ),
      ],
    );
  }
}
