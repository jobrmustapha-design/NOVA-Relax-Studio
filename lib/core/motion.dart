import 'package:flutter/material.dart';

/// Gentle motion primitives for NOVA Relax Studio.
///
/// Every animation here is intentionally slow, short-distance and soft:
/// nothing bounces, flashes or demands attention. When [reducedMotion]
/// is on, entrances become static, presses stop scaling and route
/// transitions are instant.

/// Fades and rises [child] into place once, after an optional [delay].
///
/// The movement is purely vertical, so it reads identically in LTR and
/// RTL layouts. With [reducedMotion] the child is shown as-is.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.reducedMotion = false,
  });

  final Widget child;
  final Duration delay;
  final bool reducedMotion;

  /// Length of the fade/rise itself, excluding [delay].
  static const Duration _entrance = Duration(milliseconds: 520);

  /// How far below its resting place the child starts, in logical pixels.
  static const double _rise = 16;

  @override
  Widget build(BuildContext context) {
    if (reducedMotion) return child;

    final Duration wait = delay.isNegative ? Duration.zero : delay;
    final Duration total = wait + _entrance;
    // The delay is folded into the curve so the whole entrance stays a
    // single stateless tween: hold still, then ease out gently.
    final double start = wait.inMicroseconds / total.inMicroseconds;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (BuildContext context, double value, Widget? child) {
        final double t = value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, _rise * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Wraps [child] in a soft press response: it settles to 97% scale while
/// touched and eases back on release. No ripple, no bounce.
///
/// With [reducedMotion] (or a null [onTap]) the child never scales.
/// [semanticLabel], when given, replaces the child's own semantics so
/// screen readers announce one clear button.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.reducedMotion = false,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool reducedMotion;
  final String? semanticLabel;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  bool get _enabled => widget.onTap != null;

  void _setPressed(bool value) {
    if (!_enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(PressableScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && _pressed) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final bool shrink = _pressed && _enabled && !widget.reducedMotion;

    Widget content = AnimatedScale(
      scale: shrink ? 0.97 : 1,
      duration: widget.reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: widget.child,
    );

    if (widget.semanticLabel != null) {
      content = ExcludeSemantics(child: content);
    }

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      child: MouseRegion(
        cursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          child: content,
        ),
      ),
    );
  }
}

/// A calm page transition: the incoming page fades in while rising a
/// short distance. Vertical only, so it is direction-agnostic (RTL-safe).
///
/// With [reducedMotion] the transition is instant in both directions.
Route<T> novaRoute<T>(Widget page, {bool reducedMotion = false}) {
  return PageRouteBuilder<T>(
    pageBuilder: (BuildContext context, Animation<double> animation,
            Animation<double> secondaryAnimation) =>
        page,
    transitionDuration:
        reducedMotion ? Duration.zero : const Duration(milliseconds: 380),
    reverseTransitionDuration:
        reducedMotion ? Duration.zero : const Duration(milliseconds: 300),
    transitionsBuilder: (BuildContext context, Animation<double> animation,
        Animation<double> secondaryAnimation, Widget child) {
      if (reducedMotion) return child;
      final Animation<double> curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.035),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
