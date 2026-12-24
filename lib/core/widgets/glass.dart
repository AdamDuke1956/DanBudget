import 'package:flutter/material.dart';

import '../feedback/sound_fx.dart';
import '../theme/app_colors.dart';

/// Calm, glare-free ambient canvas background designed for high legibility.
///
/// Replaces distracting floating translucent blobs with a soft, warm tonal
/// wash so foreground cards and text maintain maximum WCAG AAA contrast.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(
                  colors.auroraA.withValues(alpha: colors.isDark ? 0.14 : 0.28),
                  colors.background,
                ),
                colors.background,
                Color.alphaBlend(
                  colors.auroraB.withValues(alpha: colors.isDark ? 0.10 : 0.22),
                  colors.background,
                ),
              ],
              stops: const [0.0, 0.35, 1.0],
            ),
          ),
        ),
        RepaintBoundary(
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  top: -160,
                  right: -120,
                  child: _SoftWashOrb(size: 380, color: colors.auroraA),
                ),
                Positioned(
                  bottom: -180,
                  left: -120,
                  child: _SoftWashOrb(size: 360, color: colors.auroraB),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _SoftWashOrb extends StatelessWidget {
  const _SoftWashOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color,
            color.withValues(alpha: color.a * 0.25),
            color.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
    );
  }
}

/// Crisp, tactile elevated card surface with unmistakable borders and soft
/// depth shadow for effortless readability by older adults.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.blur = false,
    this.tint,
    this.borderColor,
    this.gradient,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool blur;
  final Color? tint;
  final Color? borderColor;
  final Gradient? gradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final br = BorderRadius.circular(radius);
    final baseFill = tint ?? colors.surface;
    final effectiveFill =
        baseFill.a < 0.96
            ? Color.alphaBlend(baseFill, colors.surface)
            : baseFill;

    final effectiveGradient =
        gradient != null
            ? null
            : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(
                  colors.glassHighlight.withValues(
                    alpha: colors.isDark ? 0.22 : 0.45,
                  ),
                  effectiveFill,
                ),
                effectiveFill,
              ],
            );

    Widget panel = Container(
      decoration: BoxDecoration(
        color: gradient != null ? colors.surface : null,
        gradient: gradient ?? effectiveGradient,
        borderRadius: br,
        border: Border.all(
          color: borderColor ?? colors.outline,
          width: 1.4,
        ),
        boxShadow: colors.cardShadow != null ? [colors.cardShadow!] : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child:
            onTap != null
                ? InkWell(
                  borderRadius: br,
                  onTap: onTap,
                  child: Padding(padding: padding, child: child),
                )
                : Padding(padding: padding, child: child),
      ),
    );

    if (onTap != null) {
      return PressableScale(child: panel);
    }
    return panel;
  }
}

/// Subtle tactile spring compression when pressed. Uses a passive [Listener]
/// so it never interferes with child [InkWell] or [FilledButton] tap handling.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final BorderRadius? borderRadius;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Widget inner = widget.child;
    if (widget.onTap != null) {
      inner = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: widget.borderRadius,
          child: inner,
        ),
      );
    }
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed && !reduceMotion ? widget.scale : 1.0,
        duration:
            reduceMotion
                ? Duration.zero
                : (_pressed
                    ? const Duration(milliseconds: 90)
                    : const Duration(milliseconds: 180)),
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: inner,
      ),
    );
  }
}

/// Broadcasts whether the enclosing tab is currently active so entrance
/// animations like [FadeSlideIn] play when a tab first becomes visible.
class TabVisibilityScope extends InheritedWidget {
  const TabVisibilityScope({
    super.key,
    required this.isVisible,
    required super.child,
  });

  final bool isVisible;

  static bool of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<TabVisibilityScope>()
            ?.isVisible ??
        true;
  }

  @override
  bool updateShouldNotify(TabVisibilityScope oldWidget) =>
      isVisible != oldWidget.isVisible;
}

/// Smoothly expands/collapses [child] when [expanded] toggles, bypassing
/// [AnimatedSize] when reduced motion is enabled to avoid zero-duration
/// layout assertions in [RenderAnimatedSize].
class AnimatedDisclosure extends StatelessWidget {
  const AnimatedDisclosure({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
    this.fade = true,
  });

  final bool expanded;
  final Widget child;
  final Duration duration;
  final bool fade;

  @override
  Widget build(BuildContext context) {
    final content = expanded ? child : const SizedBox.shrink();
    if (MediaQuery.disableAnimationsOf(context)) return content;
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child:
          fade
              ? AnimatedOpacity(
                duration: duration,
                opacity: expanded ? 1.0 : 0.0,
                child: content,
              )
              : content,
    );
  }
}

