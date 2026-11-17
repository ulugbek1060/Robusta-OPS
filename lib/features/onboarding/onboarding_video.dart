import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// The onboarding's moving backdrop: a realistic, silent clip of freshly
/// roasted beans turning in a roaster's cooling tray in warm café light
/// (assets/video/onboarding.mp4, 10 s, 576×928 portrait, the generator's
/// watermark cropped off the top). It fills the screen behind the onboarding
/// and fades in once it plays. It plays once, does not loop, and brakes
/// over its last [_brake] of footage: the speed falls off like something
/// coasting to a halt, so the beans settle and the clip rests on its last
/// frame.
///
/// Nothing shows while it loads, when the phone asks for reduced motion, or
/// when the video cannot play at all (an old device, tests), so the static
/// backdrop underneath stays as it was. It never takes over the phone's audio.
class OnboardingVideo extends StatefulWidget {
  const OnboardingVideo({super.key});

  static const asset = 'assets/video/onboarding.mp4';

  @override
  State<OnboardingVideo> createState() => _OnboardingVideoState();
}

class _OnboardingVideoState extends State<OnboardingVideo> {
  VideoPlayerController? _video;
  bool _ready = false;

  /// Set once the clip has played to the end, so it is never restarted
  /// (calling play() at the end would rewind it to the start).
  bool _ended = false;
  late final AppLifecycleListener _lifecycle;

  /// How much footage at the end is played slowing down.
  static const _brake = Duration(seconds: 4);

  /// The slowest it gets just before it stops.
  static const _minSpeed = 0.06;

  /// Polls the position while playing, to ease the speed down at the end.
  Timer? _ticker;
  double _speed = 1;

  @override
  void initState() {
    super.initState();
    // Paused in the background, so the clip costs nothing while unseen.
    _lifecycle = AppLifecycleListener(
      onHide: () => _video?.pause(),
      onShow: () {
        if (_ready && !_ended) _video?.play();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _video?.pause();
    } else if (_video == null) {
      _start();
    } else if (_ready && !_ended) {
      _video!.play();
    }
  }

  Future<void> _start() async {
    final video = VideoPlayerController.asset(
      OnboardingVideo.asset,
      // Music or a podcast the person is listening to keeps playing.
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _video = video;
    try {
      await video.initialize();
      await video.setVolume(0);
      await video.setLooping(false);
      video.addListener(() {
        final v = video.value;
        if (!_ended && v.isInitialized && v.position >= v.duration) {
          _ended = true;
          _ticker?.cancel();
        }
      });
      _ticker = Timer.periodic(
        const Duration(milliseconds: 60),
        (_) => _ease(video),
      );
      if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
      await video.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      // No video then: the static backdrop is a fine fallback.
    }
  }

  /// Sets the speed from how much footage is left: full speed until the last
  /// [_brake], then falling with the square root of what remains (constant
  /// deceleration), so it slows smoothly rather than stopping dead.
  Future<void> _ease(VideoPlayerController video) async {
    if (_ended || !video.value.isPlaying) return;
    final position = await video.position;
    if (position == null || !mounted) return;
    final left = video.value.duration - position;
    final f = (left.inMilliseconds / _brake.inMilliseconds).clamp(0.0, 1.0);
    final speed = math.max(_minSpeed, math.sqrt(f));
    if ((speed - _speed).abs() < 0.02) return;
    _speed = speed;
    await video.setPlaybackSpeed(speed);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _lifecycle.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    return AnimatedOpacity(
      opacity: _ready ? 1 : 0,
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOut,
      child: video == null || !video.value.isInitialized
          ? const SizedBox.expand()
          : ClipRect(
              child: SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: video.value.size.width,
                    height: video.value.size.height,
                    child: VideoPlayer(video),
                  ),
                ),
              ),
            ),
    );
  }
}
