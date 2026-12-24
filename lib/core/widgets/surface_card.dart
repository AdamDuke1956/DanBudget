import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'glass.dart';

/// Tactile elevated card surface built on [GlassPanel] with crisp high-contrast
/// borders and generous spacing for effortless readability.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.borderRadius = 22.0,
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
    final raisedTint = raised ? colors.surfaceHigh : colors.surface;

    return GlassPanel(
      padding: padding,
      radius: borderRadius,
      blur: false,
      tint: color ?? raisedTint,
      borderColor: borderColor ?? colors.outline,
      onTap: onTap,
      child: child,
    );
  }
}