/// Calm one-shot entrance fade + 14px upward glide + subtle scale settle
/// driven by a single controller with an [Interval] stagger.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  late final Animation<double> _scale;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final delayMs = (widget.index * 55).clamp(0, 330);
    const animMs = 420;
    final totalMs = delayMs + animMs;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(delayMs / totalMs, 1.0, curve: Curves.easeOutCubic),
    );
    _opacity = curve;
    _slide = Tween<Offset>(
      begin: const Offset(0, 14),
      end: Offset.zero,
    ).animate(curve);
    _scale = Tween<double>(begin: 0.985, end: 1.0).animate(curve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final visible = TabVisibilityScope.of(context);
    if (reduceMotion) {
      _started = true;
      _controller.value = 1.0;
    } else if (!_started && visible) {
      _started = true;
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
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: _slide.value,
            child: Transform.scale(scale: _scale.value, child: child),
          ),
        );
      },
    );
  }
}

/// Presents a crisp elevated modal bottom sheet with gentle timing and
/// subtle audio/haptic confirmation.
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  SoundFx.play(Sfx.sheet);
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    sheetAnimationStyle: AnimationStyle(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 360),
      reverseDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
    ),
    builder: builder,
  );
}

/// High-contrast tactile bottom-sheet layout with clear grabber, generous
/// header, scrollable content, and an optional pinned footer above the keyboard.
class GlassSheetScaffold extends StatefulWidget {
  const GlassSheetScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.trailing,
    required this.children,
    this.bottom,
  });

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Widget? trailing;
  final List<Widget> children;
  final Widget? bottom;

  @override
  State<GlassSheetScaffold> createState() => _GlassSheetScaffoldState();
}

class _GlassSheetScaffoldState extends State<GlassSheetScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _grabberAnim;
  late final Animation<double> _headerAnim;
  late final Animation<double> _contentAnim;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _grabberAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
    );
    _headerAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.06, 0.72, curve: Curves.easeOutCubic),
    );
    _contentAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.14, 1.0, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _started = true;
      _controller.value = 1.0;
    } else if (!_started) {
      _started = true;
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
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final media = MediaQuery.of(context);
    final reduceMotion = media.disableAnimations;
    final bottomInset = media.viewInsets.bottom;
    final maxHeight = media.size.height * 0.92;
    const topRadius = BorderRadius.vertical(top: Radius.circular(28));

    final grabberPill = Container(
      width: 48,
      height: 5,
      decoration: BoxDecoration(
        color: colors.controlOutline.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
    );

    final headerContent = Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
      child: Row(
        children: [
          if (widget.leadingIcon != null) ...[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: colors.primary.withValues(
                  alpha: colors.isDark ? 0.18 : 0.12,
                ),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.35),
                  width: 1.3,
                ),
              ),
              child: Icon(widget.leadingIcon, color: colors.primary, size: 23),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title, style: text.titleLarge),
                if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(widget.subtitle!, style: text.bodySmall),
                ],
              ],
            ),
          ),
          if (widget.trailing != null) widget.trailing!,
        ],
      ),
    );

    final bodyContent = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        widget.bottom == null ? 24 + bottomInset : 18,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: widget.children,
      ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: ClipRRect(
        borderRadius: topRadius,
        child: Container(
          decoration: BoxDecoration(
            color: colors.sheetFill,
            borderRadius: topRadius,
            border: Border(
              top: BorderSide(color: colors.outline, width: 1.6),
              left: BorderSide(color: colors.outline, width: 1.0),
              right: BorderSide(color: colors.outline, width: 1.0),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Center(
                child:
                    reduceMotion
                        ? grabberPill
                        : AnimatedBuilder(
                          animation: _grabberAnim,
                          child: grabberPill,
                          builder: (context, child) {
                            final t = _grabberAnim.value;
                            return Opacity(
                              opacity: 0.35 + 0.65 * t,
                              child: Transform.scale(
                                scaleX: 0.65 + 0.35 * t,
                                scaleY: 1.0,
                                child: child,
                              ),
                            );
                          },
                        ),
              ),
              reduceMotion
                  ? headerContent
                  : AnimatedBuilder(
                    animation: _headerAnim,
                    child: headerContent,
                    builder: (context, child) {
                      final t = _headerAnim.value;
                      return Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, 8 * (1 - t)),
                          child: child,
                        ),
                      );
                    },
                  ),
              const Divider(height: 1),
              Flexible(
                child:
                    reduceMotion
                        ? bodyContent
                        : AnimatedBuilder(
                          animation: _contentAnim,
                          child: bodyContent,
                          builder: (context, child) {
                            final t = _contentAnim.value;
                            return Opacity(
                              opacity: t,
                              child: Transform.translate(
                                offset: Offset(0, 12 * (1 - t)),
                                child: child,
                              ),
                            );
                          },
                        ),
              ),
              if (widget.bottom != null)
                Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      top: BorderSide(color: colors.outline, width: 1.2),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        14,
                        20,
                        16 + bottomInset,
                      ),
                      child: widget.bottom!,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
