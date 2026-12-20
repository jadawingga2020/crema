import '../../models/time_series.dart';

enum EspressoAnimationState { idle, preInfusion, extracting, complete }

/// Maps a data-confirmed extraction phase onto the animation engine's visual
/// states. The painter keeps four scenes: pre-infusion, active extraction
/// (pressure build-up, main extraction and declining flow all show the same
/// stream), complete and idle. Phase confirmation itself comes from measured
/// weight/flow in [ExtractionAnalyzer], never from the timer.
EspressoAnimationState espressoAnimationForPhase(ExtractionState phase) {
  switch (phase) {
    case ExtractionState.idle:
      return EspressoAnimationState.idle;
    case ExtractionState.preInfusion:
      return EspressoAnimationState.preInfusion;
    case ExtractionState.pressureBuildUp:
    case ExtractionState.mainExtraction:
    case ExtractionState.decliningFlow:
      return EspressoAnimationState.extracting;
    case ExtractionState.complete:
      return EspressoAnimationState.complete;
  }
}
