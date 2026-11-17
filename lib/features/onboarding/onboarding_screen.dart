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

/// Three slides, each with a photograph that rises in and slowly zooms out
/// when the slide comes into view: a coffee harvest, an order waiting on the
/// counter, and a loyalty card beside a cappuccino.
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
                        child: _Photo(
                          asset: _photos[widget.index],
                          t: t,
                          drift: widget.offset,
                        ),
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

// ---- Photo ----------------------------------------------------------------------

/// One photograph per slide, in the order of [S.onboardingSlides].
const _photos = [
  'assets/images/onboarding/harvest.jpg',
  'assets/images/onboarding/order.jpg',
  'assets/images/onboarding/loyalty.jpg',
];

/// Progress of [t] through the window [from]..[to], eased.
double _phase(
  double t,
  double from,
  double to, [
  Curve curve = Curves.easeOutCubic,
]) => curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

/// The slide's photograph in a rounded frame. It rises and settles in as the
/// slide arrives, while the picture inside slowly zooms out (a Ken Burns
/// move) and drifts against the swipe for a little depth.
class _Photo extends StatelessWidget {
  const _Photo({required this.asset, required this.t, required this.drift});

  final String asset;

  /// The slide's entrance progress, 0..1.
  final double t;

  /// How far the slide is from the centre (-1..1).
  final double drift;

  @override
  Widget build(BuildContext context) {
    final enter = _phase(t, 0, 0.45, Curves.easeOutBack);
    final zoom = 1.14 - 0.14 * _phase(t, 0, 1, Curves.easeOutCubic);
    final radius = BorderRadius.circular(36);

    return Opacity(
      opacity: _phase(t, 0, 0.3),
      child: Transform.translate(
        offset: Offset(0, 28 * (1 - enter)),
        child: Transform.scale(
          scale: 0.92 + 0.08 * enter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              color: AppColors.surface,
              boxShadow: [
                BoxShadow(
                  color: AppColors.forest.withValues(alpha: 0.18),
                  blurRadius: 40,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: Transform.translate(
                  offset: Offset(drift * -30, 0),
                  child: Transform.scale(
                    scale: zoom,
                    child: Image.asset(
                      asset,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      // Decoded at roughly its on-screen size.
                      cacheWidth: 900,
                      gaplessPlayback: true,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
