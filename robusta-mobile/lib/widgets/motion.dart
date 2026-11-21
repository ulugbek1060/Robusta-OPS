import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_backdrop.dart';

/// Shared timing so every animation in the app moves with the same feel.
abstract final class Motion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 480);

  static const curve = Curves.easeOutCubic;
  static const emphasized = Curves.easeOutQuint;

  /// Delay for the [index]-th item of a staggered list. Capped so long lists
  /// do not keep the user waiting for the items further down.
  static Duration stagger(int index, {int stepMs = 55, int maxSteps = 8}) =>
      Duration(milliseconds: stepMs * index.clamp(0, maxSteps));
}

/// Fades its child in while sliding it up into place, once, when first built.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = Motion.slow,
    this.offset = const Offset(0, 24),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  /// Where the child starts, in logical pixels, relative to its resting place.
  final Offset offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  // The delay is part of the animation (a flat start), not a timer, so it
  // runs on frames like the rest of it and can never fire after dispose.
  late final int _delayMs = widget.delay.inMilliseconds;
  late final int _totalMs = _delayMs + widget.duration.inMilliseconds;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _totalMs),
  )..forward();
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(
      _totalMs == 0 ? 0 : _delayMs / _totalMs,
      1,
      curve: Motion.emphasized,
    ),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (_, child) {
      final v = _t.value;
      return Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: widget.offset * (1 - v),
          child: child,
        ),
      );
    },
  );
}

/// Shrinks a touch while pressed and springs back on release, so cards and
/// buttons answer the finger. Taps on buttons inside still reach them.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.96,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      // A drag (scrolling the list) should not leave the card pressed.
      onTapCancel: () => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: _down ? Motion.fast : Motion.medium,
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    ),
  );
}

/// Cross-fades between loading, error and content states instead of cutting.
class StateSwitcher extends StatelessWidget {
  const StateSwitcher({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.medium,
    switchInCurve: Motion.curve,
    switchOutCurve: Curves.easeIn,
    transitionBuilder: (child, a) => FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(begin: 0.98, end: 1.0).animate(a),
        child: child,
      ),
    ),
    child: child,
  );
}

/// Android page transition: the new page fades in while gliding a short way
/// from the right; the page underneath drifts left and dims slightly.
class SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 380);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final inT = CurvedAnimation(
      parent: animation,
      curve: Motion.emphasized,
      reverseCurve: Curves.easeInCubic,
    );
    final outT = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Motion.curve,
    );
    return SlideTransition(
      position: Tween(
        begin: Offset.zero,
        end: const Offset(-0.08, 0),
      ).animate(outT),
      child: FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.85).animate(outT),
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0.12, 0),
            end: Offset.zero,
          ).animate(inT),
          child: FadeTransition(opacity: inT, child: child),
        ),
      ),
    );
  }
}

/// App-wide page transitions: the smooth glide on Android, the native
/// swipe-back transition on iOS. Each page sits on [AppBackdrop].
const appPageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: BackdropPageTransitionsBuilder(
      SmoothPageTransitionsBuilder(),
    ),
    TargetPlatform.iOS: BackdropPageTransitionsBuilder(
      CupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.macOS: BackdropPageTransitionsBuilder(
      CupertinoPageTransitionsBuilder(),
    ),
  },
);
