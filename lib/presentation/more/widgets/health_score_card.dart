import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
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
      leading: AppIcons.badge(
        icon: Icons.favorite_outline_rounded,
        color: gradeColor,
      ),
      title: const Text('Financial health'),
      subtitle: Text(
        '${health.totalScore}/100 · Grade ${health.grade}',
        style: text.bodySmall?.copyWith(
          color: gradeColor,
          fontWeight: FontWeight.w600,
        ),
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
