import '../models/shot.dart';
import 'comparison_graph_data.dart';
import 'shot_comparison.dart';

/// Builds a plain-text comparison report from the real saved shots. Used by
/// the Export Report / Export Comparison actions via the system clipboard.
String buildShotComparisonReport({
  required Shot shotA,
  required Shot shotB,
  required ComparisonChoice? favorite,
  ComparisonGraphData? graph,
  String? comparisonNote,
}) {
  final metrics = ShotComparisonMetrics.fromShots(shotA, shotB);
  final graphData = graph ?? ComparisonGraphData.fromShots(shotA, shotB);
  final buffer = StringBuffer();

  String line(String label, String value) => '$label: $value';
  String noteOf(Shot shot) =>
      shot.note.trim().isEmpty ? 'Not recorded' : shot.note.trim();
  String tagsOf(Shot shot) => shot.tastes.isEmpty
      ? 'No tags recorded'
      : shot.tastes.join(', ');

  buffer.writeln('CREMA · SHOT COMPARISON REPORT');
  buffer.writeln('Generated: ${DateTime.now().toIso8601String()}');
  buffer.writeln();
  buffer.writeln('SHOT A · REFERENCE');
  buffer.writeln(line('Recorded at', shotA.date.toIso8601String()));
  buffer.writeln(line(
    'Dose',
    formatComparisonValue(ComparisonMetricKind.dose, metrics.dose.a),
  ));
  buffer.writeln(line(
    'Yield',
    formatComparisonValue(ComparisonMetricKind.yield, metrics.yieldGrams.a),
  ));
  buffer.writeln(line(
    'Brew ratio',
    formatComparisonValue(ComparisonMetricKind.ratio, metrics.ratio.a),
  ));
  buffer.writeln(line(
    'Pre-infusion',
    formatComparisonValue(
      ComparisonMetricKind.preInfusion,
      metrics.preInfusion.a,
    ),
  ));
  buffer.writeln(line(
    'Total time',
    formatComparisonValue(ComparisonMetricKind.totalTime, metrics.totalTime.a),
  ));
  buffer.writeln(line(
    'Extraction time',
    formatComparisonValue(
      ComparisonMetricKind.extractionTime,
      metrics.extractionTime.a,
    ),
  ));
  buffer.writeln(line(
    'Average flow',
    formatComparisonValue(
      ComparisonMetricKind.averageFlow,
      metrics.averageFlow.a,
    ),
  ));
  buffer.writeln(line('Tasting notes', noteOf(shotA)));
  buffer.writeln(line('Flavor tags', tagsOf(shotA)));
  buffer.writeln(line('Favorite', shotA.favorite ? 'Yes' : 'No'));
  buffer.writeln();

  buffer.writeln('SHOT B · COMPARE');
  buffer.writeln(line('Recorded at', shotB.date.toIso8601String()));
  buffer.writeln(line(
    'Dose',
    formatComparisonValue(ComparisonMetricKind.dose, metrics.dose.b),
  ));
  buffer.writeln(line(
    'Yield',
    formatComparisonValue(ComparisonMetricKind.yield, metrics.yieldGrams.b),
  ));
  buffer.writeln(line(
    'Brew ratio',
    formatComparisonValue(ComparisonMetricKind.ratio, metrics.ratio.b),
  ));
  buffer.writeln(line(
    'Pre-infusion',
    formatComparisonValue(
      ComparisonMetricKind.preInfusion,
      metrics.preInfusion.b,
    ),
  ));
  buffer.writeln(line(
    'Total time',
    formatComparisonValue(ComparisonMetricKind.totalTime, metrics.totalTime.b),
  ));
  buffer.writeln(line(
    'Extraction time',
    formatComparisonValue(
      ComparisonMetricKind.extractionTime,
      metrics.extractionTime.b,
    ),
  ));
  buffer.writeln(line(
    'Average flow',
    formatComparisonValue(
      ComparisonMetricKind.averageFlow,
      metrics.averageFlow.b,
    ),
  ));
  buffer.writeln(line('Tasting notes', noteOf(shotB)));
  buffer.writeln(line('Flavor tags', tagsOf(shotB)));
  buffer.writeln(line('Favorite', shotB.favorite ? 'Yes' : 'No'));
  buffer.writeln();

  buffer.writeln('METRICS COMPARISON (Difference = Shot B − Shot A)');
  for (final metric in metrics.rows) {
    buffer.writeln(
      '${_metricLabel(metric.kind)}: '
      '${formatComparisonValue(metric.kind, metric.a)} → '
      '${formatComparisonValue(metric.kind, metric.b)} '
      '(${formatComparisonDifference(metric.kind, metric.difference)})',
    );
  }
  buffer.writeln();

  buffer.writeln('OVERLAY EXTRACTION GRAPH');
  buffer.writeln(
    'Shot A: ${_alignmentLabel(graphData.a.alignment)} · '
    '${graphData.a.samples.length} samples',
  );
  buffer.writeln(
    'Shot B: ${_alignmentLabel(graphData.b.alignment)} · '
    '${graphData.b.samples.length} samples',
  );
  buffer.writeln(
    'Pressure: ${graphData.hasPressure ? 'real sensor readings available' : 'not available'}',
  );
  buffer.writeln();

  buffer.writeln('YOUR CONCLUSION');
  buffer.writeln(
    favorite == null
        ? 'Favorite: not selected'
        : 'Favorite: Shot ${favorite == ComparisonChoice.a ? 'A' : 'B'}',
  );
  if (comparisonNote != null && comparisonNote.trim().isNotEmpty) {
    buffer.writeln('Note: ${comparisonNote.trim()}');
  }
  return buffer.toString().trimRight();
}

String _metricLabel(ComparisonMetricKind kind) {
  switch (kind) {
    case ComparisonMetricKind.dose:
      return 'Dose';
    case ComparisonMetricKind.yield:
      return 'Yield';
    case ComparisonMetricKind.ratio:
      return 'Brew Ratio';
    case ComparisonMetricKind.preInfusion:
      return 'Pre-infusion';
    case ComparisonMetricKind.totalTime:
      return 'Total Time';
    case ComparisonMetricKind.extractionTime:
      return 'Extraction Time';
    case ComparisonMetricKind.averageFlow:
      return 'Average Flow';
  }
}

String _alignmentLabel(ComparisonAlignment alignment) {
  switch (alignment) {
    case ComparisonAlignment.firstDripTimestamp:
      return 'aligned to confirmed first drip timestamp';
    case ComparisonAlignment.firstDripElapsedFallback:
      return 'aligned to recorded first-drip duration (no timestamp)';
    case ComparisonAlignment.shotStartFallback:
      return 'first drip not recorded, aligned to shot start';
  }
}
