import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'glass.dart';

/// Frosted glass card surface built on [GlassPanel] (blur disabled for smooth
/// list scrolling). Keeps its historical constructor API so existing callers
/// upgrade seamlessly.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.borderRadius = 20.0,
    this.raised = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double borderRadius;
  final bool raised;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final raisedTint =
        colors.isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.80);

    return GlassPanel(
      padding: padding,
      radius: borderRadius,
      blur: false,
      tint: color ?? (raised ? raisedTint : null),
      borderColor: borderColor,
      onTap: onTap,
      child: child,
    );
  }
}
