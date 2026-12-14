import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/animated_counter.dart';

import '../../../domain/engine/financial_health_score.dart';

class HealthScoreCard extends StatelessWidget {
  const HealthScoreCard({super.key, required this.health});

  final HealthScoreResult health;

  @override
  Widget build(BuildContext context) {
    Color gradeColor;
    switch (health.grade) {
      case 'A':
        gradeColor = AppColors.primary;
        break;
      case 'B':
        gradeColor = AppColors.accent;
        break;
      case 'C':
        gradeColor = AppColors.warning;
        break;
      default:
        gradeColor = AppColors.danger;
    }

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      collapsedShape: const Border(),
      title: const Text('Financial health'),
      subtitle: Text(
        '${health.totalScore}/100 · Grade ${health.grade}',
        style: TextStyle(color: gradeColor),
      ),
      childrenPadding: const EdgeInsets.only(bottom: 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(health.summary, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),

        _buildScoreBar(
          'Debt Service Ratio (DSR)',
          health.dsrScore,
          35,
          AppColors.needs,
        ),
        const SizedBox(height: 8),
        _buildScoreBar(
          'Savings rate',
          health.savingsScore,
          25,
          AppColors.savings,
        ),
        const SizedBox(height: 8),
        _buildScoreBar(
          'Emergency fund',
          health.emergencyFundScore,
          25,
          AppColors.accent,
        ),
        const SizedBox(height: 8),
        _buildScoreBar(
          'Loan & BNPL safety',
          health.bnplSafetyScore,
          15,
          AppColors.giving,
        ),
        const SizedBox(height: 14),

        if (health.recommendations.isNotEmpty) ...[
          Divider(color: AppColors.outline, height: 20),
          Text(
            'Tips',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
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
                        padding: const EdgeInsets.only(top: 2, right: 6),
                        child: Icon(
                          Icons.check_circle_outline_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          rec,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ],
    );
  }

  Widget _buildScoreBar(String label, int current, int max, Color color) {
    final ratio = (current / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            Text(
              '$current / $max',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        AnimatedProgressBar(
          value: ratio,
          color: color,
          backgroundColor: AppColors.surfaceHigh,
          height: 6,
          borderRadius: 4,
        ),
      ],
    );
  }
}
