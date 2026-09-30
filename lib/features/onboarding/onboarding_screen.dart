import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _slides = [
    (
      'Coffee that keeps its own pace',
      'Small-batch beans, roasted three blocks from the counter you order at.',
    ),
    (
      'Order ahead, skip the line',
      'Pick a store, pick a time. Your cup is on the pass when you walk in.',
    ),
    (
      'Twelve beans, one free cup',
      'Every order fills the card. No points, no math, just coffee.',
    ),
  ];

  final _pages = PageController();
  int _index = 0;

  bool get _last => _index == _slides.length - 1;

  void _next() {
    if (_last) return ref.read(onboardedProvider.notifier).complete();
    _pages.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.green,
      body: Stack(
        children: [
          Positioned(
            top: -120,
            right: -120,
            child: _Disc(size: 380, opacity: 0.10),
          ),
          Positioned(
            bottom: -140,
            left: -110,
            child: _Disc(size: 340, opacity: 0.10),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          BrandLogo.mark(size: 28, color: AppColors.cream),
                          const SizedBox(width: 10),
                          Text(
                            'Robusta',
                            style: display(22, color: AppColors.cream),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: ref
                            .read(onboardedProvider.notifier)
                            .complete,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.cream.withValues(
                            alpha: 0.7,
                          ),
                        ),
                        child: const Text(
                          'Skip',
                          style: TextStyle(fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (_, i) => _Slide(
                      index: i,
                      title: _slides[i].$1,
                      body: _slides[i].$2,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                  child: Row(
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.only(right: 6),
                          width: i == _index ? 32 : 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: AppColors.cream.withValues(
                              alpha: i == _index ? 1 : 0.4,
                            ),
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      const Spacer(),
                      SizedBox(
                        width: _last ? 160 : 120,
                        child: PillButton(
                          label: _last ? 'Get started' : 'Next',
                          onPressed: _next,
                          style: PillStyle.cream,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Disc extends StatelessWidget {
  const _Disc({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.cream.withValues(alpha: opacity),
    ),
  );
}

class _Slide extends StatelessWidget {
  const _Slide({required this.index, required this.title, required this.body});

  final int index;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Center(child: _Illustration(index))),
          Text(title, style: display(38, color: AppColors.cream, height: 1.08)),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              body,
              style: TextStyle(
                fontSize: 17,
                height: 1.5,
                color: AppColors.cream.withValues(alpha: 0.72),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

/// Concentric rings with a cup, three cups, or the number 12: one per slide.
class _Illustration extends StatelessWidget {
  const _Illustration(this.index);

  final int index;

  @override
  Widget build(BuildContext context) {
    Widget ring(double size, double a) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.cream.withValues(alpha: a),
      ),
    );

    Widget cup(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: AppColors.cream.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(w * 0.34),
      ),
    );

    final Widget center = switch (index) {
      0 => BrandLogo.mark(size: 130, color: AppColors.cream),
      1 => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          cup(56, 80),
          const SizedBox(width: 12),
          cup(70, 108),
          const SizedBox(width: 12),
          cup(56, 80),
        ],
      ),
      _ => Container(
        width: 150,
        height: 150,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.cream,
          shape: BoxShape.circle,
        ),
        child: Text('12', style: display(64, color: AppColors.green)),
      ),
    };

    return SizedBox(
      width: 260,
      height: 260,
      child: Stack(
        alignment: Alignment.center,
        children: [ring(260, 0.10), ring(196, 0.12), center],
      ),
    );
  }
}
