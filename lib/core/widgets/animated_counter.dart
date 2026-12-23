import 'package:flutter/material.dart';

import '../utils/money.dart';

/// Smoothly animates a currency figure in sen when [sen] changes.
class AnimatedMoneyCounter extends StatelessWidget {
  const AnimatedMoneyCounter({
    super.key,
    required this.sen,
    this.style,
    this.duration = const Duration(milliseconds: 240),
    this.curve = Curves.easeOutCubic,
  });

  final int sen;
  final TextStyle? style;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final amount = Money(sen).formatted;
    return Semantics(
      label: amount,
      excludeSemantics: true,
      child: TweenAnimationBuilder<int>(
        tween: IntTween(begin: sen, end: sen),
        duration:
            MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration,
        curve: curve,
        builder: (context, value, child) {
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                style: style,
                children: [
                  TextSpan(
                    text: 'RM\u00a0',
                    style: TextStyle(
                      fontSize: (style?.fontSize ?? 20) * .64,
                      letterSpacing: 0,
                    ),
                  ),
                  TextSpan(text: Money(value).format(withSymbol: false)),
                ],
              ),
              maxLines: 1,
            ),
          );
        },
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
  });

  final double value;
  final Color color;
  final Color? backgroundColor;
  final double height;
  final double borderRadius;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: clamped, end: clamped),
            duration:
                MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : duration,
            curve: curve,
            builder: (context, animatedValue, child) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: constraints.maxWidth * animatedValue,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(borderRadius),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
