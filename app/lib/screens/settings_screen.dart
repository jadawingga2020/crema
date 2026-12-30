import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../l10n/app_language.dart';
import '../l10n/localization.dart';
import '../services/ble/scale_controller.dart';
import '../services/shot_repository.dart';
import '../services/voice_assistant.dart';
import '../state/brew_controller.dart';
import '../state/update_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import 'connect_sheet.dart';
import 'profile_sheet.dart';
import 'recipe_sheet.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scale = context.watch<ScaleController>();
    final brew = context.watch<BrewController>();
    final repo = context.watch<ShotRepository>();
    final voice = context.watch<VoiceAssistant?>();
    final update = context.watch<UpdateController?>();
    final s = context.strings;
    final locale = LocaleScope.maybeOf(context);

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          110 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.settingsTitle, style: AppType.h1.copyWith(fontSize: 34)),
            const SizedBox(height: 4),
            Text(s.settingsSubtitle, style: AppType.bodySoft),
            const SizedBox(height: 20),
            SectionLabel(s.sectionScale),
            const SizedBox(height: 9),
            GlassCard(
              padding: const EdgeInsets.all(16),
              radius: 20,
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: _statusColor(scale.status)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: _statusColor(scale.status)
                                .withValues(alpha: 0.22),
                          ),
                        ),
                        child: Icon(
                          scale.status == ScaleStatus.connected
                              ? LucideIcons.bluetoothConnected
                              : scale.status == ScaleStatus.demo
                              ? LucideIcons.sparkles
                              : LucideIcons.bluetoothOff,
                          size: 19,
                          color: _statusColor(scale.status),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              scale.status == ScaleStatus.demo
                                  ? s.demoScale
                                  : scale.deviceName ?? s.noScaleConnected,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body.copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              scale.status == ScaleStatus.connected
                                  ? s.connectedNotifications
                                  : scale.status == ScaleStatus.demo
                                  ? s.simulatedData
                                  : scale.hasBoundScale
                                  ? s.pairedScaleBody(
                                      scale.boundDeviceName ??
                                          scale.boundDeviceId ??
                                          s.scaleFallback,
                                    )
                                  : s.connectIcomonScale,
                              style: AppType.caption.copyWith(
                                fontSize: 10.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionPill(
                          label: scale.status == ScaleStatus.connected
                              ? s.manage
                              : s.connectScaleShort,
                          icon: LucideIcons.bluetooth,
                          onTap: () => showConnectSheet(context),
                        ),
                      ),
                      if (scale.status == ScaleStatus.connected) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ActionPill(
                            label: s.disconnect,
                            icon: LucideIcons.bluetoothOff,
                            onTap: scale.disconnect,
                            destructive: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.sparkles,
                        size: 15,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          s.demoMode,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.caption.copyWith(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Switch.adaptive(
                        value: scale.status == ScaleStatus.demo,
                        onChanged: (value) async {
                          if (value) {
                            if (scale.status == ScaleStatus.connected) {
                              await scale.disconnect();
                            }
                            scale.enableDemo();
                          } else {
                            scale.exitDemo();
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SectionLabel(s.sectionBrewing),
            const SizedBox(height: 9),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              radius: 20,
              child: Column(
                children: [
                  _SettingsRow(
                    icon: LucideIcons.coffee,
                    title: s.defaultRecipe,
                    subtitle: s.recipeSummary(
                      brew.dose,
                      brew.ratio,
                      brew.target,
                    ),
                    trailing: const Icon(
                      LucideIcons.chevronRight,
                      size: 17,
                      color: AppColors.textMuted,
                    ),
                    onTap: () => showRecipeSheet(context),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    key: const ValueKey('settings-countdown-row'),
                    icon: LucideIcons.timer,
                    title: s.countdownSettingTitle,
                    subtitle: s.countdownSettingSubtitle,
                    trailing: _ChoiceSelector<int>(
                      options: BrewController.countdownChoices,
                      selected: brew.countdownSeconds,
                      labelOf: (v) => s.countdownOption(v),
                      keyOf: (v) => 'countdown-option-$v',
                      onSelected: brew.setCountdownSeconds,
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    key: const ValueKey('settings-first-drip-row'),
                    icon: LucideIcons.scale,
                    title: s.firstDripSettingTitle,
                    subtitle: s.firstDripSettingSubtitle,
                    trailing: _ChoiceSelector<double>(
                      options: BrewController.firstDripChoices,
                      selected: brew.firstDripThreshold,
                      labelOf: (v) => s.thresholdOption(v),
                      keyOf: (v) => 'first-drip-option-${v.toStringAsFixed(1)}',
                      onSelected: brew.setFirstDripThreshold,
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: LucideIcons.waves,
                    title: s.autoFinish,
                    subtitle: s.autoFinishSubtitle,
                    trailing: Switch.adaptive(
                      value: brew.autoFinish,
                      onChanged: brew.setAutoFinish,
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: LucideIcons.target,
                    title: s.autoStopTarget,
                    subtitle: s.autoStopTargetSubtitle,
                    trailing: Switch.adaptive(
                      value: brew.autoStop,
                      onChanged: brew.setAutoStop,
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: LucideIcons.zap,
                    title: s.haptics,
                    subtitle: s.hapticsSubtitle,
                    trailing: Switch.adaptive(
                      value: brew.haptics,
                      onChanged: brew.setHaptics,
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    key: const ValueKey('settings-profile-row'),
                    icon: LucideIcons.flaskConical,
                    title: s.profileTitle,
                    subtitle: s.profileSummary(
                      brew.profile.mainExtraction.target,
                      brew.profile.mainExtraction.minSeconds,
                      brew.profile.mainExtraction.maxSeconds,
                    ),
                    trailing: const Icon(
                      LucideIcons.chevronRight,
                      size: 17,
                      color: AppColors.textMuted,
                    ),
                    onTap: () => showProfileSheet(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (voice != null) ...[
              SectionLabel(s.sectionVoice),
              const SizedBox(height: 9),
              _VoiceAssistantCard(voice: voice),
              const SizedBox(height: 20),
            ],
            SectionLabel(s.sectionLanguage),
            const SizedBox(height: 9),
            _LanguageCard(
              language: locale?.language ?? AppLanguage.en,
              onChanged: locale == null
                  ? null
                  : (language) => locale.setLanguage(language),
            ),
            if (update != null) ...[
              const SizedBox(height: 20),
              SectionLabel(s.sectionUpdates),
              const SizedBox(height: 9),
              _UpdateCard(update: update),
            ],
            const SizedBox(height: 20),
            SectionLabel(s.sectionData),
            const SizedBox(height: 9),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              radius: 20,
              child: Column(
                children: [
                  _SettingsRow(
                    icon: LucideIcons.refreshCw,
                    title: s.restoreSamples,
                    subtitle: s.restoreSamplesSubtitle,
                    onTap: () async {
                      await repo.restoreDemo();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.sampleHistoryRestored)),
                        );
                      }
                    },
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: LucideIcons.trash2,
                    title: s.clearHistory,
                    subtitle: s.shotsStored(repo.shots.length),
                    destructive: true,
                    onTap: () => _confirmClear(context, repo),
                  ),
                ],
              ),
            ),
            if (scale.lastFrameHex != null) ...[
              const SizedBox(height: 20),
              SectionLabel(s.diagnostics),
              const SizedBox(height: 9),
              _DiagnosticsCard(scale: scale),
            ],
            const SizedBox(height: 24),
            Center(
              child: Column(
                children: [
                  _AppVersionLabel(update: update),
                  const SizedBox(height: 3),
                  Text(
                    s.builtFor,
                    style: AppType.caption.copyWith(
                      fontSize: 10.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    s.notAffiliated,
                    style: AppType.caption.copyWith(
                      fontSize: 10,
                      color: AppColors.textMuted.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.connected:
        return AppColors.good;
      case ScaleStatus.demo:
        return AppColors.amber;
      case ScaleStatus.connecting:
        return AppColors.warn;
      case ScaleStatus.disconnected:
        return AppColors.textMuted;
    }
  }

  Future<void> _confirmClear(BuildContext context, ShotRepository repo) async {
    final s = context.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(s.clearHistoryTitle, style: AppType.h3),
        content: Text(s.clearHistoryBody, style: AppType.bodySoft),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              s.cancel,
              style: AppType.body.copyWith(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              s.clear,
              style: AppType.body.copyWith(color: AppColors.bad),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await repo.clear();
    }
  }
}

class _AppVersionLabel extends StatefulWidget {
  const _AppVersionLabel({this.update});

  final UpdateController? update;

  @override
  State<_AppVersionLabel> createState() => _AppVersionLabelState();
}

class _AppVersionLabelState extends State<_AppVersionLabel> {
  String? _loadedLabel;

  @override
  void initState() {
    super.initState();
    if (widget.update == null) {
      PackageInfo.fromPlatform().then((info) {
        if (!mounted) return;
        final build = info.buildNumber.isEmpty ? '' : ' · v${info.buildNumber}';
        setState(() => _loadedLabel = 'Crema ${info.version}$build');
      }).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.update != null
        ? 'Crema ${widget.update!.currentDisplayVersion}'
        : (_loadedLabel ?? 'Crema');
    return Text(text, style: AppType.caption.copyWith(fontSize: 11));
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 17,
                color: destructive ? AppColors.bad : AppColors.textMuted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppType.body.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: destructive ? AppColors.bad : AppColors.cream,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppType.caption.copyWith(
                        fontSize: 10.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.only(left: 44),
      color: AppColors.strokeSoft,
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = destructive ? AppColors.bad : AppColors.textSecondary;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: destructive
                ? AppColors.bad.withValues(alpha: 0.08)
                : AppColors.white06,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: destructive
                  ? AppColors.bad.withValues(alpha: 0.22)
                  : AppColors.stroke,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.caption.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({required this.language, this.onChanged});

  final AppLanguage language;
  final ValueChanged<AppLanguage>? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(15, 13, 12, 13),
      radius: 20,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: AppColors.amber.withValues(alpha: 0.18),
              ),
            ),
            child: const Icon(
              LucideIcons.languages,
              size: 17,
              color: AppColors.amberSoft,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.languageTitle,
                  style: AppType.body.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.languageSubtitle,
                  style: AppType.caption.copyWith(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            height: 34,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.white06,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppColors.strokeSoft),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LanguageOption(
                  label: 'EN',
                  selected: language == AppLanguage.en,
                  onTap: onChanged == null
                      ? null
                      : () => onChanged!(AppLanguage.en),
                ),
                _LanguageOption(
                  label: 'ไทย',
                  selected: language == AppLanguage.th,
                  onTap: onChanged == null
                      ? null
                      : () => onChanged!(AppLanguage.th),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.label,
    required this.selected,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.amber.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: AppType.caption.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.amberSoft : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _ChoiceSelector<T> extends StatelessWidget {
  const _ChoiceSelector({
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.keyOf,
    required this.onSelected,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final String Function(T) keyOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.white06,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.strokeSoft),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            GestureDetector(
              key: ValueKey(keyOf(option)),
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(option),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: option == selected
                      ? AppColors.amber.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: option == selected
                        ? AppColors.amber.withValues(alpha: 0.3)
                        : Colors.transparent,
                  ),
                ),
                child: Text(
                  labelOf(option),
                  style: AppType.caption.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: option == selected
                        ? AppColors.amberSoft
                        : AppColors.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VoiceAssistantCard extends StatelessWidget {
  const _VoiceAssistantCard({required this.voice});

  final VoiceAssistant voice;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final enabled = voice.enabled;
    final events = <(VoiceEvent, String)>[
      (VoiceEvent.start, s.voiceEventStart),
      (VoiceEvent.preInfusion, s.voiceEventPreInfusion),
      (VoiceEvent.firstDrip, s.voiceEventFirstDrip),
      (VoiceEvent.stop, s.voiceEventStop),
      (VoiceEvent.saved, s.voiceEventSaved),
    ];

    return GlassCard(
      key: const ValueKey('settings-voice-card'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsRow(
            key: const ValueKey('settings-voice-enabled-row'),
            icon: LucideIcons.volume2,
            title: s.voiceTitle,
            subtitle: voice.selectedVoiceName != null
                ? s.voiceSelectedLabel(voice.selectedVoiceName!)
                : s.voiceSubtitle,
            trailing: Switch.adaptive(
              key: const ValueKey('settings-voice-enabled-switch'),
              value: enabled,
              onChanged: voice.setEnabled,
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: enabled
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            sizeCurve: Curves.easeOutCubic,
            secondChild: const SizedBox.shrink(),
            firstChild: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _RowDivider(),
                _SettingsRow(
            key: const ValueKey('settings-voice-language-row'),
            icon: LucideIcons.languages,
            title: s.voiceLanguageTitle,
            subtitle: voice.selectedVoiceName ?? s.voiceDefaultLabel,
            trailing: _ChoiceSelector<AppLanguage>(
              options: const [AppLanguage.th, AppLanguage.en],
              selected: voice.language,
              labelOf: (lang) => lang == AppLanguage.th ? 'ไทย' : 'EN',
              keyOf: (lang) => 'voice-lang-${lang.code}',
              onSelected: voice.setLanguage,
            ),
          ),
          const _RowDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 10, 15, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.gauge,
                      size: 17,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.voiceRateTitle,
                        style: AppType.body.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      '${voice.rate.toStringAsFixed(2)}×',
                      style: AppType.caption.copyWith(
                        color: AppColors.amberSoft,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.amber,
                    inactiveTrackColor: AppColors.white12,
                    thumbColor: AppColors.amberSoft,
                    overlayColor: AppColors.amber.withValues(alpha: 0.16),
                    trackHeight: 3,
                  ),
                  child: Slider(
                    key: const ValueKey('settings-voice-rate-slider'),
                    value: voice.rate,
                    min: VoiceAssistant.minRate,
                    max: VoiceAssistant.maxRate,
                    divisions: 16,
                    onChanged: voice.setRate,
                  ),
                ),
              ],
            ),
          ),
          const _RowDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 10, 15, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.volume1,
                      size: 17,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.voiceVolumeTitle,
                        style: AppType.body.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      '${(voice.volume * 100).round()}%',
                      style: AppType.caption.copyWith(
                        color: AppColors.amberSoft,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.amber,
                    inactiveTrackColor: AppColors.white12,
                    thumbColor: AppColors.amberSoft,
                    overlayColor: AppColors.amber.withValues(alpha: 0.16),
                    trackHeight: 3,
                  ),
                  child: Slider(
                    key: const ValueKey('settings-voice-volume-slider'),
                    value: voice.volume,
                    min: 0.0,
                    max: 1.0,
                    divisions: 10,
                    onChanged: voice.setVolume,
                  ),
                ),
              ],
            ),
          ),
          const _RowDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 12, 15, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.voiceEventsLabel, style: AppType.label),
                const SizedBox(height: 8),
                for (final entry in events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.$2,
                                style: AppType.body.copyWith(
                                  fontSize: 13,
                                  color: enabled
                                      ? AppColors.cream
                                      : AppColors.textMuted,
                                ),
                              ),
                              Text(
                                voice.phraseFor(entry.$1),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.caption.copyWith(
                                  fontSize: 10,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          key: ValueKey('voice-event-${entry.$1.name}'),
                          value: voice.isEventEnabled(entry.$1),
                          onChanged: (value) =>
                              voice.setEventEnabled(entry.$1, value),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.voiceRecipeAlertsTitle,
                            style: AppType.body.copyWith(
                              fontSize: 13,
                              color: enabled
                                  ? AppColors.cream
                                  : AppColors.textMuted,
                            ),
                          ),
                          Text(
                            s.voiceRecipeAlertsSubtitle,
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
                    Switch.adaptive(
                      key: const ValueKey('voice-recipe-alerts-switch'),
                      value: voice.recipeAlertsEnabled,
                      onChanged: voice.setRecipeAlertsEnabled,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _ActionPill(
                  key: const ValueKey('settings-voice-test-button'),
                  label: s.voiceTestButton,
                  icon: LucideIcons.play,
                  onTap: () async {
                    final ok = await voice.speakTest();
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.voiceTestFailed)),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdateCard extends StatelessWidget {
  const _UpdateCard({required this.update});

  final UpdateController update;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final status = update.status;
    final info = update.availableUpdate;
    final version = info?.versionLabel;
    final percent = ((update.progress ?? 0) * 100).round();

    String title;
    String subtitle;
    String? note;
    Color titleColor = AppColors.cream;

    switch (status) {
      case UpdateStatus.idle:
        title = s.updateCurrentVersion(update.currentDisplayVersion);
        subtitle = update.isAndroid ? s.updateAndroidNote : s.updateIOSNote;
      case UpdateStatus.checking:
        title = s.updateChecking;
        subtitle = s.updateCurrentVersion(update.currentDisplayVersion);
      case UpdateStatus.upToDate:
        title = s.updateUpToDate;
        subtitle = s.updateCurrentVersion(update.currentDisplayVersion);
      case UpdateStatus.available:
        title = s.updateAvailableTitle(version ?? '');
        subtitle = s.updateAvailableSubtitle(version ?? '');
        titleColor = AppColors.amberSoft;
        final size = _formatUpdateBytes(info?.apkSize);
        if (update.isAndroid) {
          note = size == null
              ? s.updateAndroidNote
              : '${s.updateSize(size)} · ${s.updateAndroidNote}';
        } else {
          note = s.updateIOSNote;
        }
      case UpdateStatus.downloading:
        title = s.updateDownloading(percent.toDouble());
        subtitle = s.updateAvailableSubtitle(version ?? '');
        titleColor = AppColors.amberSoft;
      case UpdateStatus.readyToInstall:
        title = s.updateReadyToInstall;
        subtitle = s.updateAvailableSubtitle(version ?? '');
        titleColor = AppColors.amberSoft;
      case UpdateStatus.permissionRequired:
        title = s.updatePermissionRequired;
        subtitle = s.updateAvailableSubtitle(version ?? '');
        titleColor = AppColors.warn;
      case UpdateStatus.installPrompted:
        title = s.updateInstallPrompted;
        subtitle = s.updateAvailableSubtitle(version ?? '');
        titleColor = AppColors.good;
      case UpdateStatus.error:
        title = s.updateError(update.errorMessage ?? '');
        subtitle = s.updateCurrentVersion(update.currentDisplayVersion);
        titleColor = AppColors.bad;
    }

    return GlassCard(
      key: const ValueKey('settings-update-card'),
      padding: const EdgeInsets.all(15),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppColors.amber.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  LucideIcons.refreshCw,
                  size: 17,
                  color: AppColors.amberSoft,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppType.body.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppType.caption.copyWith(
                        fontSize: 10.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    if (note != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        note,
                        style: AppType.caption.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (status == UpdateStatus.downloading) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                key: const ValueKey('settings-update-progress'),
                value: update.progress?.clamp(0.0, 1.0).toDouble(),
                minHeight: 6,
                backgroundColor: AppColors.white12,
                valueColor: const AlwaysStoppedAnimation(AppColors.amber),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _UpdateAction(update: update),
        ],
      ),
    );
  }
}

class _UpdateAction extends StatelessWidget {
  const _UpdateAction({required this.update});

  final UpdateController update;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final status = update.status;
    final version = update.availableUpdate?.versionLabel ?? '';
    final percent = ((update.progress ?? 0) * 100).round();

    switch (status) {
      case UpdateStatus.idle:
      case UpdateStatus.upToDate:
        return _ActionPill(
          key: const ValueKey('settings-update-primary'),
          label: s.updateCheckButton,
          icon: LucideIcons.refreshCw,
          onTap: update.checkForUpdate,
        );
      case UpdateStatus.error:
        return _ActionPill(
          key: const ValueKey('settings-update-primary'),
          label: s.updateRetry,
          icon: LucideIcons.refreshCw,
          onTap: update.retry,
        );
      case UpdateStatus.checking:
        return _ActionPill(
          key: const ValueKey('settings-update-primary'),
          label: s.updateChecking,
          icon: LucideIcons.refreshCw,
          onTap: null,
        );
      case UpdateStatus.available:
        return _ActionPill(
          key: const ValueKey('settings-update-primary'),
          label: update.isAndroid
              ? s.updateDownloadButton(version)
              : s.updateOpenReleaseButton,
          icon: LucideIcons.download,
          onTap: update.isAndroid
              ? update.downloadAndInstall
              : update.openReleasePage,
        );
      case UpdateStatus.downloading:
        return _ActionPill(
          key: const ValueKey('settings-update-primary'),
          label: s.updateDownloading(percent.toDouble()),
          icon: LucideIcons.download,
          onTap: null,
        );
      case UpdateStatus.readyToInstall:
        return _ActionPill(
          key: const ValueKey('settings-update-primary'),
          label: s.updateInstallButton,
          icon: LucideIcons.download,
          onTap: update.installDownloaded,
        );
      case UpdateStatus.permissionRequired:
        return _ActionPill(
          key: const ValueKey('settings-update-primary'),
          label: s.updateOpenSettingsButton,
          icon: LucideIcons.download,
          onTap: update.openInstallPermissionSettings,
        );
      case UpdateStatus.installPrompted:
        return _ActionPill(
          key: const ValueKey('settings-update-primary'),
          label: s.updateCheckButton,
          icon: LucideIcons.refreshCw,
          onTap: update.checkForUpdate,
        );
    }
  }
}

String? _formatUpdateBytes(int? bytes) {
  if (bytes == null || bytes <= 0) return null;
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1)} MB';
}

class _DiagnosticsCard extends StatelessWidget {
  const _DiagnosticsCard({required this.scale});

  final ScaleController scale;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      padding: const EdgeInsets.all(15),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(s.lastPacket, style: AppType.label),
              const Spacer(),
              IconButton(
                tooltip: s.lastPacket,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                onPressed: scale.lastFrameHex == null
                    ? null
                    : () async {
                        final hex = scale.lastFrameHex;
                        if (hex == null) return;
                        await Clipboard.setData(ClipboardData(text: hex));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(s.packetCopied)),
                          );
                        }
                      },
                icon: const Icon(
                  LucideIcons.copy,
                  size: 15,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          SelectableText(
            scale.lastFrameHex ?? '—',
            style: AppType.caption.copyWith(
              fontFamily: 'monospace',
              fontSize: 10.5,
              color: AppColors.textSecondary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            s.unitState(scale.lastUnit, scale.stable),
            style: AppType.caption.copyWith(
              fontSize: 9.5,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
