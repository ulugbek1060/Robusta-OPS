import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../core/app_icons.dart';
import 'onboarding_video.dart';

/// Three slides, each with its own illustration drawn in code that plays
/// out when the slide comes into view:
///
/// 1. a coffee branch grows, its cherries ripen from green to red, and
///    beans drop from them into a roasting sack;
/// 2. a phone sketches in, an order is tapped and confirmed, the queue
///    beside it walks away, and a cup appears at the end of a dotted path;
/// 3. a loyalty card flips in and twelve beans stamp into it one by one,
///    until a free cup pops out in a burst of confetti.
///
/// The words rise in one by one, the backdrop changes colour as you swipe,
/// and illustration and text move at different speeds for depth. Every
/// animation plays once, so the screen always settles.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  /// The slide count; the words come from [S.onboardingSlides].
  static const _slideCount = 3;

  /// A wash of colour behind each slide, blended while swiping.
  static List<Color> get _tints => AppColors.isDark
      ? const [
          Color(0xFF1A2114), // leaf
          Color(0xFF221D16), // crema
          Color(0xFF1B2416), // sage
        ]
      : const [
          Color(0xFFEFF4E6), // leaf
          Color(0xFFF4EFE6), // crema
          Color(0xFFE8F0E0), // sage
        ];

  final _pages = PageController();
  int _index = 0;

  bool get _last => _index == _slideCount - 1;

  /// The pager's position as a fraction (1.5 is halfway to the third).
  double get _page => _pages.hasClients && _pages.position.hasContentDimensions
      ? (_pages.page ?? _index.toDouble())
      : _index.toDouble();

  void _next() {
    if (_last) return ref.read(onboardedProvider.notifier).complete();
    _pages.nextPage(
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = context.s.onboardingSlides;
    return Scaffold(
      body: AnimatedBuilder(
        animation: _pages,
        builder: (context, _) {
          final page = _page;
          final i = page.floor().clamp(0, _slideCount - 1);
          final j = (i + 1).clamp(0, _slideCount - 1);
          final tint = Color.lerp(_tints[i], _tints[j], page - i)!;
          return Stack(
            children: [
              // The backdrop: a tint, the looping video seen through a wash of
              // the same tint (so the words stay easy to read, in dark mode
              // too), and two soft discs that drift with the swipe.
              Positioned.fill(child: ColoredBox(color: tint)),
              const Positioned.fill(child: OnboardingVideo()),
              Positioned.fill(
                child: ColoredBox(
                  color: tint.withValues(alpha: AppColors.isDark ? 0.8 : 0.55),
                ),
              ),
              Positioned(
                top: -140 - page * 30,
                right: -120 + page * 70,
                child: _Blob(
                  size: 380,
                  color: AppColors.surface.withValues(alpha: 0.7),
                ),
              ),
              Positioned(
                bottom: -160 + page * 25,
                left: -130 - page * 50,
                child: _Blob(
                  size: 360,
                  color: AppColors.green.withValues(alpha: 0.06),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    _TopBar(
                      showSkip: !_last,
                      onSkip: ref.read(onboardedProvider.notifier).complete,
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _pages,
                        itemCount: _slideCount,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (_, i) => _Slide(
                          index: i,
                          active: i == _index,
                          // How far this slide is from the centre (-1..1).
                          offset: (page - i).clamp(-1.0, 1.0),
                          title: slides[i].$1,
                          body: slides[i].$2,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.x6l,
                        0,
                        AppSpace.x6l,
                        AppSpace.x6l,
                      ),
                      child: Row(
                        children: [
                          _Indicator(count: _slideCount, page: page),
                          const SizedBox(width: AppSpace.x2l),
                          // Right-aligned, and allowed to shrink when the
                          // label is long in a language.
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: _NextButton(last: _last, onTap: _next),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.showSkip, required this.onSkip});

  final bool showSkip;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.x5l,
      AppSpace.lg,
      AppSpace.x2l,
      0,
    ),
    child: Row(
      children: [
        FadeSlideIn(
          offset: const Offset(-16, 0),
          child: Row(
            children: [
              BrandLogo.badge(size: 34),
              const SizedBox(width: AppSpace.md),
              Text(
                'Robusta',
                style: display(AppFont.h3, color: AppColors.green),
              ),
            ],
          ),
        ),
        const Spacer(),
        AnimatedOpacity(
          duration: Motion.medium,
          opacity: showSkip ? 1 : 0,
          child: IgnorePointer(
            ignoring: !showSkip,
            child: TextButton(
              onPressed: onSkip,
              style: TextButton.styleFrom(foregroundColor: AppColors.muted),
              child: Text(
                context.s.skip,
                style: const TextStyle(fontSize: AppFont.bodyLg),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Dots where the current one stretches into a pill, following the swipe
/// continuously rather than jumping.
class _Indicator extends StatelessWidget {
  const _Indicator({required this.count, required this.page});

  final int count;
  final double page;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < count; i++)
        Builder(
          builder: (_) {
            final near = (1 - (page - i).abs()).clamp(0.0, 1.0);
            return Container(
              margin: const EdgeInsets.only(right: AppSpace.sm),
              width: lerpDouble(9, 34, near),
              height: 9,
              decoration: BoxDecoration(
                color: Color.lerp(AppColors.line, AppColors.green, near),
                borderRadius: BorderRadius.circular(9),
              ),
            );
          },
        ),
    ],
  );
}

/// "Next →" that widens into "Get started" on the last slide.
class _NextButton extends StatelessWidget {
  const _NextButton({required this.last, required this.onTap});

  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.95,
    onTap: onTap,
    child: Container(
      height: 58,
      padding: const EdgeInsets.only(left: AppSpace.x5l, right: AppSpace.sm),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: AppColors.green.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: AnimatedSize(
              duration: Motion.medium,
              curve: Curves.easeOutBack,
              child: AnimatedSwitcher(
                duration: Motion.medium,
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.4),
                      end: Offset.zero,
                    ).animate(a),
                    child: c,
                  ),
                ),
                child: Text(
                  last ? context.s.getStarted : context.s.next,
                  key: ValueKey(last),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sans(
                    fontSize: AppFont.titleMd,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.xl),
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: AnimatedRotation(
              turns: last ? -0.125 : 0,
              duration: Motion.medium,
              curve: Curves.easeOutBack,
              child: Icon(AppIcons.next, color: AppColors.green),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One slide: the illustration, then the title rising word by word and the
/// body fading up. It replays each time the slide becomes the current one.
class _Slide extends StatefulWidget {
  const _Slide({
    required this.index,
    required this.active,
    required this.offset,
    required this.title,
    required this.body,
  });

  final int index;
  final bool active;
  final double offset;
  final String title;
  final String body;

  @override
  State<_Slide> createState() => _SlideState();
}

class _SlideState extends State<_Slide> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.forward();
  }

  @override
  void didUpdateWidget(_Slide old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.title.split(' ');
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        final painter = switch (widget.index) {
          0 => _HarvestPainter(t),
          1 => _OrderAheadPainter(t),
          _ => _LoyaltyPainter(t),
        };
        final body = _phase(t, 0.4, 0.65);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.x6l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Parallax: the picture lags the swipe, the words lead it.
              Expanded(
                child: Transform.translate(
                  offset: Offset(widget.offset * 90, 0),
                  child: Opacity(
                    opacity: (1 - widget.offset.abs() * 0.6).clamp(0.0, 1.0),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: CustomPaint(painter: painter),
                      ),
                    ),
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(widget.offset * -40, 0),
                // Read out as one heading, not word by word.
                child: Semantics(
                  container: true,
                  label: widget.title,
                  header: true,
                  child: ExcludeSemantics(
                    child: Wrap(
                      children: [
                        for (var i = 0; i < words.length; i++)
                          _word(t, i, words),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              Transform.translate(
                offset: Offset(widget.offset * -20, 16 * (1 - body)),
                child: Opacity(
                  opacity: body,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Text(
                      widget.body,
                      style: TextStyle(
                        fontSize: AppFont.titleMd,
                        height: 1.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.x8l),
            ],
          ),
        );
      },
    );
  }

  Widget _word(double t, int i, List<String> words) {
    final start = 0.18 + i * 0.05;
    final p = _phase(t, start, start + 0.22, Curves.easeOutBack);
    return Opacity(
      opacity: p.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 24 * (1 - p)),
        child: Text(
          '${words[i]}${i == words.length - 1 ? '' : ' '}',
          style: display(AppFont.hero, color: AppColors.forest, height: 1.1),
        ),
      ),
    );
  }
}

// ---- Drawing helpers ---------------------------------------------------------

/// Progress of [t] through the window [from]..[to], eased.
double _phase(
  double t,
  double from,
  double to, [
  Curve curve = Curves.easeOutCubic,
]) => curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

/// Draws the first [p] (0..1) of [path]'s length, as if by hand.
void _trace(Canvas canvas, Path path, double p, Paint paint) {
  if (p <= 0) return;
  for (final m in path.computeMetrics()) {
    canvas.drawPath(m.extractPath(0, m.length * p), paint);
  }
}

Paint _stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..strokeWidth = width
  ..color = color;

/// The pale disc each illustration sits on, swelling in with a bounce.
void _paintDisc(Canvas canvas, Size size, double t) {
  final p = _phase(t, 0, 0.25, Curves.elasticOut);
  if (p <= 0) return;
  final c = size.center(Offset.zero);
  final r = size.shortestSide * 0.42 * p;
  canvas.drawCircle(c, r, Paint()..color = AppColors.surface);
  canvas.drawCircle(
    c,
    r * 0.86,
    Paint()..color = AppColors.sage.withValues(alpha: 0.8),
  );
}

/// A coffee bean, [s] across, centred on the origin.
void _paintBean(Canvas canvas, double s) {
  final body = Rect.fromCenter(center: Offset.zero, width: s * 1.5, height: s);
  canvas.drawOval(
    body,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.4, -0.5),
        colors: [Color(0xFFB5895E), Color(0xFF6E4A2C)],
      ).createShader(body),
  );
  canvas.drawPath(
    Path()
      ..moveTo(-s * 0.62, 0)
      ..cubicTo(-s * 0.2, -s * 0.28, s * 0.2, s * 0.28, s * 0.62, 0),
    _stroke(const Color(0xFF4A2F1A), s * 0.12),
  );
}

/// A leaf of length [len] pointing along +x from the origin.
void _paintLeaf(Canvas canvas, double len, Color color) {
  final leaf = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(len * 0.5, -len * 0.38, len, 0)
    ..quadraticBezierTo(len * 0.5, len * 0.38, 0, 0);
  canvas.drawPath(leaf, Paint()..color = color);
  canvas.drawLine(
    Offset(len * 0.1, 0),
    Offset(len * 0.85, 0),
    _stroke(Colors.white.withValues(alpha: 0.45), len * 0.04),
  );
}

void _paintText(Canvas canvas, String text, Offset centre, TextStyle style) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
}

const _coffeeLight = Color(0xFFC08A5B);
const _coffeeDark = Color(0xFF5E3C22);
const _cherryGreen = Color(0xFF9DBB5E);
const _cherryRed = Color(0xFFC0392B);
const _branch = Color(0xFF7A5536);
const _burlap = Color(0xFFD9BC8C);
const _gold = Color(0xFFE6B655);

// ---- 1: harvest ----------------------------------------------------------------

/// A branch grows across the disc; leaves unfurl; cherries pop on and ripen
/// from green to red; beans drop from them into a roasting sack, which
/// gives off a little heat.
class _HarvestPainter extends CustomPainter {
  _HarvestPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    _paintDisc(canvas, size, t);
    final s = size.shortestSide;
    final o = Offset((size.width - s) / 2, (size.height - s) / 2);
    Offset at(double x, double y) => o + Offset(x * s, y * s);

    // The branch, from lower left up to the right.
    final a = at(0.14, 0.6);
    final b1 = at(0.32, 0.38);
    final b2 = at(0.58, 0.3);
    final b3 = at(0.86, 0.24);
    final branch = Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(b1.dx, b1.dy, b2.dx, b2.dy, b3.dx, b3.dy);
    _trace(
      canvas,
      branch,
      _phase(t, 0.08, 0.4, Curves.easeInOut),
      _stroke(_branch, s * 0.022),
    );
    final m = branch.computeMetrics().first;

    // Leaves along it, alternating sides.
    for (var i = 0; i < 6; i++) {
      final along = 0.12 + i * 0.15;
      final p = _phase(t, 0.2 + i * 0.05, 0.42 + i * 0.05, Curves.easeOutBack);
      if (p <= 0) continue;
      final tan = m.getTangentForOffset(m.length * along)!;
      canvas.save();
      canvas.translate(tan.position.dx, tan.position.dy);
      canvas.rotate(-tan.angle + (i.isEven ? -1.0 : 1.0) * 1.0);
      canvas.scale(p);
      _paintLeaf(
        canvas,
        s * 0.13,
        i.isEven ? AppColors.green : const Color(0xFF7FA052),
      );
      canvas.restore();
    }

    // Three clusters of cherries, ripening.
    final ripe = _phase(t, 0.5, 0.8);
    const clusters = [0.3, 0.55, 0.8];
    final cherryCentres = <Offset>[];
    for (var k = 0; k < clusters.length; k++) {
      final tan = m.getTangentForOffset(m.length * clusters[k])!;
      for (var j = 0; j < 3; j++) {
        final start = 0.36 + k * 0.05 + j * 0.02;
        final p = _phase(t, start, start + 0.14, Curves.easeOutBack);
        if (p <= 0) continue;
        final pos =
            tan.position +
            Offset((j - 1) * s * 0.035, s * (0.04 + (j == 1 ? 0.02 : 0)));
        if (j == 1) cherryCentres.add(pos);
        final rad = s * 0.028 * p;
        final colour = Color.lerp(
          _cherryGreen,
          _cherryRed,
          _phase(ripe, k * 0.15, 0.7 + k * 0.15),
        )!;
        canvas.drawCircle(pos, rad, Paint()..color = colour);
        canvas.drawCircle(
          pos + Offset(-rad * 0.35, -rad * 0.35),
          rad * 0.28,
          Paint()..color = Colors.white.withValues(alpha: 0.55),
        );
      }
    }

    // The sack, lower right.
    final sackP = _phase(t, 0.45, 0.62, Curves.easeOutBack);
    final sackC = at(0.66, 0.7);
    if (sackP > 0) {
      canvas.save();
      canvas.translate(sackC.dx, sackC.dy);
      canvas.scale(sackP);
      final w = s * 0.24;
      final h = s * 0.2;
      final sack = Path()
        ..moveTo(-w * 0.42, -h * 0.45)
        ..quadraticBezierTo(-w * 0.62, h * 0.5, -w * 0.3, h * 0.55)
        ..lineTo(w * 0.3, h * 0.55)
        ..quadraticBezierTo(w * 0.62, h * 0.5, w * 0.42, -h * 0.45)
        ..quadraticBezierTo(0, -h * 0.3, -w * 0.42, -h * 0.45)
        ..close();
      canvas.drawPath(sack, Paint()..color = _burlap);
      canvas.drawPath(sack, _stroke(const Color(0xFFB89766), s * 0.006));
      // Beans heaped in the open mouth.
      for (var i = 0; i < 4; i++) {
        canvas.save();
        canvas.translate((i - 1.5) * w * 0.17, -h * 0.4 - (i.isOdd ? 3 : 0));
        canvas.rotate(i * 0.7);
        _paintBean(canvas, s * 0.04);
        canvas.restore();
      }
      _paintText(
        canvas,
        'ROAST',
        Offset(0, h * 0.12),
        sans(
          fontSize: s * 0.035,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF8A6A3E),
        ),
      );
      canvas.restore();
    }

    // Beans dropping from the cherries into the sack.
    for (var i = 0; i < cherryCentres.length; i++) {
      final start = 0.66 + i * 0.07;
      if (t < start) continue;
      final fall = _phase(t, start, start + 0.2, Curves.bounceOut);
      final across = _phase(t, start, start + 0.2);
      final from = cherryCentres[i];
      final to = sackC + Offset((i - 1) * s * 0.04, -s * 0.11);
      final pos = Offset(
        lerpDouble(from.dx, to.dx, across)!,
        lerpDouble(from.dy, to.dy, fall)!,
      );
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(fall * math.pi * 3);
      _paintBean(canvas, s * 0.045);
      canvas.restore();
    }

    // Heat rising from the sack once the beans are in.
    final heat = _phase(t, 0.82, 1.0);
    if (heat > 0) {
      for (var i = 0; i < 3; i++) {
        final x = sackC.dx + (i - 1) * s * 0.06;
        final y = sackC.dy - s * 0.17;
        final wave = Path()..moveTo(x, y);
        for (var k = 1; k <= 6; k++) {
          wave.lineTo(x + math.sin(k * 1.4 + i) * s * 0.012, y - k * s * 0.016);
        }
        _trace(
          canvas,
          wave,
          heat,
          _stroke(const Color(0xFFE0A15E).withValues(alpha: 0.8), s * 0.009),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HarvestPainter old) => old.t != t;
}

// ---- 2: order ahead ------------------------------------------------------------

/// A phone sketches in and fills with an order; the button is tapped and a
/// check pops; the queue beside it walks off; a dotted path runs to a cup
/// waiting on the counter.
class _OrderAheadPainter extends CustomPainter {
  _OrderAheadPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    _paintDisc(canvas, size, t);
    final s = size.shortestSide;
    final o = Offset((size.width - s) / 2, (size.height - s) / 2);
    Offset at(double x, double y) => o + Offset(x * s, y * s);

    // The queue: three people on the left who walk off to the left.
    final leave = _phase(t, 0.6, 0.88, Curves.easeInCubic);
    for (var i = 0; i < 3; i++) {
      final appear = _phase(
        t,
        0.08 + i * 0.04,
        0.25 + i * 0.04,
        Curves.easeOutBack,
      );
      if (appear <= 0) continue;
      final fade = 1 - _phase(leave, i * 0.15, 0.7 + i * 0.1);
      if (fade <= 0) continue;
      final base =
          at(0.1 + i * 0.075, 0.66) -
          Offset(leave * s * 0.25 * (1 + i * 0.3), 0);
      final bob = leave > 0
          ? math.sin(leave * math.pi * 6 + i) * s * 0.006
          : 0.0;
      final col = AppColors.muted.withValues(alpha: 0.75 * fade);
      canvas.save();
      canvas.translate(base.dx, base.dy + bob);
      canvas.scale(appear);
      canvas.drawCircle(Offset(0, -s * 0.11), s * 0.028, Paint()..color = col);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(0, -s * 0.035),
            width: s * 0.06,
            height: s * 0.1,
          ),
          Radius.circular(s * 0.03),
        ),
        Paint()..color = col,
      );
      canvas.restore();
    }

    // The phone.
    final phone = RRect.fromRectAndRadius(
      Rect.fromCenter(center: at(0.5, 0.5), width: s * 0.36, height: s * 0.62),
      Radius.circular(s * 0.06),
    );
    final draw = _phase(t, 0.05, 0.3, Curves.easeInOut);
    if (draw > 0) {
      canvas.drawRRect(
        phone,
        Paint()
          ..color = AppColors.surface.withValues(alpha: _phase(t, 0.15, 0.3)),
      );
      _trace(
        canvas,
        Path()..addRRect(phone),
        draw,
        _stroke(AppColors.forest, s * 0.014),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(phone.center.dx, phone.top + s * 0.035),
            width: s * 0.09,
            height: s * 0.018,
          ),
          Radius.circular(s * 0.01),
        ),
        Paint()..color = AppColors.forest.withValues(alpha: draw),
      );
    }

    // Three order lines sliding in on the screen.
    for (var i = 0; i < 3; i++) {
      final p = _phase(t, 0.28 + i * 0.05, 0.42 + i * 0.05, Curves.easeOutBack);
      if (p <= 0) continue;
      final a = p.clamp(0.0, 1.0);
      final y = phone.top + s * (0.11 + i * 0.09);
      final dx = (1 - p) * s * 0.2;
      final row = Rect.fromLTWH(
        phone.left + s * 0.035 + dx,
        y,
        s * 0.29,
        s * 0.065,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(row, Radius.circular(s * 0.02)),
        Paint()..color = AppColors.card.withValues(alpha: a),
      );
      canvas.drawCircle(
        Offset(row.left + s * 0.033, row.center.dy),
        s * 0.02,
        Paint()
          ..color = (i == 1 ? _coffeeLight : _coffeeDark).withValues(alpha: a),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            row.left + s * 0.065,
            row.center.dy - s * 0.008,
            s * 0.14 - i * s * 0.02,
            s * 0.016,
          ),
          Radius.circular(s * 0.008),
        ),
        Paint()..color = AppColors.line.withValues(alpha: a),
      );
    }

    // The order button, pressed, with a ripple.
    final btnP = _phase(t, 0.42, 0.52, Curves.easeOutBack);
    final btn = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(phone.center.dx, phone.bottom - s * 0.08),
        width: s * 0.26 * btnP,
        height: s * 0.07,
      ),
      Radius.circular(s * 0.035),
    );
    final press = _phase(t, 0.54, 0.58) * (1 - _phase(t, 0.58, 0.64));
    if (btnP > 0) {
      canvas.save();
      canvas.translate(btn.center.dx, btn.center.dy);
      canvas.scale(1 - press * 0.08);
      canvas.translate(-btn.center.dx, -btn.center.dy);
      canvas.drawRRect(btn, Paint()..color = AppColors.green);
      canvas.restore();
    }
    final ripple = _phase(t, 0.56, 0.72, Curves.easeOut);
    if (ripple > 0 && ripple < 1) {
      canvas.drawCircle(
        btn.center,
        s * 0.18 * ripple,
        Paint()..color = AppColors.green.withValues(alpha: 0.25 * (1 - ripple)),
      );
    }

    // A check that pops over the screen.
    final ok = _phase(t, 0.62, 0.76, Curves.easeOutBack);
    if (ok > 0) {
      final c = Offset(phone.center.dx, phone.top + s * 0.39);
      canvas.drawCircle(c, s * 0.075 * ok, Paint()..color = AppColors.green);
      final tick = Path()
        ..moveTo(c.dx - s * 0.032, c.dy)
        ..lineTo(c.dx - s * 0.008, c.dy + s * 0.024)
        ..lineTo(c.dx + s * 0.036, c.dy - s * 0.022);
      _trace(
        canvas,
        tick,
        _phase(t, 0.68, 0.8),
        _stroke(Colors.white, s * 0.016),
      );
    }

    // A dotted path from the phone to the cup on the right.
    final cupAt = at(0.84, 0.72);
    final bend = at(0.84, 0.46);
    final path = Path()
      ..moveTo(phone.right + s * 0.01, phone.center.dy + s * 0.02)
      ..quadraticBezierTo(bend.dx, bend.dy, cupAt.dx, cupAt.dy - s * 0.1);
    final run = _phase(t, 0.72, 0.88, Curves.easeInOut);
    if (run > 0) {
      final m = path.computeMetrics().first;
      for (var d = 0.0; d < m.length * run; d += s * 0.03) {
        canvas.drawCircle(
          m.getTangentForOffset(d)!.position,
          s * 0.006,
          Paint()..color = AppColors.green,
        );
      }
    }

    // The cup waiting at the end, with steam.
    final cupP = _phase(t, 0.84, 0.98, Curves.easeOutBack);
    if (cupP > 0) {
      canvas.save();
      canvas.translate(cupAt.dx, cupAt.dy);
      canvas.scale(cupP);
      final w = s * 0.12;
      final h = s * 0.1;
      final body = Path()
        ..moveTo(-w / 2, -h / 2)
        ..lineTo(w / 2, -h / 2)
        ..lineTo(w * 0.36, h / 2)
        ..lineTo(-w * 0.36, h / 2)
        ..close();
      canvas.drawPath(body, Paint()..color = Colors.white);
      canvas.drawRect(
        Rect.fromLTWH(-w * 0.42, -h * 0.1, w * 0.84, h * 0.3),
        Paint()..color = AppColors.green,
      );
      canvas.drawPath(body, _stroke(AppColors.forest, s * 0.01));
      canvas.drawLine(
        Offset(-w * 0.58, -h / 2),
        Offset(w * 0.58, -h / 2),
        _stroke(AppColors.forest, s * 0.014),
      );
      for (var i = 0; i < 2; i++) {
        final x = (i - 0.5) * w * 0.4;
        final steam = Path()
          ..moveTo(x, -h * 0.7)
          ..quadraticBezierTo(x + w * 0.15, -h, x, -h * 1.3);
        _trace(
          canvas,
          steam,
          _phase(t, 0.9, 1.0),
          _stroke(AppColors.muted.withValues(alpha: 0.6), s * 0.008),
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_OrderAheadPainter old) => old.t != t;
}

// ---- 3: loyalty card -------------------------------------------------------

/// A green card flips in, twelve slots appear and beans stamp into them one
/// by one with a running count; then a free cup pops off the corner in a
/// burst of confetti.
class _LoyaltyPainter extends CustomPainter {
  _LoyaltyPainter(this.t);

  final double t;

  static const _cols = 4;
  static const _rows = 3;

  @override
  void paint(Canvas canvas, Size size) {
    _paintDisc(canvas, size, t);
    final s = size.shortestSide;
    final c = size.center(Offset.zero);

    // The card flips in around its vertical axis, settling at a slight tilt.
    final flip = _phase(t, 0.06, 0.3, Curves.easeOutBack);
    if (flip <= 0) return;
    final card = Rect.fromCenter(center: c, width: s * 0.74, height: s * 0.48);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.06 * (1 - _phase(t, 0.3, 0.5)) - 0.04);
    canvas.scale(flip.clamp(0.0, 1.1), 1);
    canvas.translate(-c.dx, -c.dy);

    final rr = RRect.fromRectAndRadius(card, Radius.circular(s * 0.05));
    canvas.drawRRect(
      rr.shift(Offset(0, s * 0.025)),
      Paint()
        ..color = AppColors.green.withValues(alpha: 0.3)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.03),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6B8B44), AppColors.green, Color(0xFF3F5726)],
        ).createShader(card),
    );
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawCircle(
      card.topRight,
      s * 0.3,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
    canvas.restore();

    _paintText(
      canvas,
      'ROBUSTA',
      Offset(card.left + s * 0.12, card.top + s * 0.06),
      sans(
        fontSize: s * 0.04,
        fontWeight: FontWeight.w800,
        letterSpacing: 2,
        color: Colors.white,
      ),
    );
    _paintText(
      canvas,
      '$_stamped/12',
      Offset(card.right - s * 0.08, card.top + s * 0.06),
      sans(
        fontSize: s * 0.04,
        fontWeight: FontWeight.w800,
        color: Colors.white.withValues(alpha: 0.85),
      ),
    );

    // The slots, then a bean stamped into each.
    final gridTop = card.top + s * 0.13;
    final cell = s * 0.13;
    final gridLeft = card.center.dx - cell * _cols / 2;
    for (var i = 0; i < _cols * _rows; i++) {
      final at = Offset(
        gridLeft + cell * (i % _cols) + cell / 2,
        gridTop + cell * (i ~/ _cols) + cell / 2 - s * 0.005,
      );
      final slot = _phase(t, 0.24 + i * 0.012, 0.34 + i * 0.012);
      if (slot <= 0) continue;
      canvas.drawCircle(
        at,
        s * 0.045 * slot,
        _stroke(Colors.white.withValues(alpha: 0.4), s * 0.006),
      );
      final p = _stamp(i);
      if (p <= 0) continue;
      // Stamped: lands from larger with a bounce, leaving a fading ring.
      final ring = _phase(p, 0.5, 1);
      if (ring > 0 && ring < 1) {
        canvas.drawCircle(
          at,
          s * (0.045 + 0.03 * ring),
          _stroke(Colors.white.withValues(alpha: 0.5 * (1 - ring)), s * 0.006),
        );
      }
      canvas.drawCircle(
        at,
        s * 0.045,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.95 * _phase(p, 0.3, 0.6)),
      );
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(lerpDouble(1.9, 1, Curves.bounceOut.transform(p))!);
      canvas.rotate(-0.5 + i * 0.3);
      canvas.saveLayer(
        null,
        Paint()..color = Colors.white.withValues(alpha: p.clamp(0.0, 1.0)),
      );
      _paintBean(canvas, s * 0.05);
      canvas.restore();
      canvas.restore();
    }
    canvas.restore();

    _freeCup(canvas, card, s);
  }

  /// Progress of the stamp for slot [i] (0 before, 1 landed).
  double _stamp(int i) {
    final start = 0.36 + i * 0.033;
    return _phase(t, start, start + 0.08, Curves.linear);
  }

  int get _stamped {
    var n = 0;
    for (var i = 0; i < _cols * _rows; i++) {
      if (_stamp(i) >= 0.6) n++;
    }
    return n;
  }

  /// The reward: a cup badge popping off the card's corner with confetti.
  void _freeCup(Canvas canvas, Rect card, double s) {
    final p = _phase(t, 0.8, 0.94, Curves.elasticOut);
    if (p <= 0) return;
    final c = card.topRight + Offset(-s * 0.02, -s * 0.02);

    // Confetti: bits flung out in a ring, then falling and fading.
    final burst = _phase(t, 0.8, 1.0, Curves.easeOut);
    final colors = [_cherryRed, AppColors.green, _gold, _coffeeLight];
    for (var i = 0; i < 14; i++) {
      final a = i * 2 * math.pi / 14 + 0.2;
      final dist = s * 0.2 * burst * (0.7 + (i % 3) * 0.2);
      final pos =
          c +
          Offset(
            math.cos(a) * dist,
            math.sin(a) * dist + burst * burst * s * 0.08,
          );
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(burst * 6 + i);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: s * 0.022,
          height: s * 0.012,
        ),
        Paint()
          ..color = colors[i % colors.length].withValues(
            alpha: 1 - _phase(t, 0.9, 1.0),
          ),
      );
      canvas.restore();
    }

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(p);
    canvas.rotate(0.2 * (1 - p));
    canvas.drawCircle(
      Offset(0, s * 0.01),
      s * 0.095,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.12)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.02),
    );
    canvas.drawCircle(Offset.zero, s * 0.095, Paint()..color = Colors.white);
    canvas.drawCircle(Offset.zero, s * 0.095, _stroke(_gold, s * 0.01));
    final w = s * 0.08;
    final h = s * 0.06;
    final cup = Path()
      ..moveTo(-w / 2, -h * 0.45)
      ..lineTo(w / 2, -h * 0.45)
      ..quadraticBezierTo(w / 2, h * 0.55, 0, h * 0.55)
      ..quadraticBezierTo(-w / 2, h * 0.55, -w / 2, -h * 0.45)
      ..close();
    canvas.drawPath(cup, Paint()..color = _coffeeDark);
    canvas.drawPath(
      Path()
        ..moveTo(w / 2, -h * 0.25)
        ..quadraticBezierTo(w * 0.85, -h * 0.1, w * 0.4, h * 0.2),
      _stroke(_coffeeDark, s * 0.012),
    );
    _paintText(
      canvas,
      'FREE',
      Offset(0, h * 1.05),
      sans(
        fontSize: s * 0.026,
        fontWeight: FontWeight.w800,
        color: AppColors.green,
      ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LoyaltyPainter old) => old.t != t;
}
