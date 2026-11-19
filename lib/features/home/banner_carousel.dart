import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_config.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/banner.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../branches/branch_screen.dart';

/// The banner row at the top of home (docs/banners.md in robusta-web): the
/// owner's pictures, sliding by on their own. Image only — tapping does nothing.
///
/// - No banners, or the first load failed: nothing, not even a gap.
/// - One banner: a single card, no dots, no sliding.
/// - Several: a looping page view with the next card peeking in, dots below,
///   and a slide every [_interval] — paused after a swipe, while the row is off
///   screen, on another tab, with the app in the background, or when the
///   phone asks for less motion or a screen reader is on.
class BannerCarousel extends ConsumerStatefulWidget {
  const BannerCarousel({super.key});

  /// Twice as wide as tall, the shape the owner panel asks pictures in.
  static const aspect = 2.0;

  /// Wider than this (tablets), the card stops growing and centres.
  static const maxWidth = 720.0;

  @override
  ConsumerState<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends ConsumerState<BannerCarousel>
    with WidgetsBindingObserver {
  static const _interval = Duration(seconds: 5);
  static const _pauseAfterSwipe = Duration(seconds: 8);
  static const _peek = 0.92;

  /// The page view loops by counting on from a page deep in the middle.
  static const _loopBase = 10000;

  PageController? _controller;
  Timer? _timer;
  DateTime _pausedUntil = DateTime.fromMillisecondsSinceEpoch(0);
  bool _foreground = true;
  int _page = 0;
  String _signature = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(_interval, (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
  }

  /// A fresh controller whenever the set of banners changes (another branch,
  /// another language, an owner edit), so the row starts again at the first.
  PageController _controllerFor(List<HomeBanner> banners) {
    final signature = banners.map((b) => '${b.id}:${b.image}').join('|');
    if (_controller == null || signature != _signature) {
      _controller?.dispose();
      _signature = signature;
      _page = 0;
      final start = banners.length > 1 ? _loopBase * banners.length : 0;
      _controller = PageController(
        viewportFraction: banners.length > 1 ? _peek : 1,
        initialPage: start,
      );
    }
    return _controller!;
  }

  bool get _onScreen {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return false;
    final top = box.localToGlobal(Offset.zero).dy;
    final screen = MediaQuery.sizeOf(context).height;
    // At least half the row showing.
    return top + box.size.height / 2 > 0 && top + box.size.height / 2 < screen;
  }

  void _tick() {
    if (!mounted) return;
    final banners = ref.read(bannersProvider).value ?? const <HomeBanner>[];
    final c = _controller;
    final media = MediaQuery.of(context);
    if (banners.length < 2 || c == null || !c.hasClients) return;
    if (!_foreground || !TickerMode.valuesOf(context).enabled) return;
    if (ref.read(tabIndexProvider) != 0) return;
    if (media.disableAnimations || media.accessibleNavigation) return;
    if (DateTime.now().isBefore(_pausedUntil) || !_onScreen) return;
    c.nextPage(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  void _precacheNext(List<HomeBanner> banners, int index) {
    if (banners.length < 2) return;
    final next = ApiConfig.resolveImage(
      banners[(index + 1) % banners.length].image,
    );
    if (next == null) return;
    // A picture that fails here shows the pattern later; nothing to report.
    precacheImage(NetworkImage(next), context, onError: (_, _) {});
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bannersProvider);
    // Riverpod keeps the last good list through a failed refresh.
    final banners = async.value;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, BannerCarousel.maxWidth);

        if (banners == null) {
          // First load: hold the space so the page doesn't jump; a failure hides the row.
          if (async.hasError) return const SizedBox.shrink();
          return _frame(width, const _Skeleton());
        }
        if (banners.isEmpty) return const SizedBox.shrink();

        final n = banners.length;
        final controller = _controllerFor(banners);
        final cardWidth = n > 1 ? width * _peek : width - AppSpace.page * 2;
        final height = cardWidth / BannerCarousel.aspect;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _precacheNext(banners, _page);
        });

        final view = n == 1
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: _BannerCard(
                  banner: banners.first,
                  label: banners.first.alt.isNotEmpty
                      ? banners.first.alt
                      : context.s.bannerOf(1, 1),
                ),
              )
            : NotificationListener<ScrollStartNotification>(
                onNotification: (e) {
                  // A finger on the row, not our own animation.
                  if (e.dragDetails != null) {
                    _pausedUntil = DateTime.now().add(_pauseAfterSwipe);
                  }
                  return false;
                },
                child: PageView.builder(
                  controller: controller,
                  // No itemCount: it loops, by index modulo n.
                  onPageChanged: (p) {
                    setState(() => _page = p % n);
                    _precacheNext(banners, p % n);
                  },
                  itemBuilder: (_, p) {
                    final i = p % n;
                    final b = banners[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.xxs,
                      ),
                      child: _BannerCard(
                        banner: b,
                        label: b.alt.isNotEmpty
                            ? b.alt
                            : context.s.bannerOf(i + 1, n),
                      ),
                    );
                  },
                ),
              );

        return Padding(
          padding: const EdgeInsets.only(top: AppSpace.x3l),
          child: Center(
            child: SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: height, child: view),
                  if (n > 1) _Dots(count: n, index: _page),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _frame(double width, Widget child) {
    final cardWidth = width - AppSpace.page * 2;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.x3l),
      child: Center(
        child: SizedBox(
          width: cardWidth,
          height: cardWidth / BannerCarousel.aspect,
          child: child,
        ),
      ),
    );
  }
}

/// One picture, filling a rounded card. A picture that fails to load gets the
/// brand pattern instead, so one bad file never breaks the row.
class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.banner, required this.label});

  final HomeBanner banner;
  final String label;

  @override
  Widget build(BuildContext context) {
    final url = ApiConfig.resolveImage(banner.image);
    final pattern = BranchCoverPattern(seed: banner.id.hashCode);
    return Semantics(
      key: ValueKey('banner-${banner.id}'),
      image: true,
      label: label,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: url == null
            ? pattern
            : Image.network(
                url,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                gaplessPlayback: true,
                frameBuilder: (_, child, frame, sync) => sync || frame != null
                    ? child
                    : Stack(
                        fit: StackFit.expand,
                        children: [const _Skeleton(radius: 0), child],
                      ),
                errorBuilder: (_, _, _) => pattern,
              ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    key: const ValueKey('banner-dots'),
    child: Padding(
      padding: const EdgeInsets.only(top: AppSpace.lg),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == index ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == index ? AppColors.green : AppColors.line,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    ),
  );
}

/// A soft pulsing placeholder in the card's shape.
class _Skeleton extends StatefulWidget {
  const _Skeleton({this.radius = 22});

  final double radius;

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (_, _) => DecoratedBox(
          decoration: BoxDecoration(
            color: Color.lerp(
              AppColors.line,
              AppColors.surface,
              still ? 0.4 : _pulse.value * 0.6,
            ),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
    );
  }
}
