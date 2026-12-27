import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import '../../l10n/localization.dart';
import '../../theme/app_theme.dart';
import 'espresso_animation_state.dart';
import 'espresso_scene_painter.dart';

/// A state-driven espresso extraction scene.
///
/// The widget owns only presentation state. It never produces weight or flow
/// values: [progress] and [flow] must come from the real brew controller. The
/// ambient ticker runs only while coffee is actually flowing, stops when the
/// shot is paused, backgrounded, or complete, and the final fill/crema frame
/// is retained after the shot.
class EspressoExtractionAnimation extends StatefulWidget {
  const EspressoExtractionAnimation({
    super.key,
    required this.state,
    required this.progress,
    required this.flow,
    this.yieldGrams = 0,
    this.paused = false,
    this.showStateBadge = true,
    this.borderRadius = const BorderRadius.all(Radius.circular(26)),
  });

  final EspressoAnimationState state;

  /// Real shot progress, 0..1. Used only for the visual fill level.
  final double progress;

  /// Real flow in g/s. Drives stream thickness and droplet cadence.
  final double flow;

  /// Real coffee weight in grams. The first grams drip slowly; a continuous
  /// stream fades in only after the cup has gained some weight.
  final double yieldGrams;

  final bool paused;
  final bool showStateBadge;
  final BorderRadius borderRadius;

  @override
  State<EspressoExtractionAnimation> createState() =>
      _EspressoExtractionAnimationState();
}

class _EspressoExtractionAnimationState
    extends State<EspressoExtractionAnimation>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // A long cycle keeps the procedural motion continuous; the phase only wraps
  // after ten minutes, far beyond a normal extraction.
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 10),
  );

  late final AnimationController _intensity = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  bool _appActive = true;
  bool _tickerEnabled = true;

  // Droplet phase is integrated frame by frame. Multiplying a growing clock
  // by a changing rate would make droplets jump whenever flow changed.
  double _dropPhase = 0;
  double _lastAmbientValue = 0;

  /// Droplet cycles per second. Slow for the first drops, faster as the scale
  /// reports more flow and the cup gains weight.
  double get _dropRate {
    final flowNorm = (widget.flow / 2.4).clamp(0.0, 1.4);
    final weightBoost = (widget.yieldGrams / 6.0).clamp(0.0, 1.0);
    return 0.45 + 0.65 * flowNorm + 0.30 * weightBoost;
  }

  bool get _flowing =>
      widget.state == EspressoAnimationState.preInfusion ||
      widget.state == EspressoAnimationState.extracting;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastAmbientValue = _ambient.value;
    _ambient.addListener(_trackDrops);
    _intensity.addStatusListener(_onIntensityStatus);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.of(context);
    if (enabled != _tickerEnabled) {
      _tickerEnabled = enabled;
      _sync();
    }
  }

  @override
  void didUpdateWidget(covariant EspressoExtractionAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state ||
        oldWidget.paused != widget.paused) {
      _sync();
    }
  }

  void _trackDrops() {
    final value = _ambient.value;
    var seconds = (value - _lastAmbientValue) * 600.0;
    _lastAmbientValue = value;
    if (seconds < 0) {
      // The ten-minute ambient loop wrapped; keep the current droplet phase.
      seconds = 0;
    }
    _dropPhase += seconds * _dropRate;
  }

  void _onIntensityStatus(AnimationStatus status) {
    if (widget.state == EspressoAnimationState.complete &&
        (status == AnimationStatus.completed ||
            status == AnimationStatus.dismissed) &&
        _intensity.value == 0 &&
        _ambient.isAnimating) {
      // Let the last drops fall while the streams fade, then stop the ticker.
      _ambient.stop();
    }
  }

  void _sync() {
    final shouldRun = _flowing && !widget.paused && _appActive && _tickerEnabled;

    if (shouldRun) {
      if (!_ambient.isAnimating) _ambient.repeat();
      _intensity.animateTo(
        1,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    if (widget.paused) {
      // Freeze the stream mid-fade so resuming is seamless. The painter hides
      // moving streams while paused.
      _ambient.stop();
      _intensity.stop();
      return;
    }

    if (widget.state == EspressoAnimationState.complete) {
      // Keep the ambient ticker alive briefly so the last droplets finish
      // falling; it is stopped by the intensity listener.
      _intensity.animateTo(
        0,
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInCubic,
      );
      return;
    }

    _ambient.stop();
    _intensity.animateTo(
      0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _appActive) return;
    _appActive = active;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ambient.removeListener(_trackDrops);
    _intensity
      ..removeStatusListener(_onIntensityStatus)
      ..dispose();
    _ambient.dispose();
    super.dispose();
  }

  static const studioAsset = 'assets/images/espresso_studio_base.jpg';
  static const studioAspectRatio = 1248 / 832; // exact 3:2 photo aspect ratio
  static const _backdropColor = Color(0xFF080706);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _semanticLabel,
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: widget.borderRadius,
          child: ColoredBox(
            color: _backdropColor,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Shared 3:2 coordinate frame keeps the base studio photograph
                // and animated coffee overlay locked in exact pixel alignment
                // at every card height (idle, compact live, portrait, landscape).
                Center(
                  child: AspectRatio(
                    aspectRatio: studioAspectRatio,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          studioAsset,
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                          gaplessPlayback: true,
                        ),
                        AnimatedBuilder(
                          animation: Listenable.merge([_ambient, _intensity]),
                          builder: (context, _) => CustomPaint(
                            painter: EspressoScenePainter(
                              state: widget.state,
                              progress: widget.progress.clamp(0.0, 1.0),
                              flow: widget.flow,
                              yieldGrams: widget.yieldGrams,
                              paused: widget.paused,
                              t: _ambient.value * 600,
                              dropPhase: _dropPhase,
                              intensity: _intensity.value,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Soft edge vignette so wide cards fade seamlessly into #080706.
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.96,
                        colors: [
                          Colors.transparent,
                          Colors.transparent,
                          Color(0x99080706),
                        ],
                        stops: [0.0, 0.72, 1.0],
                      ),
                    ),
                  ),
                ),
                if (widget.showStateBadge)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _StateBadge(
                      state: widget.state,
                      paused: widget.paused,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _semanticLabel {
    final s = context.strings;
    if (widget.paused) return s.espressoPaused;
    switch (widget.state) {
      case EspressoAnimationState.idle:
        return s.espressoReady;
      case EspressoAnimationState.preInfusion:
        return s.espressoPreInfusion;
      case EspressoAnimationState.extracting:
        return s.espressoExtracting;
      case EspressoAnimationState.complete:
        return s.espressoComplete;
    }
  }
}

class _StateBadge extends StatelessWidget {
  const _StateBadge({required this.state, required this.paused});

  final EspressoAnimationState state;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final (label, color) = _labelAndColor(context.strings);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.55),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppType.label.copyWith(
              fontSize: 9.5,
              letterSpacing: 0.9,
              color: AppColors.cream.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }

  (String, Color) _labelAndColor(AppStrings s) {
    if (paused) return (s.animPaused, AppColors.warn);
    switch (state) {
      case EspressoAnimationState.idle:
        return (s.animReadyToBrew, AppColors.textSecondary);
      case EspressoAnimationState.preInfusion:
        return (s.animPreInfusion, AppColors.amberSoft);
      case EspressoAnimationState.extracting:
        return (s.animExtracting, AppColors.amber);
      case EspressoAnimationState.complete:
        return (s.animShotComplete, AppColors.good);
    }
  }
}
