import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_update.dart';

enum UpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  readyToInstall,
  permissionRequired,
  installPrompted,
  error,
}

/// Coordinates update checks, APK downloads, and the platform installer.
class UpdateController extends ChangeNotifier {
  UpdateController({
    required this.service,
    required this.platform,
    required this.currentVersion,
    required this.currentBuildNumber,
    this.prefs,
  });

  static const dismissedVersionKey = 'crema.update.dismissedVersion';
  static const lastCheckKey = 'crema.update.lastCheck';
  static const silentCheckInterval = Duration(minutes: 5);

  final AppUpdateService service;
  final UpdatePlatform platform;
  final SharedPreferences? prefs;

  final String currentVersion;
  final int currentBuildNumber;

  UpdateStatus _status = UpdateStatus.idle;
  UpdateInfo? _availableUpdate;
  double? _progress;
  String? _errorMessage;
  String? _downloadedPath;

  UpdateStatus get status => _status;
  UpdateInfo? get availableUpdate => _availableUpdate;
  double? get progress => _progress;
  String? get errorMessage => _errorMessage;
  String? get downloadedPath => _downloadedPath;

  bool get isAndroid => platform.isAndroid;
  bool get isIOS => platform.isIOS;
  bool get isBusy =>
      _status == UpdateStatus.checking ||
      _status == UpdateStatus.downloading;

  String get releasesPageUrl => service.releasesPageUrl;

  String get currentDisplayVersion {
    if (currentBuildNumber > 0) {
      return '$currentVersion · v$currentBuildNumber';
    }
    return currentVersion;
  }

  bool get shouldAutoPrompt {
    final info = _availableUpdate;
    if (info == null || _status != UpdateStatus.available) return false;
    final dismissed = prefs?.getString(dismissedVersionKey);
    return dismissed != info.versionLabel;
  }

  Future<void> checkForUpdate({
    bool silent = false,
    bool ignoreCache = false,
  }) async {
    if (isBusy) return;
    if (silent && !ignoreCache && _recentlyChecked()) return;

    final previousStatus = _status;
    final previousUpdate = _availableUpdate;
    if (!silent) {
      _status = UpdateStatus.checking;
      _errorMessage = null;
      notifyListeners();
    } else if (_status == UpdateStatus.idle) {
      _status = UpdateStatus.checking;
      notifyListeners();
    }

    try {
      final info = await service.fetchLatest(
        currentVersion: currentVersion,
        currentBuild: currentBuildNumber,
      );
      _availableUpdate = info;
      _status = info == null ? UpdateStatus.upToDate : UpdateStatus.available;
      await prefs?.setInt(
        lastCheckKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (error) {
      if (silent) {
        _availableUpdate = previousUpdate;
        _status = previousUpdate != null
            ? UpdateStatus.available
            : (previousStatus == UpdateStatus.checking
                ? UpdateStatus.idle
                : previousStatus);
      } else {
        _errorMessage = _messageOf(error);
        _status = UpdateStatus.error;
      }
    }
    notifyListeners();
  }

  bool _recentlyChecked() {
    final last = prefs?.getInt(lastCheckKey);
    if (last == null) return false;
    final elapsed = DateTime.now().millisecondsSinceEpoch - last;
    return elapsed >= 0 && elapsed < silentCheckInterval.inMilliseconds;
  }

  /// Downloads the new APK (Android) and opens the system installer.
  ///
  /// On iOS this opens the release page instead, because iOS does not allow
  /// an app to install an unsigned IPA on its own.
  Future<void> downloadAndInstall() async {
    if (isBusy) return;
    final info = _availableUpdate;
    if (info == null) {
      await checkForUpdate();
      return;
    }
    if (!platform.isAndroid || info.apkAsset == null) {
      await openReleasePage();
      return;
    }

    _errorMessage = null;
    _downloadedPath = null;
    _progress = 0;
    _status = UpdateStatus.downloading;
    notifyListeners();

    try {
      final path = await service.downloadApk(info, onProgress: (value) {
        _progress = value;
        notifyListeners();
      });
      _downloadedPath = path;
      _status = UpdateStatus.readyToInstall;
      notifyListeners();
      await installDownloaded();
    } catch (error) {
      _errorMessage = _messageOf(error);
      _status = UpdateStatus.error;
      notifyListeners();
    }
  }

  Future<void> installDownloaded() async {
    final path = _downloadedPath;
    if (path == null) {
      await downloadAndInstall();
      return;
    }
    if (!platform.isAndroid) {
      await openReleasePage();
      return;
    }

    try {
      final result = await platform.installApk(path);
      switch (result) {
        case ApkInstallResult.started:
          _status = UpdateStatus.installPrompted;
        case ApkInstallResult.permissionRequired:
          _status = UpdateStatus.permissionRequired;
        case ApkInstallResult.failed:
          _errorMessage = 'Could not open the Android installer.';
          _status = UpdateStatus.error;
      }
    } catch (error) {
      _errorMessage = _messageOf(error);
      _status = UpdateStatus.error;
    }
    notifyListeners();
  }

  /// Unified retry entry point used by both the update dialog and Settings.
  Future<void> retry() async {
    if (isBusy) return;
    if (_downloadedPath != null && _availableUpdate != null) {
      await installDownloaded();
    } else if (_availableUpdate != null) {
      await downloadAndInstall();
    } else {
      await checkForUpdate();
    }
  }

  Future<void> openInstallPermissionSettings() async {
    if (!platform.isAndroid) return;
    try {
      await platform.openInstallPermissionSettings();
      if (_status == UpdateStatus.permissionRequired) {
        _status = UpdateStatus.readyToInstall;
        notifyListeners();
      }
    } catch (error) {
      _errorMessage = _messageOf(error);
      _status = UpdateStatus.error;
      notifyListeners();
    }
  }

  Future<void> openReleasePage() async {
    final url = _availableUpdate?.releaseUrl ?? releasesPageUrl;
    try {
      await platform.openUrl(url);
    } catch (error) {
      _errorMessage = _messageOf(error);
      _status = UpdateStatus.error;
      notifyListeners();
    }
  }

  Future<void> dismissPrompt() async {
    final label = _availableUpdate?.versionLabel;
    if (label != null) {
      await prefs?.setString(dismissedVersionKey, label);
    }
    notifyListeners();
  }

  String _messageOf(Object error) {
    if (error is UpdateException) return error.message;
    return error.toString();
  }
}
