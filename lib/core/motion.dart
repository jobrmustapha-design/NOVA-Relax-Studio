import 'package:flutter/material.dart';

/// Gentle motion primitives for NOVA Relax Studio.
///
/// Every animation here is intentionally slow, short-distance and soft:
/// nothing bounces, flashes or demands attention. When reduced motion is
/// on, entrances become static, presses stop scaling and route
/// transitions are instant.
///
/// ## Reduced motion: two sources, either one wins
///
/// 1. The in-app setting (`NovaSettings.reducedMotion`), passed by callers
///    through the `reducedMotion` parameter of each primitive below.
/// 2. The operating-system setting, exposed by Flutter as
///    `MediaQuery.disableAnimations`, read automatically from context.
///
/// [NovaMotion.isReduced] combines both. Primitives that receive a
/// [BuildContext] check the system setting themselves, so an OS-level
/// "remove animations" choice is honoured even if a caller forgets to
/// pass the in-app setting.
///
/// ## Performance guardrails
///
/// * Only `Opacity` and `Transform` are animated (compositor-friendly:
///   no layout, no repaint of the child, which is passed through the
///   builder's cached `child` slot). Never animate blur, shadows, size
///   or padding through these primitives.
/// * Durations, distances and cascade delays are clamped to calm maxima
///   (see [NovaMotion]) so a call site cannot accidentally request an
///   aggressive or endless animation.
/// * Entrances run once. There is no looping animation in this file;
///   ambient loops belong to individual experiences and must pause when
///   off-screen or when reduced motion is on.
/// * With reduced motion, wrappers are skipped entirely: the child is
///   returned as-is, with zero animation overhead.
///
/// See `docs/ANIMATIONS.md` for the full guide and usage examples.

/// Design-system motion tokens and shared helpers.
///
/// Use these constants instead of hard-coding durations or curves at call
/// sites, so the whole app moves with one calm rhythm:
///
/// ```dart
/// AnimatedOpacity(
///   opacity: visible ? 1 : 0,
///   duration: NovaMotion.effectiveDuration(
///     NovaMotion.quickFade,
///     reduced: NovaMotion.isReduced(context, setting: settings.reducedMotion),
///   ),
///   curve: NovaMotion.standard,
///   child: child,
/// )
/// ```
abstract final class NovaMotion {
  // ---------------------------------------------------------------------
  // Durations
  // ---------------------------------------------------------------------

  /// No animation at all (reduced motion, or an explicitly static state).
  static const Duration instant = Duration.zero;

  /// Press feedback on tappable cards and chips.
  static const Duration press = Duration(milliseconds: 160);

  /// Short cross-fade for in-page content swaps.
  static const Duration quickFade = Duration(milliseconds: 240);

  /// Page transition, forward direction (fade + rise + soft scale).
  static const Duration route = Duration(milliseconds: 380);

  /// Page transition, reverse direction (slightly quicker, still soft).
  static const Duration routeReverse = Duration(milliseconds: 300);

  /// Fade-only page transition, forward direction.
  static const Duration fadeRoute = Duration(milliseconds: 300);

  /// Fade-only page transition, reverse direction.
  static const Duration fadeRouteReverse = Duration(milliseconds: 240);

  /// One element's entrance (fade + rise), excluding any cascade delay.
  static const Duration entrance = Duration(milliseconds: 520);

  /// Delay added between two consecutive elements of a cascade.
  static const Duration cascadeStep = Duration(milliseconds: 60);

  /// Hard cap on cascade delay: elements beyond the cap appear together
  /// with the last staggered one instead of trickling in forever. This
  /// keeps long lists and grids feeling responsive.
  static const Duration cascadeMaxDelay = Duration(milliseconds: 360);

  /// Longest entrance delay [FadeSlideIn] will honour.
  static const Duration maxEntranceDelay = Duration(milliseconds: 600);

  /// Longest entrance duration [FadeSlideIn] will honour.
  static const Duration maxEntranceDuration = Duration(milliseconds: 900);

  /// Longest press duration [PressableScale] will honour.
  static const Duration maxPressDuration = Duration(milliseconds: 320);

  /// Longest per-step cascade delay [cascadeDelay] will honour.
  static const Duration maxCascadeStep = Duration(milliseconds: 120);

  // ---------------------------------------------------------------------
  // Curves (no bounce, no overshoot, ever)
  // ---------------------------------------------------------------------

  /// Elements arriving: fast start, long gentle settle.
  static const Curve enter = Curves.easeOutCubic;

