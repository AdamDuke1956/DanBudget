import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'glass.dart';
import 'ledger.dart';

/// Frosted glass shimmer placeholder isolated in a [RepaintBoundary].
///
/// Renders a subtle sweeping glass sheen while loading, and falls back to a
/// static soft glass fill when [MediaQuery.disableAnimationsOf] is true.
class GlassShimmerSkeleton extends StatefulWidget {
  const GlassShimmerSkeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = 12,
    this.margin,
    this.duration = const Duration(milliseconds: 1400),
  });

  final double? width;
  final double height;
  final double radius;
  final EdgeInsetsGeometry? margin;
  final Duration duration;

  @override
  State<GlassShimmerSkeleton> createState() => _GlassShimmerSkeletonState();
}

class _GlassShimmerSkeletonState extends State<GlassShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(GlassShimmerSkeleton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
      if (!MediaQuery.disableAnimationsOf(context)) {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final br = BorderRadius.circular(widget.radius);
    final baseColor =
        colors.isDark
            ? colors.glassFill.withValues(alpha: 0.11)
            : colors.outline.withValues(alpha: 0.45);
    final highlightColor =
        colors.isDark
            ? colors.glassHighlight.withValues(alpha: 0.24)
            : Colors.white.withValues(alpha: 0.78);

    Widget box = Container(
      width: widget.width,
      height: widget.height,
      margin: widget.margin,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: br,
        border: Border.all(
          color: colors.glassBorder.withValues(
            alpha: colors.isDark ? 0.10 : 0.55,
          ),
          width: 0.75,
        ),
      ),
      child:
          reduceMotion
              ? null
              : ClipRRect(
                borderRadius: br,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _ShimmerSweepPainter(
                          progress: _controller.value,
                          highlightColor: highlightColor,
                        ),
                      );
                    },
                  ),
                ),
              ),
    );

    return ExcludeSemantics(child: box);
  }
}

class _ShimmerSweepPainter extends CustomPainter {
  const _ShimmerSweepPainter({
    required this.progress,
    required this.highlightColor,
  });

  final double progress;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bandWidth = math.max(size.width * 0.55, 64.0);
    final travel = size.width + bandWidth * 2;
    final centerX = -bandWidth + travel * progress;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final shaderRect = Rect.fromLTWH(
      centerX - bandWidth * 0.5,
      0,
      bandWidth,
      size.height,
    );
    final paint =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              highlightColor.withValues(alpha: 0.0),
              highlightColor,
              highlightColor.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(shaderRect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(_ShimmerSweepPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.highlightColor != highlightColor;
}

/// Loading skeleton preset tailored to dashboard screens (Home, Plan).
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final gutter = pageGutter(context);
    return Semantics(
      label: 'Loading dashboard',
      excludeSemantics: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          gutter,
          16,
          gutter,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    GlassShimmerSkeleton(width: 132, height: 22, radius: 8),
                    SizedBox(height: 8),
                    GlassShimmerSkeleton(width: 108, height: 12, radius: 6),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const GlassShimmerSkeleton(width: 40, height: 40, radius: 20),
            ],
          ),
          const SizedBox(height: 18),
          GlassPanel(
            radius: 24,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Row(
                  children: [
                    Expanded(
                      child: GlassShimmerSkeleton(
                        width: 128,
                        height: 14,
                        radius: 7,
                      ),
                    ),
                    SizedBox(width: 12),
                    GlassShimmerSkeleton(width: 78, height: 26, radius: 999),
                  ],
                ),
                SizedBox(height: 14),
                GlassShimmerSkeleton(width: 184, height: 36, radius: 10),
                SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    GlassShimmerSkeleton(width: 112, height: 24, radius: 999),
                    GlassShimmerSkeleton(width: 96, height: 24, radius: 999),
                  ],
                ),
                SizedBox(height: 16),
                GlassShimmerSkeleton(height: 14, radius: 6),
                SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GlassShimmerSkeleton(
                            width: 84,
                            height: 11,
                            radius: 5,
                          ),
                          SizedBox(height: 6),
                          GlassShimmerSkeleton(
                            width: 96,
                            height: 16,
                            radius: 6,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GlassShimmerSkeleton(
                            width: 72,
                            height: 11,
                            radius: 5,
                          ),
                          SizedBox(height: 6),
                          GlassShimmerSkeleton(
                            width: 88,
                            height: 16,
                            radius: 6,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassPanel(
            radius: 20,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                GlassShimmerSkeleton(width: 140, height: 18, radius: 7),
                SizedBox(height: 16),
                GlassShimmerSkeleton(height: 10, radius: 6),
                SizedBox(height: 14),
                _SkeletonRow(),
                SizedBox(height: 12),
                _SkeletonRow(),
                SizedBox(height: 12),
                _SkeletonRow(),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassPanel(
            radius: 20,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                GlassShimmerSkeleton(width: 124, height: 18, radius: 7),
                SizedBox(height: 14),
                _SkeletonRow(),
                SizedBox(height: 12),
                _SkeletonRow(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Loading skeleton preset tailored to hero + list screens (Commitments, Expenses).
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final gutter = pageGutter(context);
    return Semantics(
      label: 'Loading list',
      excludeSemantics: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          gutter,
          16,
          gutter,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: GlassShimmerSkeleton(width: 136, height: 24, radius: 8),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            radius: 24,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                GlassShimmerSkeleton(width: 118, height: 12, radius: 6),
                SizedBox(height: 10),
                GlassShimmerSkeleton(width: 176, height: 34, radius: 10),
                SizedBox(height: 10),
                GlassShimmerSkeleton(width: 144, height: 12, radius: 6),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GlassShimmerSkeleton(width: 68, height: 34, radius: 999),
              GlassShimmerSkeleton(width: 96, height: 34, radius: 999),
              GlassShimmerSkeleton(width: 84, height: 34, radius: 999),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < itemCount; i++) ...[
            GlassPanel(
              radius: 18,
              padding: const EdgeInsets.all(14),
              child: const _SkeletonRow(),
            ),
            if (i < itemCount - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        GlassShimmerSkeleton(width: 36, height: 36, radius: 11),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(
                widthFactor: 0.72,
                child: GlassShimmerSkeleton(height: 13, radius: 6),
              ),
              SizedBox(height: 6),
              FractionallySizedBox(
                widthFactor: 0.48,
                child: GlassShimmerSkeleton(height: 10, radius: 5),
              ),
            ],
          ),
        ),
        SizedBox(width: 12),
        GlassShimmerSkeleton(width: 56, height: 14, radius: 6),
      ],
    );
  }
}

