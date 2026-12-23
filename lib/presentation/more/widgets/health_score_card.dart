import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/animated_counter.dart';
import '../../../core/widgets/glass.dart';
import '../../../domain/engine/financial_health_score.dart';

class HealthScoreCard extends StatelessWidget {
  const HealthScoreCard({super.key, required this.health});

  final HealthScoreResult health;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final gradeColor = switch (health.grade) {
      'A' => colors.primary,
      'B' => colors.accent,
      'C' => colors.warning,
      _ => colors.danger,
    };

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      collapsedShape: const Border(),
      leading: _AnimatedScoreRing(
        score: health.totalScore,
        color: gradeColor,
        trackColor: colors.glassBorder,
      ),
      title: const Text('Financial health'),
      subtitle: AnimatedDefaultTextStyle(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        style: (text.bodySmall ?? const TextStyle()).copyWith(
          color: gradeColor,
          fontWeight: FontWeight.w600,
        ),
        child: Text('${health.totalScore}/100 · Grade ${health.grade}'),
      ),
      childrenPadding: const EdgeInsets.only(bottom: 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(health.summary, style: text.bodyMedium),
        const SizedBox(height: 14),
        GlassPanel(
          radius: 16,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildScoreBar(
                context,
                colors,
                'Debt Service Ratio (DSR)',
                health.dsrScore,
                35,
                colors.needs,
              ),
              const SizedBox(height: 10),
              _buildScoreBar(
                context,
                colors,
                'Savings rate',
                health.savingsScore,
                25,
                colors.savings,
              ),
              const SizedBox(height: 10),
              _buildScoreBar(
                context,
                colors,
                'Emergency fund',
                health.emergencyFundScore,
                25,
                colors.accent,
              ),
              const SizedBox(height: 10),
              _buildScoreBar(
                context,
                colors,
                'Loan & BNPL safety',
                health.bnplSafetyScore,
                15,
                colors.giving,
              ),
            ],
          ),
        ),
        if (health.recommendations.isNotEmpty) ...[
          const SizedBox(height: 14),
          GlassPanel(
            radius: 16,
            padding: const EdgeInsets.all(14),
            tint: colors.primary.withValues(alpha: colors.isDark ? 0.08 : 0.06),
            borderColor: colors.primary.withValues(alpha: 0.22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tips', style: text.titleMedium?.copyWith(fontSize: 13.5)),
                const SizedBox(height: 8),
                ...health.recommendations
                    .take(3)
                    .map(
                      (rec) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2, right: 8),
                              child: Icon(
                                Icons.check_circle_outline_rounded,
                                size: 15,
                                color: colors.primary,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                rec,
                                style: text.bodySmall?.copyWith(
                                  color: colors.textPrimary,
                                  height: 1.38,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildScoreBar(
    BuildContext context,
    AppPalette colors,
    String label,
    int current,
    int max,
    Color color,
  ) {
    final ratio = (current / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
            Text(
              '$current / $max',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        AnimatedProgressBar(
          value: ratio,
          color: color,
          backgroundColor: colors.glassFill,
          height: 6,
          borderRadius: 6,
        ),
      ],
    );
  }
}

class _AnimatedScoreRing extends StatefulWidget {
  const _AnimatedScoreRing({
    required this.score,
    required this.color,
    required this.trackColor,
  });

  final int score;
  final Color color;
  final Color trackColor;

  @override
  State<_AnimatedScoreRing> createState() => _AnimatedScoreRingState();
}

class _AnimatedScoreRingState extends State<_AnimatedScoreRing>
    with SingleTickerProviderStateMixin {
  static const _scoreDuration = Duration(milliseconds: 620);
  static const _colorDuration = Duration(milliseconds: 300);

  late final AnimationController _controller;
  late double _beginProgress;
  late double _endProgress;
  late Color _beginColor;
  late Color _endColor;
  bool _started = false;
  bool _reduceMotion = false;

  double _clampedProgress(int score) => (score / 100.0).clamp(0.0, 1.0);

  double get _currentProgress {
    final t = Curves.easeOutCubic.transform(_controller.value.clamp(0.0, 1.0));
    return (_beginProgress + (_endProgress - _beginProgress) * t).clamp(
      0.0,
      1.0,
    );
  }

  Color get _currentColor {
    final t = Curves.easeOutCubic.transform(_controller.value.clamp(0.0, 1.0));
    return Color.lerp(_beginColor, _endColor, t) ?? _endColor;
  }

  void _jumpToTarget() {
    if (_controller.isAnimating) {
      _controller.stop();
    }
    _beginProgress = _endProgress;
    _beginColor = _endColor;
    _controller.value = 1.0;
  }

  @override
  void initState() {
    super.initState();
    _beginProgress = 0.0;
    _endProgress = _clampedProgress(widget.score);
    _beginColor = widget.color;
    _endColor = widget.color;
    _controller = AnimationController(vsync: this, duration: _scoreDuration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      _started = true;
      _jumpToTarget();
    } else if (!_started) {
      _started = true;
      if (_endProgress > 0.0) {
        _controller.forward(from: 0.0);
      } else {
        _jumpToTarget();
      }
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedScoreRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextProgress = _clampedProgress(widget.score);
    final progressChanged = nextProgress != _endProgress;
    final colorChanged = widget.color != _endColor;

    if (!progressChanged && !colorChanged) return;

    if (_reduceMotion) {
      _endProgress = nextProgress;
      _endColor = widget.color;
      _jumpToTarget();
    } else {
      _beginProgress = _currentProgress;
      _beginColor = _currentColor;
      _endProgress = nextProgress;
      _endColor = widget.color;
      _controller.duration = progressChanged ? _scoreDuration : _colorDuration;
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: SizedBox(
        width: 42,
        height: 42,
        child:
            reduceMotion
                ? _buildRing(_endProgress, _endColor)
                : AnimatedBuilder(
                  animation: _controller,
                  builder:
                      (context, _) =>
                          _buildRing(_currentProgress, _currentColor),
                ),
      ),
    );
  }

  Widget _buildRing(double progress, Color color) {
    final displayScore = (progress * 100).round();
    return CustomPaint(
      painter: _ScoreRingPainter(
        progress: progress,
        color: color,
        trackColor: widget.trackColor,
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$displayScore',
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  _ScoreRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 3.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth - 4.0) / 2;
    if (radius <= 0) return;

    final trackPaint =
        Paint()
          ..color = trackColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final clampedProgress = progress.clamp(0.0, 1.0);
    if (clampedProgress <= 0) return;

    final sweepAngle = 2 * math.pi * clampedProgress;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final tailColor = color.withValues(alpha: 0.45);
    final highlightColor = Color.lerp(color, Colors.white, 0.35)!;
    final capOffset =
        math.min(0.18, (2 * math.pi - sweepAngle) / 2).clamp(0.0, 0.18);
    final gradEnd = math.min(capOffset + math.max(sweepAngle, 0.01), 2 * math.pi);

    final arcPaint =
        Paint()
          ..shader = SweepGradient(
            startAngle: capOffset,
            endAngle: gradEnd,
            tileMode: TileMode.clamp,
            colors: [tailColor, color, highlightColor],
            stops: const [0.0, 0.62, 1.0],
            transform: GradientRotation(-math.pi / 2 - capOffset),
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, arcPaint);

    final tipAngle = -math.pi / 2 + sweepAngle;
    final tipCenter = Offset(
      center.dx + radius * math.cos(tipAngle),
      center.dy + radius * math.sin(tipAngle),
    );
    final haloPaint =
        Paint()
          ..color = highlightColor.withValues(alpha: 0.48)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8);
    canvas.drawCircle(tipCenter, strokeWidth * 0.85, haloPaint);

    final tipDotPaint =
        Paint()
          ..color = Color.lerp(color, Colors.white, 0.68)!
          ..style = PaintingStyle.fill;
    canvas.drawCircle(tipCenter, strokeWidth * 0.44, tipDotPaint);
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}