  /// Elements leaving: gentle start, decisive exit.
  static const Curve exit = Curves.easeInCubic;

  /// State changes that stay on screen (selection, toggles, cross-fades).
  static const Curve standard = Curves.easeInOutCubic;

  /// Press feedback; same family as [enter] so touch feels consistent.
  static const Curve pressCurve = Curves.easeOutCubic;

  // ---------------------------------------------------------------------
  // Distances and scales
  // ---------------------------------------------------------------------

  /// How far below its resting place an entering element starts,
  /// in logical pixels. Vertical only, so RTL-safe.
  static const double entranceRise = 16;

  /// Largest rise [FadeSlideIn] will honour, in logical pixels.
  static const double maxEntranceRise = 32;

  /// Route rise as a fraction of the page height (0.035 = 3.5%).
  static const double routeRiseFraction = 0.035;

  /// Scale a page starts from during a forward route transition.
  /// Kept very close to 1: a breath, not a zoom.
  static const double routeScaleBegin = 0.985;

  /// Scale a page settles to while another page covers it.
  static const double coveredScale = 0.992;

  /// Scale of a pressed card or chip.
  static const double pressScale = 0.97;

  /// Smallest pressed scale [PressableScale] will honour.
  static const double minPressScale = 0.94;

  // ---------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------

  /// Whether motion should be reduced for [context].
  ///
  /// [setting] is the in-app preference (`NovaSettings.reducedMotion`).
  /// The OS-level `MediaQuery.disableAnimations` is OR-ed in: either
  /// source asking for calm is enough.
  static bool isReduced(BuildContext context, {bool setting = false}) {
    if (setting) return true;
    return MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  }

  /// [duration] unchanged, or [instant] when [reduced] is true.
  ///
  /// For `Animated*` widgets at call sites that are not covered by the
  /// primitives in this file.
  static Duration effectiveDuration(
    Duration duration, {
    bool reduced = false,
  }) {
    if (reduced || duration.isNegative) return instant;
    return duration;
  }

  /// Entrance delay for the [index]-th element of a cascade.
  ///
  /// The delay grows by [step] per element but is capped at
  /// [cascadeMaxDelay], and [step] itself is capped at [maxCascadeStep],
  /// so a 12-card grid and a 100-row list both finish appearing quickly.
  /// Negative inputs are treated as zero.
  static Duration cascadeDelay(
    int index, {
    Duration base = Duration.zero,
    Duration step = cascadeStep,
    int maxSteps = 6,
  }) {
    final int safeIndex = index < 0 ? 0 : index;
    final int safeMaxSteps = maxSteps < 0 ? 0 : (maxSteps > 12 ? 12 : maxSteps);
    final int steps = safeIndex > safeMaxSteps ? safeMaxSteps : safeIndex;
    final Duration safeBase = _clampedDuration(base, cascadeMaxDelay);
    final Duration safeStep = _clampedDuration(step, maxCascadeStep);
    final Duration total = safeBase + safeStep * steps;
    return total > cascadeMaxDelay ? cascadeMaxDelay : total;
  }

  /// Wraps each of [children] in a [StaggeredEntrance] so they fade and
  /// rise one after another. Ready to spread into a `Column`, `ListView`
  /// or grid `children` list:
  ///
  /// ```dart
  /// ListView(
  ///   children: NovaMotion.stagger(
  ///     cards,
  ///     reducedMotion: settings.reducedMotion,
  ///   ),
  /// )
  /// ```
  ///
  /// With [reducedMotion] the children are returned unwrapped (a copy of
  /// the list, so callers may mutate the result safely). Keys stay on the
  /// children themselves; for dynamically reordered lists, wrap items in
  /// [StaggeredEntrance] directly and give the wrapper a stable key.
  static List<Widget> stagger(
    List<Widget> children, {
    bool reducedMotion = false,
    Duration baseDelay = Duration.zero,
    Duration step = cascadeStep,
    Duration duration = entrance,
  }) {
    if (children.isEmpty) return const <Widget>[];
    if (reducedMotion) return List<Widget>.of(children);
    return <Widget>[
      for (int i = 0; i < children.length; i++)
        StaggeredEntrance(
          index: i,
          reducedMotion: reducedMotion,
          baseDelay: baseDelay,
          step: step,
          duration: duration,
          child: children[i],
        ),
    ];
  }

  static Duration _clampedDuration(Duration value, Duration max) {
    if (value.isNegative) return Duration.zero;
    return value > max ? max : value;
  }

