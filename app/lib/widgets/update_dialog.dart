import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../l10n/localization.dart';
import '../state/update_controller.dart';
import '../theme/app_theme.dart';
import 'glass_card.dart';

Future<void> showUpdateDialog(BuildContext context, UpdateController update) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _UpdateDialog(update: update),
  );
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.update});

  final UpdateController update;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: update,
      builder: (context, _) {
        final s = context.strings;
        final status = update.status;
        final info = update.availableUpdate;
        final version = info?.versionLabel ?? '';
        final percent = ((update.progress ?? 0) * 100).round();

        Widget content;
        List<Widget> actions;

        switch (status) {
          case UpdateStatus.available:
            final size = _formatBytes(info?.apkSize);
            final rawNotes = info?.notes.trim() ?? '';
            final displayNotes = rawNotes.isEmpty
                ? s.updateNoNotes
                : _formatReleaseNotes(rawNotes);
            final titleText = info?.title.trim() ?? '';

            content = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          s.updateAvailableSubtitle(version),
                          style: AppType.bodySoft,
                        ),
                      ),
                      if (update.isAndroid && size != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white06,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.stroke),
                          ),
                          child: Text(
                            size,
                            style: AppType.caption.copyWith(
                              fontSize: 10.5,
                              color: AppColors.textSecondary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (titleText.isNotEmpty && titleText != version) ...[
                    const SizedBox(height: 8),
                    Text(
                      titleText,
                      style: AppType.body.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.cream,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SectionLabel(s.updateWhatsNewLabel),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bg.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: SingleChildScrollView(
                        key: const ValueKey('update-dialog-notes'),
                        physics: const BouncingScrollPhysics(),
                        child: Text(
                          displayNotes,
                          style: AppType.caption.copyWith(
                            fontSize: 12.5,
                            height: 1.5,
                            color: AppColors.cream.withValues(alpha: 0.9),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    update.isAndroid ? s.updateAndroidNote : s.updateIOSNote,
                    style: AppType.caption.copyWith(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            );
            actions = [
              TextButton(
                key: const ValueKey('update-dialog-later'),
                onPressed: () {
                  update.dismissPrompt();
                  Navigator.pop(context);
                },
                child: Text(
                  s.updateLater,
                  style: AppType.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              FilledButton.icon(
                key: const ValueKey('update-dialog-primary'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.amber,
                  foregroundColor: const Color(0xFF231505),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  update.isAndroid
                      ? LucideIcons.download
                      : LucideIcons.externalLink,
                  size: 16,
                ),
                onPressed: () {
                  if (update.isAndroid) {
                    update.downloadAndInstall();
                  } else {
                    Navigator.pop(context);
                    update.openReleasePage();
                  }
                },
                label: Text(
                  update.isAndroid
                      ? s.updateDownloadButton(version)
                      : s.updateOpenReleaseButton,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: const Color(0xFF231505),
                  ),
                ),
              ),
            ];
          case UpdateStatus.downloading:
            content = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.updateDownloading(percent.toDouble()),
                  style: AppType.bodySoft,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    key: const ValueKey('update-dialog-progress'),
                    value: update.progress?.clamp(0.0, 1.0).toDouble(),
                    minHeight: 6,
                    backgroundColor: AppColors.white12,
                    valueColor: const AlwaysStoppedAnimation(AppColors.amber),
                  ),
                ),
              ],
            );
            actions = [
              TextButton(
                key: const ValueKey('update-dialog-hide'),
                onPressed: () => Navigator.pop(context),
                child: Text(
                  s.updateHide,
                  style: AppType.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ];
          case UpdateStatus.permissionRequired:
            content = Text(
              s.updatePermissionRequired,
              style: AppType.bodySoft,
            );
            actions = [
              TextButton(
                key: const ValueKey('update-dialog-close'),
                onPressed: () => Navigator.pop(context),
                child: Text(
                  s.updateClose,
                  style: AppType.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('update-dialog-primary'),
                onPressed: update.openInstallPermissionSettings,
                child: Text(
                  s.updateOpenSettingsButton,
                  style: AppType.body.copyWith(color: AppColors.amberSoft),
                ),
              ),
            ];
          case UpdateStatus.readyToInstall:
            content = Text(
              s.updateReadyToInstall,
              style: AppType.bodySoft,
            );
            actions = [
              TextButton(
                key: const ValueKey('update-dialog-close'),
                onPressed: () => Navigator.pop(context),
                child: Text(
                  s.updateClose,
                  style: AppType.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('update-dialog-primary'),
                onPressed: update.installDownloaded,
                child: Text(
                  s.updateInstallButton,
                  style: AppType.body.copyWith(color: AppColors.amberSoft),
                ),
              ),
            ];
          case UpdateStatus.installPrompted:
            content = Text(
              s.updateInstallPrompted,
              style: AppType.bodySoft,
            );
            actions = [
              TextButton(
                key: const ValueKey('update-dialog-close'),
                onPressed: () => Navigator.pop(context),
                child: Text(
                  s.updateClose,
                  style: AppType.body.copyWith(color: AppColors.amberSoft),
                ),
              ),
            ];
          case UpdateStatus.error:
            content = Text(
              s.updateError(update.errorMessage ?? ''),
              style: AppType.bodySoft.copyWith(color: AppColors.bad),
            );
            actions = [
              TextButton(
                key: const ValueKey('update-dialog-close'),
                onPressed: () => Navigator.pop(context),
                child: Text(
                  s.updateClose,
                  style: AppType.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('update-dialog-primary'),
                onPressed: update.retry,
                child: Text(
                  s.updateRetry,
                  style: AppType.body.copyWith(color: AppColors.amberSoft),
                ),
              ),
            ];
          case UpdateStatus.idle:
          case UpdateStatus.checking:
          case UpdateStatus.upToDate:
            content = Text(
              status == UpdateStatus.checking
                  ? s.updateChecking
                  : s.updateUpToDate,
              style: AppType.bodySoft,
            );
            actions = [
              TextButton(
                key: const ValueKey('update-dialog-close'),
                onPressed: () => Navigator.pop(context),
                child: Text(
                  s.updateClose,
                  style: AppType.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ];
        }

        return AlertDialog(
          key: const ValueKey('update-dialog'),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.strokeStrong),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          actionsPadding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppColors.amber.withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  LucideIcons.sparkles,
                  size: 18,
                  color: AppColors.amberSoft,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  status == UpdateStatus.available
                      ? s.updateAvailableTitle(version)
                      : s.sectionUpdates,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.h3.copyWith(fontSize: 18),
                ),
              ),
            ],
          ),
          content: content,
          actions: actions,
        );
      },
    );
  }
}

/// Converts GitHub release markdown into clean, readable plain lines for the
/// compact update popup without pulling in a heavy markdown dependency.
String _formatReleaseNotes(String markdown) {
  final lines = markdown.replaceAll('\r\n', '\n').split('\n');
  final output = <String>[];
  for (final rawLine in lines) {
    var line = rawLine.trim();
    if (line.isEmpty) {
      if (output.isNotEmpty && output.last.isNotEmpty) {
        output.add('');
      }
      continue;
    }
    if (RegExp(r'^-{3,}$').hasMatch(line)) continue;
    line = line
        .replaceFirst(RegExp(r'^#{1,6}\s+'), '')
        .replaceFirst(RegExp(r'^>\s*'), '')
        .replaceFirst(RegExp(r'^[-*]\s+'), '• ')
        .replaceAll('**', '')
        .replaceAll('`', '');
    output.add(line);
  }
  while (output.isNotEmpty && output.last.isEmpty) {
    output.removeLast();
  }
  return output.join('\n');
}

String? _formatBytes(int? bytes) {
  if (bytes == null || bytes <= 0) return null;
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1)} MB';
}
