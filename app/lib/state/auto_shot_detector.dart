import 'dart:math' as math;

/// Detects the first coffee drops from Bluetooth scale data after pre-infusion
/// starts.
///
/// The detector is deliberately conservative: it keeps a baseline from before
/// the pour, filters sensor noise below [noiseFloor], rejects bump/cup-placement
/// impulses faster than any espresso flow, re-baselines when weight drops
/// (tare, cup removal), absorbs settled drift from the scale's stability flag,
/// and requires either a sustained rise ([minWeightDelta] over at least
/// [minRisingReadings] advancing readings) or one clean large packet.
class AutoShotDetector {
  AutoShotDetector({
    this.minWeightDelta = defaultMinWeightDelta,
    this.noiseFloor = defaultNoiseFloor,
    this.minRisingReadings = 2,
    double? singlePacketDelta,
    this.maxFlowGramsPerSecond = 12.0,
    this.maxGap = const Duration(seconds: 6),
  }) : singlePacketDelta =
           singlePacketDelta ?? math.max(0.8, minWeightDelta),
       assert(minWeightDelta > 0),
       assert(noiseFloor >= 0),
       assert(minRisingReadings >= 1),
       assert(maxFlowGramsPerSecond > 0),
       assert(singlePacketDelta == null || singlePacketDelta >= minWeightDelta);

  /// Default minimum total rise (grams) required before the first drip is
  /// confirmed. Configurable per detector; persisted by the brew controller.
  static const double defaultMinWeightDelta = 0.5;

  /// Default noise floor (grams): changes at or below this are treated as
  /// sensor jitter rather than movement.
  static const double defaultNoiseFloor = 0.1;

  /// Minimum total rise above baseline before a first drip can be confirmed.
  final double minWeightDelta;

  /// Weight changes at or below this are treated as sensor noise.
  final double noiseFloor;

  /// Readings that must advance the peak before a sustained rise is confirmed.
  final int minRisingReadings;

  /// A single clean packet with at least this rise also confirms a drip (for
  /// scales that notify slowly), provided it is not faster than real flow.
  final double singlePacketDelta;

  /// Faster than any espresso flow: cup placement, tare or impact noise.
  final double maxFlowGramsPerSecond;

  /// Readings this far apart are treated as separate movements.
  final Duration maxGap;

  static const double _riseEpsilon = 0.005;

  double? _baseline;
  double? _lastGrams;
  DateTime? _lastAt;
  double _peak = 0;
  DateTime? _peakAt;
  int _rising = 0;
  bool _hasCandidate = false;

  double? get baseline => _baseline;
  int get risingReadings => _rising;
  bool get hasBaseline => _baseline != null;

  void reset() {
    _baseline = null;
    _lastGrams = null;
    _lastAt = null;
    _peak = 0;
    _peakAt = null;
    _rising = 0;
    _hasCandidate = false;
  }

  /// Seeds the baseline from a known pre-pour weight without feeding flow.
  void setBaseline(double grams) {
    reset();
    _baseline = grams;
    _lastGrams = grams;
    _peak = grams;
  }

  void _seed(double grams, DateTime? at) {
    _baseline = grams;
    _lastGrams = grams;
    _lastAt = at;
    _peak = grams;
    _peakAt = null;
    _rising = 0;
    _hasCandidate = false;
  }

  void _clearCandidate() {
    _rising = 0;
    _hasCandidate = false;
    _peakAt = null;
  }

  /// Feeds one reading and returns the weight just before a confirmed rise,
  /// or `null` while no coffee flow is detected.
  ///
  /// [stable] is the scale's own stability flag when available. A settled
  /// reading below [minWeightDelta] is treated as a baseline shift instead of
  /// a pour, preventing slow drift from accumulating into a false first drip.
  double? update(double grams, {DateTime? at, bool stable = false}) {
    if (!grams.isFinite) return null;

    if (_lastGrams == null || _baseline == null) {
      _seed(grams, at);
      return null;
    }

    final previous = _lastGrams!;
    final baseline = _baseline!;
    final change = grams - previous;
    final level = grams - baseline;
    final seconds = at != null && _lastAt != null
        ? at.difference(_lastAt!).inMilliseconds / 1000.0
        : null;

    _lastGrams = grams;
    _lastAt = at;

    // Weight dropped below the baseline: cup removed, tare or a new weighing.
    if (level < -noiseFloor) {
      _clearCandidate();
      _baseline = grams;
      _peak = grams;
      return null;
    }

    // A significant drop from the recent peak breaks the rise sequence.
    if (change < -noiseFloor || grams < _peak - noiseFloor) {
      _clearCandidate();
      _peak = math.max(grams, baseline);
      return null;
    }

    // A settled reading below the trigger threshold is baseline drift, not a
    // pour. Re-baseline so slow drift cannot add up to a false first drip.
    if (stable && level < minWeightDelta) {
      _baseline = grams;
      _peak = grams;
      _clearCandidate();
      return null;
    }

    // Reject impulses faster than any real espresso flow (cup placement, a
    // bump or tare impact) and re-baseline at the new weight. Very close
    // timestamps (bursts or compressed test clocks) use a 50 ms floor so a
    // burst packet is still judged by its magnitude per time.
    if (seconds != null && change > 0) {
      final effectiveSeconds = math.max(seconds, 0.05);
      final rate = change / effectiveSeconds;
      if (rate > maxFlowGramsPerSecond) {
        _baseline = grams;
        _peak = grams;
        _clearCandidate();
        return null;
      }
    }

    // A long gap means the previous reading and this one are unrelated
    // movements; restart the rise count from here.
    if (at != null && _peakAt != null && at.difference(_peakAt!) > maxGap) {
      _clearCandidate();
      _peak = math.max(baseline, previous);
    }

    if (grams > _peak + _riseEpsilon) {
      _peak = grams;
      _peakAt = at;
      _rising++;
      _hasCandidate = true;
    } else if (grams > _peak) {
      _peak = grams;
    }

    final total = grams - baseline;
    if (total < minWeightDelta) return null;

    final sustained =
        _hasCandidate && _rising >= minRisingReadings && total >= minWeightDelta;
    final single = change >= singlePacketDelta;
    if (sustained || single) {
      reset();
      return baseline;
    }
    return null;
  }
}
