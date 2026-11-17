import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// The onboarding's moving backdrop: a realistic, silent loop of freshly
/// roasted beans turning in a roaster's cooling tray in warm café light
/// (assets/video/onboarding.mp4, 10 s, 576×1024 portrait). It fills the
/// screen behind the slides and fades in once it plays.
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
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Paused in the background, so the loop costs nothing while unseen.
    _lifecycle = AppLifecycleListener(
      onHide: () => _video?.pause(),
      onShow: () {
        if (_ready) _video?.play();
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
    } else if (_ready) {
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
      await video.setLooping(true);
      if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
      await video.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      // No video then: the static backdrop is a fine fallback.
    }
  }

  @override
  void dispose() {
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