  static double _clampedDouble(
    double value, {
    required double min,
    required double max,
    required double fallback,
  }) {
    if (!value.isFinite) return fallback;
    return value.clamp(min, max).toDouble();
  }
}

/// Convenience access to the system reduced-motion preference.
///
/// ```dart
/// final bool reduced =
///     context.novaReducedMotion || settings.reducedMotion;
/// ```
///
/// Prefer [NovaMotion.isReduced] when the in-app setting is at hand; it
/// expresses the same combination in one call.
extension NovaMotionContext on BuildContext {
  /// True when the OS asks for animations to be removed.
  bool get novaReducedMotion => NovaMotion.isReduced(this);
}

/// Fades and rises [child] into place once, after an optional [delay].
///
/// The movement is purely vertical, so it reads identically in LTR and
/// RTL layouts. With reduced motion (in-app [reducedMotion] or the OS
/// setting) the child is shown as-is, with no wrapper overhead.
///
/// [duration] and [rise] default to the design-system tokens and are
/// clamped to calm maxima ([NovaMotion.maxEntranceDuration],
/// [NovaMotion.maxEntranceRise]); [delay] is clamped to
/// [NovaMotion.maxEntranceDelay]. To replay the entrance (for example
/// when swapping content), give the widget a new [ValueKey].
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.reducedMotion = false,
    this.duration = NovaMotion.entrance,
    this.rise = NovaMotion.entranceRise,
    this.curve = NovaMotion.enter,
  });

  final Widget child;
  final Duration delay;
  final bool reducedMotion;

  /// Length of the fade/rise itself, excluding [delay].
  final Duration duration;

  /// How far below its resting place the child starts, in logical pixels.
  final double rise;

  /// Easing of the fade/rise. Keep to the [NovaMotion] curves: no bounce.
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    if (NovaMotion.isReduced(context, setting: reducedMotion)) return child;

    final Duration wait =
        NovaMotion._clampedDuration(delay, NovaMotion.maxEntranceDelay);
    final Duration length =
        NovaMotion._clampedDuration(duration, NovaMotion.maxEntranceDuration);
    if (length == Duration.zero) return child;
    final double distance = NovaMotion._clampedDouble(
      rise,
      min: 0,
      max: NovaMotion.maxEntranceRise,
      fallback: NovaMotion.entranceRise,
    );

    final Duration total = wait + length;
    // The delay is folded into the curve so the whole entrance stays a
    // single stateless tween: hold still, then ease out gently.
    final double start = wait.inMicroseconds / total.inMicroseconds;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: curve),
      child: child,
      builder: (BuildContext context, double value, Widget? child) {
        final double t = value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, distance * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// One element of a cascading entrance: a [FadeSlideIn] whose delay is
/// derived from [index] via [NovaMotion.cascadeDelay] (capped, so long
/// lists never trickle in).
///
/// Use directly in `ListView.builder` / grid `itemBuilder`s, or wrap a
/// whole static list at once with [NovaMotion.stagger]:
///
/// ```dart
/// itemBuilder: (context, index) => StaggeredEntrance(
///   index: index,
///   reducedMotion: settings.reducedMotion,
///   child: ExperienceCard(...),
/// ),
/// ```
///
/// Note: in a lazily built list, items built later (while scrolling)
/// also animate in. That is gentle by design (short rise, capped
/// delay); for very long or frequently rebuilt lists, pass
/// `reducedMotion: true` beyond the first screenful, or animate only
/// the initially visible items.
class StaggeredEntrance extends StatelessWidget {
  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.reducedMotion = false,
    this.baseDelay = Duration.zero,
    this.step = NovaMotion.cascadeStep,
    this.duration = NovaMotion.entrance,
    this.rise = NovaMotion.entranceRise,
  });

  /// Position of this element in its list or grid (0-based).
  final int index;
  final Widget child;
  final bool reducedMotion;

  /// Delay before the first element; later elements add [step] each.
  final Duration baseDelay;

  /// Delay added per position, capped by [NovaMotion.cascadeDelay].
  final Duration step;

  /// Length of each element's own fade/rise, excluding its delay.
  final Duration duration;

  /// How far below its resting place the child starts, in logical pixels.
  final double rise;

  @override
  Widget build(BuildContext context) {
    if (NovaMotion.isReduced(context, setting: reducedMotion)) return child;
    return FadeSlideIn(
      delay: NovaMotion.cascadeDelay(index, base: baseDelay, step: step),
      reducedMotion: reducedMotion,
      duration: duration,
      rise: rise,
      child: child,
    );
  }
}

