import 'package:flutter/material.dart';

import '../../analysis/extraction_analyzer.dart';
import '../../l10n/localization.dart';
import '../../theme/app_theme.dart';
import '../glass_card.dart';
import 'chart_legend.dart';
import 'extraction_graph.dart';
import 'multi_series_graph.dart';

/// Complete graph card displaying the unified real-time multi-series
/// extraction graph (Weight, Flow Rate, optional real Pressure, Target Range,
/// First Drip and critical markers) simultaneously inside one shared plot area.
///
/// Tab switching between Weight / Flow / Pressure is no longer required: all
/// available series share one timeline and update together in real time.
class ExtractionGraphCard extends StatelessWidget {
  const ExtractionGraphCard({
    super.key,
    required this.analysis,
    this.live = false,
    this.initialMode = GraphMode.weight,
    this.title,
    this.trailing,
    this.footer,
    this.singleHeight = 208,
    this.comparePanelHeight = 124,
    this.showHint = true,
    this.targetYield,
    this.firstDripTime,
  });

  final ExtractionAnalysis analysis;
  final bool live;

  /// Kept for source compatibility with callers; the unified multi-series
  /// graph renders every series together without switching tabs.
  final GraphMode initialMode;

  /// Optional label shown above the graph (e.g. on the home screen).
  final String? title;

  /// Optional widget shown at the right side of the header (e.g. live pill).
  final Widget? trailing;

  /// Optional content rendered below the graph hint (e.g. live stats and the
  /// shortcut into the Extraction Lab).
  final Widget? footer;

  /// Height of the unified graph plot panel.
  final double singleHeight;

  /// Kept for source compatibility.
  final double comparePanelHeight;

  /// Whether to show the gesture hint under the graph.
  final bool showHint;

  /// Active recipe target yield (grams) rendered as the neutral target band.
  final double? targetYield;

  /// Confirmed first-drip timestamp (`T1 - T0`, seconds) drawn as a marker.
  final double? firstDripTime;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final hasHeader = title != null || trailing != null;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasHeader) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
              child: Row(
                children: [
                  if (title != null)
                    Expanded(
                      child: Text(
                        title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label.copyWith(
                          fontSize: 10,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  if (title != null) const SizedBox(width: 8),
                  ?trailing,
                ],
              ),
            ),
          ],
          const ChartLegend(),
          const SizedBox(height: 8),
          MultiSeriesExtractionGraph(
            analysis: analysis,
            live: live,
            height: singleHeight,
            targetYield: targetYield,
            firstDripTime: firstDripTime,
          ),
          if (showHint) ...[
            const SizedBox(height: 7),
            Text(
              s.chartInteractionHint,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppType.caption.copyWith(
                fontSize: 10.5,
                height: 1.3,
                color: AppColors.textMuted,
              ),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 6),
            footer!,
          ],
        ],
      ),
    );
  }
}
