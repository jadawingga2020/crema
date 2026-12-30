import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../l10n/localization.dart';
import '../services/ble/scale_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';

Future<void> showConnectSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.62),
    builder: (_) => const ConnectSheet(),
  );
}

class ConnectSheet extends StatefulWidget {
  const ConnectSheet({super.key});

  @override
  State<ConnectSheet> createState() => _ConnectSheetState();
}

class _ConnectSheetState extends State<ConnectSheet> {
  late final ScaleController _scale;
  String? _connectingId;

  @override
  void initState() {
    super.initState();
    _scale = context.read<ScaleController>();
    Future.delayed(const Duration(milliseconds: 420), () {
      if (!mounted) return;
      if (_scale.status != ScaleStatus.connected &&
          _scale.status != ScaleStatus.demo &&
          !_scale.scanning) {
        _scale.scan();
      }
    });
  }

  @override
  void dispose() {
    _scale.stopScan();
    super.dispose();
  }

  Future<void> _connect(ScanResult result) async {
    if (_connectingId != null) return;
    final s = context.strings;
    setState(() => _connectingId = result.device.remoteId.str);
    final messenger = ScaffoldMessenger.of(context);
    await _scale.connect(result);
    if (!mounted) return;
    setState(() => _connectingId = null);
    if (_scale.status == ScaleStatus.connected) {
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            s.scaleConnectedSnack(_scale.deviceName ?? s.scaleFallback),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scale = context.watch<ScaleController>();
    final s = context.strings;
    final height = MediaQuery.sizeOf(context).height * 0.86;
    final connected = scale.status == ScaleStatus.connected;
    final demo = scale.status == ScaleStatus.demo;

    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: AppColors.bgSoft,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(top: BorderSide(color: AppColors.stroke)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.white24,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 14, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.connectScaleTitle, style: AppType.h2),
                      const SizedBox(height: 5),
                      Text(
                        s.connectScaleSubtitle,
                        style: AppType.bodySoft,
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.white06,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: const Icon(LucideIcons.x,
                        size: 17, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 20),
              children: [
                Center(
                  child: _ScanOrb(
                    active: scale.scanning || scale.status == ScaleStatus.connecting,
                    connected: connected,
                  ),
                ),
                const SizedBox(height: 8),
                if (connected) ...[
                  _ConnectedCard(scale: scale),
                ] else if (demo) ...[
                  _DemoCard(scale: scale),
                ] else ...[
                  _ScanStatus(scale: scale),
                  const SizedBox(height: 12),
                  if (scale.hasBoundScale) ...[
                    _BoundScaleNotice(scale: scale),
                    const SizedBox(height: 12),
                  ],
                  if (scale.results.isEmpty && scale.scanning)
                    const _SkeletonList()
                  else if (scale.results.isEmpty)
                    _EmptyState(onRetry: scale.scan)
                  else
                    ...scale.results.map(
                      (r) => _DeviceTile(
                        result: r,
                        connecting: _connectingId == r.device.remoteId.str,
                        compatible: _looksCompatible(r),
                        onTap: () => _connect(r),
                      ),
                    ),
                  if (scale.error != null) ...[
                    const SizedBox(height: 12),
                    _ErrorBox(message: s.scaleError(scale.error!)),
                  ],
                  const SizedBox(height: 14),
                  if (!scale.hasBoundScale)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.showAllDevices,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Switch.adaptive(
                          value: scale.showAll,
                          onChanged: scale.setShowAll,
                        ),
                      ],
                    ),
                ],
                const SizedBox(height: 8),
                if (!connected && !demo)
                  GhostButton(
                    label: s.tryDemoInstead,
                    icon: LucideIcons.sparkles,
                    onPressed: () {
                      scale.enableDemo();
                      Navigator.pop(context);
                    },
                  ),
                if (connected) ...[
                  const SizedBox(height: 10),
                  GhostButton(
                    label: s.useDemoMode,
                    icon: LucideIcons.sparkles,
                    onPressed: () {
                      scale.enableDemo();
                      Navigator.pop(context);
                    },
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(LucideIcons.info,
                        size: 13, color: AppColors.textMuted.withValues(alpha: 0.9)),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        s.closeOfficialApp,
                        style: AppType.caption.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _looksCompatible(ScanResult r) {
    if (_scale.hasBoundScale) return true;
    final name = r.advertisementData.advName.toLowerCase();
    return name.contains('scale') ||
        name.contains('icomon') ||
        name.contains('my') ||
        r.advertisementData.serviceUuids
            .any((u) => u.str.toLowerCase().contains('ffb0'));
  }
}

class _BoundScaleNotice extends StatelessWidget {
  const _BoundScaleNotice({required this.scale});

  final ScaleController scale;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final name = scale.boundDeviceName ?? scale.boundDeviceId ?? s.scaleFallback;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      radius: 16,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.good.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppColors.good.withValues(alpha: 0.20),
                  ),
                ),
                child: const Icon(
                  LucideIcons.link,
                  size: 16,
                  color: AppColors.good,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.pairedScaleTitle,
                      style: AppType.caption.copyWith(
                        fontSize: 9.5,
                        letterSpacing: 0.8,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      s.pairedScaleBody(name),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.caption.copyWith(
                        fontSize: 10,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async {
                await scale.forgetBoundScale();
                if (context.mounted) await scale.scan();
              },
              child: Text(
                s.pairDifferentScale,
                style: AppType.caption.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.amberSoft,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanStatus extends StatelessWidget {
  const _ScanStatus({required this.scale});

  final ScaleController scale;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final text = scale.scanning
        ? s.searchingScales
        : scale.results.isEmpty
            ? s.readyToScan
            : s.devicesFound(scale.results.length);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (scale.scanning)
          const SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.6),
          )
        else
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.textMuted,
              shape: BoxShape.circle,
            ),
          ),
        const SizedBox(width: 8),
        Text(
          text,
          style: AppType.caption.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.result,
    required this.connecting,
    required this.compatible,
    required this.onTap,
  });

  final ScanResult result;
  final bool connecting;
  final bool compatible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final name = result.advertisementData.advName.trim().isNotEmpty
        ? result.advertisementData.advName.trim()
        : result.device.platformName.trim().isNotEmpty
            ? result.device.platformName.trim()
            : s.unnamedDevice;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius: 16,
      onTap: connecting ? null : onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.amber.withValues(alpha: 0.18)),
            ),
            child: const Icon(LucideIcons.bluetooth,
                size: 18, color: AppColors.amber),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (compatible) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.good.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          s.matchLabel,
                          style: AppType.label.copyWith(
                            fontSize: 9.5,
                            letterSpacing: 0.6,
                            color: AppColors.good,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${result.device.remoteId.str} · ${result.rssi} dBm',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.caption.copyWith(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (connecting)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(LucideIcons.chevronRight,
                size: 18, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _ConnectedCard extends StatelessWidget {
  const _ConnectedCard({required this.scale});

  final ScaleController scale;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      radius: 20,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.good.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.good.withValues(alpha: 0.25)),
                ),
                child: const Icon(LucideIcons.bluetoothConnected,
                    color: AppColors.good, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      scale.deviceName ?? s.scaleFallback,
                      style: AppType.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.connectedUnit(scale.lastUnit),
                      style: AppType.caption.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.good,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.good.withValues(alpha: 0.5),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GhostButton(
            label: s.disconnect,
            icon: LucideIcons.bluetoothOff,
            onPressed: () async {
              await scale.disconnect();
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({required this.scale});

  final ScaleController scale;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      radius: 20,
      borderColor: AppColors.amber.withValues(alpha: 0.2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.sparkles, color: AppColors.amber, size: 20),
              const SizedBox(width: 9),
              Text(s.demoModeActive, style: AppType.h3.copyWith(fontSize: 16)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            s.demoModeBody,
            style: AppType.bodySoft,
          ),
          const SizedBox(height: 12),
          GhostButton(
            label: s.connectRealScale,
            icon: LucideIcons.bluetooth,
            onPressed: () {
              scale.exitDemo();
              scale.scan();
            },
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bad.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bad.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.alertCircle, size: 15, color: AppColors.bad),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppType.caption.copyWith(color: AppColors.bad, fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Column(
      children: [
        const SizedBox(height: 12),
        Text(s.noScalesFound, style: AppType.bodySoft),
        const SizedBox(height: 4),
        Text(
          s.wakeScale,
          style: AppType.caption.copyWith(fontSize: 11, color: AppColors.textMuted),
        ),
        const SizedBox(height: 12),
        GhostButton(
          label: s.scanAgain,
          icon: LucideIcons.refreshCw,
          onPressed: onRetry,
        ),
      ],
    );
  }
}

class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(3, (i) {
        return Container(
          height: 64,
          margin: const EdgeInsets.only(bottom: 9),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.white06,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.strokeSoft),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.white06,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 110 + i * 18,
                    height: 9,
                    decoration: BoxDecoration(
                      color: AppColors.white12,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 70,
                    height: 7,
                    decoration: BoxDecoration(
                      color: AppColors.white06,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _ScanOrb extends StatefulWidget {
  const _ScanOrb({required this.active, required this.connected});

  final bool active;
  final bool connected;

  @override
  State<_ScanOrb> createState() => _ScanOrbState();
}

class _ScanOrbState extends State<_ScanOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _ScanOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.connected ? AppColors.good : AppColors.amber;
    return SizedBox(
      width: 104,
      height: 104,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _OrbPainter(
              rotation: _controller.value,
              active: widget.active,
              color: color,
            ),
            child: Center(
              child: Icon(
                widget.connected
                    ? LucideIcons.bluetoothConnected
                    : LucideIcons.bluetooth,
                color: color,
                size: 24,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({
    required this.rotation,
    required this.active,
    required this.color,
  });

  final double rotation;
  final bool active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < 3; i++) {
      final radius = 24.0 + i * 13;
      final alpha = active ? 0.22 - i * 0.06 : 0.10 - i * 0.025;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color.withValues(alpha: alpha.clamp(0.02, 1.0)),
      );
    }
    if (active) {
      final rect = Rect.fromCircle(center: center, radius: 38);
      canvas.drawArc(
        rect,
        rotation * math.pi * 2,
        math.pi * 0.62,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: rotation * math.pi * 2,
            endAngle: rotation * math.pi * 2 + math.pi * 0.62,
            colors: [color.withValues(alpha: 0), color],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OrbPainter old) =>
      old.rotation != rotation || old.active != active || old.color != color;
}