/// Wraps [child] in a soft press response: it settles to 97% scale while
/// touched and eases back on release. No ripple, no bounce.
///
/// With reduced motion (in-app [reducedMotion] or the OS setting), or a
/// null [onTap], the child never scales. [semanticLabel], when given,
/// replaces the child's own semantics so screen readers announce one
/// clear button.
///
/// [pressedScale] and [duration] default to the design-system tokens and
/// are clamped ([NovaMotion.minPressScale]..1,
/// [NovaMotion.maxPressDuration]) so press feedback stays subtle.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.reducedMotion = false,
    this.semanticLabel,
    this.pressedScale = NovaMotion.pressScale,
    this.duration = NovaMotion.press,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool reducedMotion;
  final String? semanticLabel;

  /// Scale while touched (1 = no shrink).
  final double pressedScale;

  /// Length of the shrink/grow easing.
  final Duration duration;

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
    final bool reduced =
        NovaMotion.isReduced(context, setting: widget.reducedMotion);
    final bool shrink = _pressed && _enabled && !reduced;
    final double scale = NovaMotion._clampedDouble(
      widget.pressedScale,
      min: NovaMotion.minPressScale,
      max: 1,
      fallback: NovaMotion.pressScale,
    );

    Widget content = AnimatedScale(
      scale: shrink ? scale : 1,
      duration: reduced
          ? Duration.zero
          : NovaMotion._clampedDuration(
              widget.duration,
              NovaMotion.maxPressDuration,
            ),
      curve: NovaMotion.pressCurve,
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
/// short distance and settling from a barely-smaller scale
/// ([NovaMotion.routeScaleBegin]). Vertical movement only, so it is
/// direction-agnostic (RTL-safe). While covered by another page, this
/// page eases to [NovaMotion.coveredScale] for a sense of depth.
///
/// With [reducedMotion] the transition is instant in both directions.
/// The OS reduced-motion setting is also honoured visually; for a truly
/// zero-duration route under the OS setting, push with
/// [NovaRoutes.fadeScale], which can read the setting from context
/// before the route is created. Existing call sites should keep passing
/// `settings.reducedMotion` here as they already do.
Route<T> novaRoute<T>(
  Widget page, {
  bool reducedMotion = false,
  RouteSettings? settings,
  bool fullscreenDialog = false,
  bool opaque = true,
  bool barrierDismissible = false,
  Color? barrierColor,
  String? barrierLabel,
  bool maintainState = true,
}) {
  return _novaPageRoute<T>(
    page,
    reduced: reducedMotion,
    fadeOnly: false,
    settings: settings,
    fullscreenDialog: fullscreenDialog,
    opaque: opaque,
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor,
    barrierLabel: barrierLabel,
    maintainState: maintainState,
  );
}

/// Context-aware route builders: the recommended way to push pages.
///
/// Unlike [novaRoute], these read the OS reduced-motion setting from
/// [BuildContext] at push time, so the route duration itself (not just
/// its visuals) is zero when either the OS or the in-app [reducedMotion]
/// setting asks for calm:
///
/// ```dart
/// await Navigator.of(context).push(
///   NovaRoutes.fadeScale<void>(
///     context,
///     SettingsPage(settings: settings),
///     reducedMotion: settings.reducedMotion,
///   ),
/// );
/// ```
abstract final class NovaRoutes {
  /// Signature transition: fade + gentle rise + soft scale settle.
  /// Use for main navigation (home → experience, home → settings).
  static Route<T> fadeScale<T>(
    BuildContext context,
    Widget page, {
    bool reducedMotion = false,
    RouteSettings? settings,
    bool fullscreenDialog = false,
    bool opaque = true,
    bool barrierDismissible = false,
    Color? barrierColor,
    String? barrierLabel,
    bool maintainState = true,
  }) {
    return _novaPageRoute<T>(
      page,
      reduced: NovaMotion.isReduced(context, setting: reducedMotion),
      fadeOnly: false,
      settings: settings,
      fullscreenDialog: fullscreenDialog,
      opaque: opaque,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor,
      barrierLabel: barrierLabel,
      maintainState: maintainState,
    );
  }

  /// Quieter variant: fade only, no movement or scale. Use for
  /// secondary surfaces (about, help, small detail pages) or anywhere
  /// movement would distract from content already on screen.
  static Route<T> fade<T>(
    BuildContext context,
    Widget page, {
    bool reducedMotion = false,
    RouteSettings? settings,
    bool fullscreenDialog = false,
    bool opaque = true,
    bool barrierDismissible = false,
    Color? barrierColor,
    String? barrierLabel,
    bool maintainState = true,
  }) {
    return _novaPageRoute<T>(
      page,
      reduced: NovaMotion.isReduced(context, setting: reducedMotion),
      fadeOnly: true,
      settings: settings,
      fullscreenDialog: fullscreenDialog,
      opaque: opaque,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor,
      barrierLabel: barrierLabel,
      maintainState: maintainState,
    );
  }
}

/// [PageTransitionsBuilder] version of the signature transition, for
/// apps that prefer configuring `ThemeData.pageTransitionsTheme` once
/// instead of pushing [NovaRoutes] explicitly:
///
/// ```dart
/// pageTransitionsTheme: const PageTransitionsTheme(
///   builders: <TargetPlatform, PageTransitionsBuilder>{
///     TargetPlatform.android: NovaPageTransitionsBuilder(),
///     TargetPlatform.iOS: NovaPageTransitionsBuilder(),
///   },
/// ),
/// ```
///
/// The OS reduced-motion setting is honoured; pass [reducedMotion] when
/// building the theme to also honour the in-app setting. Note the route
/// duration then stays the framework default (the builder cannot change
/// it), so [NovaRoutes] remains the preferred path in this app, where
/// the in-app setting must make transitions fully instant.
class NovaPageTransitionsBuilder extends PageTransitionsBuilder {
  const NovaPageTransitionsBuilder({this.reducedMotion = false});

  /// In-app reduced-motion setting, captured when the theme is built.
  final bool reducedMotion;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (NovaMotion.isReduced(context, setting: reducedMotion)) return child;
    return _novaTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      fadeOnly: false,
      child: child,
    );
  }
}

