import 'package:flutter/material.dart';

import '../l10n/localization.dart';
import '../state/update_controller.dart';
import '../theme/app_theme.dart';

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
            content = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.updateAvailableSubtitle(version),
                  style: AppType.bodySoft,
                ),
                if (update.isAndroid && size != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    s.updateSize(size),
                    style: AppType.caption.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  update.isAndroid ? s.updateAndroidNote : s.updateIOSNote,
                  style: AppType.caption.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ],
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
              TextButton(
                key: const ValueKey('update-dialog-primary'),
                onPressed: () {
                  if (update.isAndroid) {
                    update.downloadAndInstall();
                  } else {
                    Navigator.pop(context);
                    update.openReleasePage();
                  }
                },
                child: Text(
                  update.isAndroid
                      ? s.updateDownloadButton(version)
                      : s.updateOpenReleaseButton,
                  style: AppType.body.copyWith(color: AppColors.amberSoft),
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
                onPressed: update.downloadAndInstall,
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            status == UpdateStatus.available
                ? s.updateAvailableTitle(version)
                : s.sectionUpdates,
            style: AppType.h3,
          ),
          content: content,
          actions: actions,
        );
      },
    );
  }
}

String? _formatBytes(int? bytes) {
  if (bytes == null || bytes <= 0) return null;
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1)} MB';
}
