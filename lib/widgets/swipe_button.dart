import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'motion.dart';
import '../core/app_icons.dart';

/// docs/ui/cart_page.jpg's "Place order >>": a green track with a white
/// knob that has to be dragged to the end, so an order is never placed by a
/// stray tap. Let go early and the knob springs back.
class SwipeButton extends StatefulWidget {
  const SwipeButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.enabled = true,
    this.loading = false,
    this.knobKey,
  });

  final String label;

  /// Called once the knob reaches the end. The knob stays there, spinning,
  /// while [loading]; when loading ends it slides back to the start.
  final VoidCallback onConfirmed;
  final bool enabled;
  final bool loading;

  /// Lets tests find the knob to drag.
  final Key? knobKey;

  static const height = AppSize.swipe;

  @override
  State<SwipeButton> createState() => _SwipeButtonState();
}

class _SwipeButtonState extends State<SwipeButton>
    with SingleTickerProviderStateMixin {
  static const _pad = 5.0;
  static const _knob = SwipeButton.height - _pad * 2;

  /// 0 at the start, 1 at the end.
  late final AnimationController _pos = AnimationController(vsync: this);
  double _max = 1;
  bool _fired = false;

  @override
  void didUpdateWidget(SwipeButton old) {
    super.didUpdateWidget(old);
    // Done (placed, or refused with a message): ready for another swipe.
    if (old.loading && !widget.loading) _reset();
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _reset() {
    _fired = false;
    _pos.animateTo(0, duration: Motion.slow, curve: Curves.easeOutBack);
  }

  void _drag(DragUpdateDetails d) {
    if (!widget.enabled || _fired) return;
    _pos.value = (_pos.value + d.delta.dx / _max).clamp(0.0, 1.0);
  }

  void _release([DragEndDetails? _]) {
    if (!widget.enabled || _fired) return;
    if (_pos.value > 0.8) {
      _confirm();
    } else {
      _pos.animateTo(0, duration: Motion.medium, curve: Curves.easeOutBack);
    }
  }

  void _confirm() {
    _fired = true;
    HapticFeedback.mediumImpact();
    _pos.animateTo(1, duration: Motion.fast, curve: Motion.curve);
    widget.onConfirmed();
    // Nothing to wait for (e.g. refused before any request): come back.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.loading) _reset();
    });
  }

  /// A tap only nudges the knob, hinting that it wants a swipe.
  Future<void> _nudge() async {
    if (!widget.enabled || _fired) return;
    await _pos.animateTo(0.18, duration: Motion.fast, curve: Motion.curve);
    if (mounted && !_fired) {
      await _pos.animateTo(0, duration: Motion.slow, curve: Curves.elasticOut);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.enabled,
    label: widget.label,
    // Screen readers cannot swipe a knob: a double tap confirms.
    onTap: widget.enabled && !_fired ? _confirm : null,
    child: AnimatedOpacity(
      duration: Motion.medium,
      opacity: widget.enabled ? 1 : 0.45,
      child: LayoutBuilder(
        builder: (context, box) {
          _max = (box.maxWidth - _knob - _pad * 2).clamp(1.0, double.infinity);
          return GestureDetector(
            onTap: _nudge,
            onHorizontalDragUpdate: _drag,
            onHorizontalDragEnd: _release,
            onHorizontalDragCancel: _release,
            child: Container(
              height: SwipeButton.height,
              decoration: BoxDecoration(
                color: AppColors.green,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.green.withValues(alpha: 0.3),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: AnimatedBuilder(
                animation: _pos,
                builder: (context, _) {
                  final t = _pos.value;
                  return Stack(
                    children: [
                      // The track fills in behind the knob as it travels.
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: _pad * 2 + _knob + t * _max,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        left: _knob + _pad * 2,
                        child: Opacity(
                          opacity: (1 - t * 1.4).clamp(0.0, 1.0),
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: sans(
                                      fontSize: AppFont.titleLg,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpace.sm),
                                const _Chevrons(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: _pad + t * _max,
                        top: _pad,
                        child: Container(
                          key: widget.knobKey,
                          width: _knob,
                          height: _knob,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.forest.withValues(alpha: 0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: AnimatedSwitcher(
                            duration: Motion.fast,
                            child: widget.loading
                                ? const Padding(
                                    key: ValueKey('busy'),
                                    padding: EdgeInsets.all(AppSpace.x3l),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Icon(
                                    IconlyLight.arrow_right,
                                    key: ValueKey('arrow'),
                                    color: AppColors.green,
                                    size: AppIcon.xl,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// ">>" that drifts right a few times, so the swipe direction is obvious.
/// (A few, not forever: an endless animation never lets the screen settle.)
class _Chevrons extends StatefulWidget {
  const _Chevrons();

  @override
  State<_Chevrons> createState() => _ChevronsState();
}

class _ChevronsState extends State<_Chevrons>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(count: 3);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) {
      Widget chevron(double phase) {
        final v = ((_c.value + phase) % 1.0);
        return Opacity(
          opacity: 0.35 + 0.65 * (1 - (v - 0.5).abs() * 2),
          child: const Icon(
            IconlyLight.arrow_right_2,
            color: Colors.white,
            size: AppIcon.md,
          ),
        );
      }

      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          chevron(0.25),
          Transform.translate(offset: const Offset(-10, 0), child: chevron(0)),
        ],
      );
    },
  );
}