Route<T> _novaPageRoute<T>(
  Widget page, {
  required bool reduced,
  required bool fadeOnly,
  RouteSettings? settings,
  bool fullscreenDialog = false,
  bool opaque = true,
  bool barrierDismissible = false,
  Color? barrierColor,
  String? barrierLabel,
  bool maintainState = true,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    fullscreenDialog: fullscreenDialog,
    opaque: opaque,
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor,
    barrierLabel: barrierLabel,
    maintainState: maintainState,
    pageBuilder: (BuildContext context, Animation<double> animation,
            Animation<double> secondaryAnimation) =>
        page,
    transitionDuration: reduced
        ? Duration.zero
        : (fadeOnly ? NovaMotion.fadeRoute : NovaMotion.route),
    reverseTransitionDuration: reduced
        ? Duration.zero
        : (fadeOnly ? NovaMotion.fadeRouteReverse : NovaMotion.routeReverse),
    transitionsBuilder: (BuildContext context, Animation<double> animation,
        Animation<double> secondaryAnimation, Widget child) {
      // Safety net for novaRoute(), which has no context at creation
      // time: if the OS asks for calm, show the page statically even
      // though the (invisible) transition clock still runs.
      if (reduced ||
          (MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
        return child;
      }
      return _novaTransition(
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        fadeOnly: fadeOnly,
        child: child,
      );
    },
  );
}

/// Shared transition visuals for [novaRoute], [NovaRoutes] and
/// [NovaPageTransitionsBuilder]. Opacity/Transform only; the page
/// itself is never rebuilt or repainted by the transition.
Widget _novaTransition({
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required bool fadeOnly,
  required Widget child,
}) {
  final Animation<double> curved = CurvedAnimation(
    parent: animation,
    curve: NovaMotion.enter,
    reverseCurve: NovaMotion.exit,
  );

  if (fadeOnly) {
    return FadeTransition(opacity: curved, child: child);
  }

  final Widget incoming = FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, NovaMotion.routeRiseFraction),
        end: Offset.zero,
      ).animate(curved),
      child: ScaleTransition(
        scale: Tween<double>(
          begin: NovaMotion.routeScaleBegin,
          end: 1,
        ).animate(curved),
        child: child,
      ),
    ),
  );

  // Depth cue while another page covers this one. Transform only, and
  // invisible anyway once the covering page is opaque.
  return ScaleTransition(
    scale: Tween<double>(
      begin: 1,
      end: NovaMotion.coveredScale,
    ).animate(
      CurvedAnimation(
        parent: secondaryAnimation,
        curve: NovaMotion.standard,
        reverseCurve: NovaMotion.standard,
      ),
    ),
    child: incoming,
  );
}
