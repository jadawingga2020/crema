import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../l10n/localization.dart';
import '../models/shot.dart';
import '../theme/app_theme.dart';

class FlowChart extends StatelessWidget {
  const FlowChart({
    super.key,
    required this.samples,
    this.height = 142,
    this.live = false,
    this.showAxes = true,
  });

  final List<FlowSample> samples;
  final double height;
  final bool live;
  final bool showAxes;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final lastT = samples.isEmpty ? 0.0 : samples.last.t;
    final peak = samples.fold<double>(0, (m, e) => math.max(m, e.flow));
    final maxX = math.max(30.0, (lastT / 10).ceil() * 10.0);
    final maxY = math.min(6.0, math.max(3.0, (peak * 2).ceil() / 2 + 0.5));
    final spots = _spots(samples, maxY);
    // A chart without a line does not need axis numbers. Hiding them keeps the
    // empty state clean and stops the labels overlapping its message.
    final axisTitles = showAxes && spots.length >= 2;

    final data = LineChartData(
      minX: 0,
      maxX: maxX,
      minY: 0,
      maxY: maxY,
      clipData: const FlClipData.all(),
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: 1,
        getDrawingHorizontalLine: (value) => FlLine(
          color: AppColors.white06,
          strokeWidth: 1,
          dashArray: [2, 7],
        ),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: axisTitles,
            reservedSize: 30,
            interval: 1,
            getTitlesWidget: (value, meta) {
              if (value <= 0) return const SizedBox.shrink();
              return SideTitleWidget(
                meta: meta,
                space: 6,
                child: Text(
                  value.toInt().toString(),
                  style: AppType.caption.copyWith(
                    fontSize: 9.5,
                    color: AppColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              );
            },
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: axisTitles,
            reservedSize: 20,
            interval: 10,
            minIncluded: true,
            maxIncluded: false,
            getTitlesWidget: (value, meta) {
              if (value <= 0) return const SizedBox.shrink();
              return SideTitleWidget(
                meta: meta,
                space: 7,
                child: Text(
                  '${value.toInt()}s',
                  style: AppType.caption.copyWith(
                    fontSize: 9.5,
                    color: AppColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              );
            },
          ),
        ),
      ),
      rangeAnnotations: RangeAnnotations(
        horizontalRangeAnnotations: [
          HorizontalRangeAnnotation(
            y1: 1.5,
            y2: 2.5,
            color: AppColors.amber.withValues(alpha: 0.045),
          ),
        ],
      ),
      extraLinesData: ExtraLinesData(
        horizontalLines: [
          HorizontalLine(
            y: 1.5,
            color: AppColors.amber.withValues(alpha: 0.10),
            strokeWidth: 1,
            dashArray: [4, 6],
          ),
          HorizontalLine(
            y: 2.5,
            color: AppColors.amber.withValues(alpha: 0.10),
            strokeWidth: 1,
            dashArray: [4, 6],
          ),
        ],
      ),
      lineTouchData: const LineTouchData(enabled: false),
      lineBarsData: spots.length < 2
          ? const []
          : [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                curveSmoothness: 0.22,
                preventCurveOverShooting: true,
                isStrokeCapRound: true,
                barWidth: 2.4,
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFF7D196),
                    Color(0xFFE9A24A),
                    Color(0xFFD07E32),
                  ],
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x40E9A24A),
                      Color(0x12E9A24A),
                      Color(0x00E9A24A),
                    ],
                    stops: [0, 0.55, 1],
                  ),
                ),
                dotData: FlDotData(
                  show: true,
                  checkToShowDot: (spot, barData) =>
                      barData.spots.isNotEmpty &&
                      (spot.x - barData.spots.last.x).abs() < 0.0001 &&
                      (spot.y - barData.spots.last.y).abs() < 0.0001,
                  getDotPainter: (spot, percent, barData, index) =>
                      FlDotCirclePainter(
                    radius: 3.6,
                    color: AppColors.cream,
                    strokeWidth: 2,
                    strokeColor: AppColors.amber,
                  ),
                ),
              ),
            ],
    );

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        children: [
          Positioned.fill(
            child: LineChart(
              data,
              duration: live ? Duration.zero : const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
            ),
          ),
          if (spots.length < 2)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (height >= 56) ...[
                          Icon(
                            Icons.waves_rounded,
                            size: 22,
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          live ? s.flowCurveAppears : s.noFlowData,
                          style: AppType.caption.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<FlSpot> _spots(List<FlowSample> input, double maxY) {
    if (input.isEmpty) return const [];
    final step = math.max(1, (input.length / 160).ceil());
    final spots = <FlSpot>[];
    for (var i = 0; i < input.length; i += step) {
      spots.add(FlSpot(
        input[i].t,
        input[i].flow.clamp(0.0, maxY).toDouble(),
      ));
    }
    final last = input.last;
    if (spots.isEmpty || (spots.last.x - last.t).abs() > 0.001) {
      spots.add(FlSpot(
        last.t,
        last.flow.clamp(0.0, maxY).toDouble(),
      ));
    }
    return spots;
  }
}