/// One-shot diagonal specular glass light-reflection sweep across hero cards.
///
/// Plays once when [TabVisibilityScope.of] becomes true, isolates its paint
/// inside a [RepaintBoundary], and is completely skipped when reduced motion
/// is enabled.
class GlassSheenOverlay extends StatefulWidget {
  const GlassSheenOverlay({
    super.key,
    required this.child,
    this.radius = 24,
    this.duration = const Duration(milliseconds: 580),
    this.delay = const Duration(milliseconds: 110),
  });

  final Widget child;
  final double radius;
  final Duration duration;
  final Duration delay;

  @override
  State<GlassSheenOverlay> createState() => _GlassSheenOverlayState();
}

class _GlassSheenOverlayState extends State<GlassSheenOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _sweep;
  bool _played = false;

  @override
  void initState() {
    super.initState();
    final totalMs = widget.delay.inMilliseconds + widget.duration.inMilliseconds;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: math.max(totalMs, 1)),
    );
    final startFrac =
        totalMs > 0 ? (widget.delay.inMilliseconds / totalMs).clamp(0.0, 0.8) : 0.0;
    _sweep = CurvedAnimation(
      parent: _controller,
      curve: Interval(startFrac, 1.0, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final visible = TabVisibilityScope.of(context);
    if (reduceMotion) {
      _played = true;
      _controller.value = 1.0;
    } else if (!_played && visible) {
      _played = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    final colors = AppColors.of(context);
    final sheenColor =
        colors.isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.36);

    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.radius),
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _sweep,
                  builder: (context, _) {
                    final t = _sweep.value;
                    if (t <= 0.0 || t >= 1.0) {
                      return const SizedBox.shrink();
                    }
                    return CustomPaint(
                      painter: _GlassSheenPainter(
                        progress: t,
                        color: sheenColor,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlassSheenPainter extends CustomPainter {
  const _GlassSheenPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Soft bell envelope so the sheen fades in and out gently at the edges.
    final envelope = math.sin(progress * math.pi).clamp(0.0, 1.0);
    final peakAlpha = color.a * envelope;
    if (peakAlpha <= 0.001) return;

    final bandWidth = math.max(size.width * 0.38, 72.0);
    final diagSpan = size.width + size.height * 0.45 + bandWidth * 2;
    final xOffset = -bandWidth + diagSpan * progress;

    canvas.save();
    canvas.translate(xOffset, 0);
    canvas.skew(-0.34, 0.0);

    final rect = Rect.fromLTWH(
      -bandWidth * 0.5,
      -size.height * 0.1,
      bandWidth,
      size.height * 1.2,
    );
    final paint =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              color.withValues(alpha: 0.0),
              color.withValues(alpha: peakAlpha),
              color.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(rect);
    canvas.drawRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassSheenPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// One-shot 420ms radial ring + micro-sparkle burst isolated in a
/// [RepaintBoundary]. Trigger by incrementing [trigger], toggling [active]
/// from false to true, or mounting with [playOnInit] set to true.
class CelebrationBurst extends StatefulWidget {
  const CelebrationBurst({
    super.key,
    required this.child,
    this.trigger = 0,
    this.active = false,
    this.playOnInit = false,
    this.color,
    this.secondaryColor,
    this.duration = const Duration(milliseconds: 420),
    this.radius = 26,
  });

  final Widget child;
  final int trigger;
  final bool active;
  final bool playOnInit;
  final Color? color;
  final Color? secondaryColor;
  final Duration duration;
  final double radius;

  @override
  State<CelebrationBurst> createState() => _CelebrationBurstState();
}

class _CelebrationBurstState extends State<CelebrationBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.0;
      _initialized = true;
      return;
    }
    if (!_initialized) {
      _initialized = true;
      if (widget.playOnInit || (widget.active && widget.trigger > 0)) {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void didUpdateWidget(CelebrationBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (MediaQuery.disableAnimationsOf(context)) return;

    final counterFired = widget.trigger > oldWidget.trigger;
    final boolFired = widget.active && !oldWidget.active;
    if (counterFired || boolFired) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    final colors = AppColors.of(context);
    final primary = widget.color ?? colors.primary;
    final secondary = widget.secondaryColor ?? colors.success;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = _controller.value;
                  if (t <= 0.0 || t >= 1.0) {
                    return const SizedBox.shrink();
                  }
                  return CustomPaint(
                    painter: _CelebrationBurstPainter(
                      progress: t,
                      primary: primary,
                      secondary: secondary,
                      maxRadius: widget.radius,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CelebrationBurstPainter extends CustomPainter {
  const _CelebrationBurstPainter({
    required this.progress,
    required this.primary,
    required this.secondary,
    required this.maxRadius,
  });

  final double progress;
  final Color primary;
  final Color secondary;
  final double maxRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(progress);

    // Expanding radial ring.
    final ringProgress = (progress / 0.82).clamp(0.0, 1.0);
    if (ringProgress < 1.0) {
      final ringEased = Curves.easeOutCubic.transform(ringProgress);
      final ringAlpha = (1.0 - ringProgress) * 0.65;
      final ringPaint =
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4 * (1.0 - ringEased * 0.75)
            ..color = primary.withValues(alpha: ringAlpha);
      canvas.drawCircle(
        center,
        maxRadius * (0.28 + ringEased * 0.72),
        ringPaint,
      );
    }

    // 8 radial micro-sparkles.
    const count = 8;
    final sparkleAlpha = (1.0 - Curves.easeInQuad.transform(progress)).clamp(
      0.0,
      1.0,
    );
    final sparkleRadius = (2.8 * (1.0 - eased * 0.78)).clamp(0.4, 2.8);
    for (var i = 0; i < count; i++) {
      final angle = (i * 2 * math.pi / count) - math.pi / 2;
      final distance =
          maxRadius * (i.isEven ? 1.05 : 0.82) * (0.22 + eased * 0.85);
      final pos = Offset(
        center.dx + math.cos(angle) * distance,
        center.dy + math.sin(angle) * distance,
      );
      final paint =
          Paint()
            ..color = (i.isEven ? primary : secondary).withValues(
              alpha: sparkleAlpha,
            );
      canvas.drawCircle(pos, sparkleRadius, paint);
    }
  }

  @override
  bool shouldRepaint(_CelebrationBurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary ||
      oldDelegate.maxRadius != maxRadius;
}

/// Smoothly animates a numeric/percentage/month text label with tabular
/// figures and automatic reduced-motion handling.
class AnimatedCountText extends StatelessWidget {
  const AnimatedCountText({
    super.key,
    required this.value,
    required this.builder,
    this.begin,
    this.style,
    this.duration = const Duration(milliseconds: 280),
    this.curve = Curves.easeOutCubic,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.semanticLabel,
  });

  final double value;
  final String Function(double value) builder;

  /// Optional explicit starting value for the first transition (useful inside
  /// keyed switchers where a previous value is known).
  final double? begin;
  final TextStyle? style;
  final Duration duration;
  final Curve curve;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final effectiveStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final finalText = builder(value);

    return Semantics(
      label: semanticLabel ?? finalText,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(
          begin: reduceMotion ? value : (begin ?? value),
          end: value,
        ),
        duration: reduceMotion ? Duration.zero : duration,
        curve: curve,
        builder: (context, animatedValue, _) {
          return Text(
            builder(animatedValue),
            style: effectiveStyle,
            textAlign: textAlign,
            maxLines: maxLines,
            overflow: overflow,
          );
        },
      ),
    );
  }
}

/// Horizontal directional slide + fade [AnimatedSwitcher].
///
/// Pass [direction] as `+1` (next / slide from right), `-1` (previous / slide
/// from left), or `0` (pure fade). Respects [MediaQuery.disableAnimationsOf].
class DirectionalSlideSwitcher extends StatelessWidget {
  const DirectionalSlideSwitcher({
    super.key,
    required this.direction,
    required this.child,
    this.duration = const Duration(milliseconds: 220),
    this.slideDistance = 0.06,
    this.alignment = Alignment.topCenter,
  });

  final int direction;
  final Widget child;
  final Duration duration;
  final double slideDistance;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final effectiveDuration = reduceMotion ? Duration.zero : duration;
    final normalizedDir = direction.sign;

    return ClipRect(
      child: AnimatedSwitcher(
        duration: effectiveDuration,
        reverseDuration: effectiveDuration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder:
            (currentChild, previousChildren) => Stack(
              alignment: alignment,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            ),
        transitionBuilder: (transitionChild, animation) {
          if (reduceMotion) return transitionChild;
          final isIncoming = transitionChild.key == child.key;
          final offsetDx =
              normalizedDir == 0
                  ? 0.0
                  : (isIncoming ? normalizedDir : -normalizedDir) *
                      slideDistance;
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(offsetDx, 0),
                end: Offset.zero,
              ).animate(animation),
              child: transitionChild,
            ),
          );
        },
        child: child,
      ),
    );
  }
}

/// High-contrast animated status badge that smoothly transitions color,
/// border, and label when financial statuses update.
class AnimatedStatusPill extends StatelessWidget {
  const AnimatedStatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.filled = true,
    this.onTap,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

    final bg =
        filled
            ? Color.alphaBlend(
              color.withValues(alpha: colors.isDark ? 0.20 : 0.11),
              colors.surface,
            )
            : colors.surfaceHigh;
    final border = filled ? color.withValues(alpha: 0.45) : colors.outline;

    final pill = AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 1.3),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: AnimatedDefaultTextStyle(
              duration: duration,
              curve: Curves.easeOutCubic,
              style: TextStyle(
                fontFamily: Theme.of(context).textTheme.labelMedium?.fontFamily,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return pill;
    return PressableScale(
      scale: 0.96,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: pill,
        ),
      ),
    );
  }
}

/// Calm one-shot breathing halo for welcoming headers, active icons, and
/// important alerts. Gently peaks once and settles at rest so it never
/// distracts older users or blocks reduced-motion accessibility.
class SoftPulseHalo extends StatefulWidget {
  const SoftPulseHalo({
    super.key,
    required this.child,
    required this.color,
    this.radius = 20,
    this.active = true,
  });

  final Widget child;
  final Color color;
  final double radius;
  final bool active;

  @override
  State<SoftPulseHalo> createState() => _SoftPulseHaloState();
}

class _SoftPulseHaloState extends State<SoftPulseHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _played = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  void _sync() {
    final shouldRun =
        widget.active && !MediaQuery.disableAnimationsOf(context);
    if (!shouldRun) {
      if (_controller.isAnimating) _controller.stop();
      _controller.value = 0.0;
    } else if (!_played) {
      _played = true;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant SoftPulseHalo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _played = false;
      _sync();
    } else if (!widget.active && oldWidget.active) {
      _sync();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final envelope = math.sin(_controller.value * math.pi).clamp(0.0, 1.0);
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: 0.12 + 0.22 * envelope),
                  blurRadius: 8 + 10 * envelope,
                  spreadRadius: 0.5 + 1.8 * envelope,
                ),
              ],
            ),
            child: child,
          );
        },
      ),
    );
  }
}
