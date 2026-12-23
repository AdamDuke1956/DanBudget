import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/money.dart';
import 'glass.dart';

/// Smoothly animates a currency figure in sen when [sen] changes, and
/// optionally counts up from 0 on initial mount when [animateOnMount] is true.
class AnimatedMoneyCounter extends StatefulWidget {
  const AnimatedMoneyCounter({
    super.key,
    required this.sen,
    this.style,
    this.duration = const Duration(milliseconds: 240),
    this.curve = Curves.easeOutCubic,
    this.animateOnMount = false,
  });

  final int sen;
  final TextStyle? style;
  final Duration duration;
  final Curve curve;
  final bool animateOnMount;

  @override
  State<AnimatedMoneyCounter> createState() => _AnimatedMoneyCounterState();
}

class _AnimatedMoneyCounterState extends State<AnimatedMoneyCounter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _beginSen;
  late int _endSen;
  late bool _hasStartedMountAnimation;
  bool _reduceMotion = false;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _endSen = widget.sen;
    _beginSen = widget.animateOnMount ? 0 : widget.sen;
    _hasStartedMountAnimation = !widget.animateOnMount;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.animateOnMount ? 0.0 : 1.0,
    );
  }

  int get _currentSen {
    final t = widget.curve.transform(_controller.value.clamp(0.0, 1.0));
    return (_beginSen + ((_endSen - _beginSen) * t)).round();
  }

  void _jumpToTarget() {
    if (_controller.isAnimating) {
      _controller.stop();
    }
    _beginSen = _endSen;
    _controller.value = 1.0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final visible = TabVisibilityScope.of(context);
    _reduceMotion = reduceMotion;
    _visible = visible;

    if (reduceMotion) {
      _hasStartedMountAnimation = true;
      _jumpToTarget();
    } else if (!visible) {
      if (_controller.isAnimating) {
        _jumpToTarget();
      }
    } else if (!_hasStartedMountAnimation) {
      _hasStartedMountAnimation = true;
      if (_beginSen != _endSen && widget.duration > Duration.zero) {
        _controller.forward(from: 0.0);
      } else {
        _jumpToTarget();
      }
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedMoneyCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration != oldWidget.duration) {
      _controller.duration = widget.duration;
    }

    if (widget.sen != oldWidget.sen) {
      if (_reduceMotion || widget.duration <= Duration.zero) {
        _hasStartedMountAnimation = true;
        _endSen = widget.sen;
        _jumpToTarget();
      } else if (!_visible) {
        _endSen = widget.sen;
        if (_hasStartedMountAnimation) {
          _jumpToTarget();
        }
      } else {
        _beginSen = _currentSen;
        _endSen = widget.sen;
        _hasStartedMountAnimation = true;
        if (_beginSen != _endSen) {
          _controller.forward(from: 0.0);
        } else {
          _jumpToTarget();
        }
      }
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
    final amount = Money(widget.sen).formatted;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: amount,
      excludeSemantics: true,
      child:
          reduceMotion
              ? _buildAmount(widget.sen)
              : AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => _buildAmount(_currentSen),
              ),
    );
  }

  Widget _buildAmount(int value) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          style: widget.style,
          children: [
            TextSpan(
              text: 'RM\u00a0',
              style: TextStyle(
                fontSize: (widget.style?.fontSize ?? 20) * .64,
                letterSpacing: 0,
              ),
            ),
            TextSpan(text: Money(value).format(withSymbol: false)),
          ],
        ),
        maxLines: 1,
      ),
    );
  }
}

/// Smoothly animates a progress bar value from 0.0 to [value].
class AnimatedProgressBar extends StatelessWidget {
  const AnimatedProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.backgroundColor,
    this.height = 8,
    this.borderRadius = 8,
    this.duration = const Duration(milliseconds: 280),
    this.curve = Curves.easeOutCubic,
    this.showGlow = false,
  });

  final double value;
  final Color color;
  final Color? backgroundColor;
  final double height;
  final double borderRadius;
  final Duration duration;
  final Curve curve;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final clamped = value.isNaN ? 0.0 : value.clamp(0.0, 1.0).toDouble();
    final radius = BorderRadius.circular(borderRadius);
    final effectiveDuration = reduceMotion ? Duration.zero : duration;

    return RepaintBoundary(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: backgroundColor ?? color.withValues(alpha: 0.15),
          borderRadius: radius,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth =
                constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
            return TweenAnimationBuilder<double>(
              key: ValueKey(reduceMotion),
              tween: Tween<double>(
                begin: reduceMotion ? clamped : 0.0,
                end: clamped,
              ),
              duration: effectiveDuration,
              curve: curve,
              builder: (context, animatedValue, child) {
                final progress =
                    animatedValue.isNaN
                        ? 0.0
                        : animatedValue.clamp(0.0, 1.0).toDouble();
                final fillWidth = maxWidth * progress;
                final hasGlow = showGlow && progress > 0.0 && fillWidth > 0.0;
                final highlight = Color.lerp(color, Colors.white, 0.35)!;

                return Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: fillWidth,
                    height: height,
                    decoration: BoxDecoration(
                      color: hasGlow ? null : color,
                      gradient:
                          hasGlow
                              ? LinearGradient(
                                colors: [color, highlight],
                                stops: const [0.72, 1.0],
                              )
                              : null,
                      borderRadius: radius,
                      boxShadow:
                          hasGlow
                              ? [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.42),
                                  blurRadius: 8,
                                  spreadRadius: 0.2,
                                ),
                              ]
                              : null,
                    ),
                    child:
                        hasGlow
                            ? CustomPaint(
                              painter: _ProgressGlowTipPainter(
                                color: highlight,
                                borderRadius: borderRadius,
                              ),
                            )
                            : null,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ProgressGlowTipPainter extends CustomPainter {
  const _ProgressGlowTipPainter({
    required this.color,
    required this.borderRadius,
  });

  final Color color;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(borderRadius),
    );
    canvas.save();
    canvas.clipRRect(rrect);

    final glowWidth = math.min(size.width, math.max(size.height * 2.2, 12.0));
    final tipRect = Rect.fromLTWH(
      size.width - glowWidth,
      0,
      glowWidth,
      size.height,
    );
    final sheenPaint =
        Paint()
          ..shader = LinearGradient(
            colors: [
              color.withValues(alpha: 0.0),
              Colors.white.withValues(alpha: 0.45),
            ],
          ).createShader(tipRect);
    canvas.drawRect(tipRect, sheenPaint);

    final tipRadius = math.min(size.height * 0.42, size.width * 0.5);
    final tipCenter = Offset(size.width - tipRadius, size.height / 2);
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.72);
    canvas.drawCircle(tipCenter, tipRadius * 0.72, dotPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ProgressGlowTipPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.borderRadius != borderRadius;
}
