import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import 'splash_logo_painter.dart';

/// The launch screen: the Robusta logo assembles itself on white (see
/// [SplashLogoPainter] for the beats), then [onFinished] is called.
///
/// It plays once, so the app — and its tests — always settle. With "reduce
/// motion" on, the finished logo is held for [reducedMotionHold] instead.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onFinished}) : animate = true;

  /// The last frame, held still: shown while a sign-out reboots the app, so
  /// it reads as the same screen.
  const SplashScreen.still({super.key}) : onFinished = null, animate = false;

  final VoidCallback? onFinished;
  final bool animate;

  static const duration = Duration(milliseconds: 3200);
  static const reducedMotionHold = Duration(milliseconds: 900);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SplashScreen.duration,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MediaQuery is first readable here, not in initState.
    if (_started) return;
    _started = true;

    if (!widget.animate) {
      _controller.value = 1;
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      Future.delayed(SplashScreen.reducedMotionHold, _finish);
    } else {
      _controller.forward().whenComplete(_finish);
    }
  }

  void _finish() {
    if (mounted) widget.onFinished?.call();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: AppColors.isDark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: AppColors.cream,
      body: Semantics(
        label: 'Robusta',
        image: true,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, _) => CustomPaint(
            painter: SplashGlowPainter(_controller.value),
            child: Center(
              child: SizedBox.square(
                dimension: AppSize.splashLogo,
                child: CustomPaint(
                  painter: SplashLogoPainter(_controller.value),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
