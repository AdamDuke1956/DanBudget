import 'dart:async';

import 'package:flutter/material.dart';

import '../feedback/sound_fx.dart';
import '../theme/app_colors.dart';
import 'glass.dart';
import 'motion.dart';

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
  bool _disposed = false;
  int _submitToken = 0;
  Timer? _resetTimer;

  void _cancelResetTimer() {
    _resetTimer?.cancel();
    _resetTimer = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelResetTimer();
    super.dispose();
  }

  Future<void> _submit() async {
    final save = widget.onPressed;
    if (_disposed || !mounted || _state == _SaveState.saving || save == null) {
      return;
    }
    if (widget.onValidate != null && !widget.onValidate!()) {
      SoundFx.play(Sfx.error);
      return;
    }
    final token = ++_submitToken;
    _cancelResetTimer();
    setState(() {
      _state = _SaveState.saving;
      _failed = false;
    });
    try {
      await save();
      SoundFx.play(Sfx.success);
      if (_disposed || !mounted || token != _submitToken) return;
      setState(() => _state = _SaveState.saved);
      _cancelResetTimer();
      _resetTimer = Timer(const Duration(milliseconds: 900), () {
        _resetTimer = null;
        if (_disposed ||
            !mounted ||
            token != _submitToken ||
            _state != _SaveState.saved) {
          return;
        }
        setState(() => _state = _SaveState.idle);
      });
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (_disposed || !mounted || token != _submitToken) return;
      setState(() {
        _failed = true;
        _state = _SaveState.idle;
      });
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
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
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
          const Flexible(
            child: Text(
              'Saving…',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      _SaveState.saved => Row(
        key: const ValueKey('saved'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CelebrationBurst(
            playOnInit: true,
            color: colors.onPrimary,
            secondaryColor: colors.success,
            radius: 20,
            child: _CheckmarkPop(color: colors.onPrimary),
          ),
          const SizedBox(width: 8),
          const Flexible(
            child: Text(
              'Saved',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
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
              reverseDuration: animDuration,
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

class _CheckmarkPop extends StatefulWidget {
  const _CheckmarkPop({required this.color});

  final Color color;

  @override
  State<_CheckmarkPop> createState() => _CheckmarkPopState();
}

class _CheckmarkPopState extends State<_CheckmarkPop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _started = true;
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 1.0;
    } else if (!_started) {
      _started = true;
      _controller.forward(from: 0.0);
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
    final icon = Icon(Icons.check_rounded, size: 19, color: widget.color);
    if (MediaQuery.disableAnimationsOf(context)) {
      return icon;
    }
    return AnimatedBuilder(
      animation: _controller,
      child: icon,
      builder: (context, child) {
        final t = Curves.easeOutBack.transform(_controller.value);
        final scale = (0.4 + 0.6 * t).clamp(0.0, 1.3);
        return Transform.scale(scale: scale, child: child);
      },
    );
  }
}
