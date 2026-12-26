import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Default GitHub repository that hosts Crema releases.
const cremaUpdateOwner = 'jadawingga2020';
const cremaUpdateRepo = 'crema';

/// A single downloadable file attached to a GitHub release.
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
    this.sha256,
  });

  final String name;
  final String downloadUrl;
  final int sizeBytes;
  final String? sha256;
}

/// A published release that may contain an update for Crema.
class UpdateInfo {
  const UpdateInfo({
    required this.versionLabel,
    required this.title,
    required this.notes,
    required this.releaseUrl,
    required this.tagName,
    this.buildNumber,
    this.semanticVersion,
    this.apkAsset,
    this.ipaAsset,
    this.publishedAt,
  });

  /// Short version label shown in the UI, e.g. `v25` or `1.23.0`.
  final String versionLabel;
  final String title;
  final String notes;
  final String releaseUrl;
  final String tagName;

  /// Build number parsed from the tag or APK filename, when available.
  final int? buildNumber;

  /// Semantic version parsed from the tag or release title, when available.
  final List<int>? semanticVersion;

  final ReleaseAsset? apkAsset;
  final ReleaseAsset? ipaAsset;
  final DateTime? publishedAt;

  String? get apkUrl => apkAsset?.downloadUrl;
  String? get apkName => apkAsset?.name;
  int? get apkSize => apkAsset?.sizeBytes;
  String? get sha256 => apkAsset?.sha256;

  static UpdateInfo? fromGitHub(Map<String, dynamic> json) {
    final tagName = (json['tag_name'] as String? ?? '').trim();
    final title = (json['name'] as String? ?? '').trim();
    final htmlUrl = (json['html_url'] as String? ?? '').trim();
    if (tagName.isEmpty && title.isEmpty) return null;

    final assets = <ReleaseAsset>[];
    final rawAssets = json['assets'];
    if (rawAssets is List) {
      for (final raw in rawAssets) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final name = (map['name'] as String? ?? '').trim();
        final url = (map['browser_download_url'] as String? ?? '').trim();
        if (name.isEmpty || url.isEmpty) continue;
        final size = map['size'] is num ? (map['size'] as num).toInt() : 0;
        assets.add(
          ReleaseAsset(
            name: name,
            downloadUrl: url,
            sizeBytes: size,
            sha256: _parseSha256(map['digest'] as String?),
          ),
        );
      }
    }

    final apk = _pickApk(assets);
    final ipa = _firstAsset(assets, '.ipa');

    final versionLabel = tagName.isNotEmpty ? tagName : title;
    final semanticVersion = parseSemanticVersion(tagName) ??
        parseSemanticVersion(title);
    final buildNumber = _parseBuildNumber(tagName) ??
        (apk == null ? null : _parseBuildNumber(apk.name)) ??
        _parseBuildNumber(title);

    final publishedAt = DateTime.tryParse(
      json['published_at'] as String? ?? '',
    );

    return UpdateInfo(
      versionLabel: versionLabel,
      title: title.isNotEmpty ? title : versionLabel,
      notes: (json['body'] as String? ?? '').trim(),
      releaseUrl: htmlUrl.isNotEmpty
          ? htmlUrl
          : 'https://github.com/$cremaUpdateOwner/$cremaUpdateRepo/releases/latest',
      tagName: tagName,
      buildNumber: buildNumber,
      semanticVersion: semanticVersion,
      apkAsset: apk,
      ipaAsset: ipa,
      publishedAt: publishedAt,
    );
  }

  static ReleaseAsset? _firstAsset(List<ReleaseAsset> assets, String ext) {
    for (final asset in assets) {
      if (asset.name.toLowerCase().endsWith(ext)) return asset;
    }
    return null;
  }

  static ReleaseAsset? _pickApk(List<ReleaseAsset> assets) {
    final apks = assets
        .where((asset) => asset.name.toLowerCase().endsWith('.apk'))
        .toList();
    if (apks.isEmpty) return null;
    for (final asset in apks) {
      if (asset.name.toLowerCase().contains('universal')) return asset;
    }
    for (final asset in apks) {
      if (asset.name.toLowerCase().contains('arm64')) return asset;
    }
    return apks.first;
  }

  static String? _parseSha256(String? digest) {
    if (digest == null) return null;
    final value = digest.trim().toLowerCase();
    if (value.startsWith('sha256:')) {
      final hex = value.substring(7);
      if (RegExp(r'^[a-f0-9]{64}$').hasMatch(hex)) return hex;
      return null;
    }
    return RegExp(r'^[a-f0-9]{64}$').hasMatch(value) ? value : null;
  }
}

/// Parses `24`, `v24`, or `1.23.0` into a semantic version list.
List<int>? parseSemanticVersion(String value) {
  final match = RegExp(r'(\d+)\.(\d+)\.(\d+)').firstMatch(value);
  if (match == null) return null;
  return [
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  ];
}

int? _parseBuildNumber(String value) {
  final trimmed = value.trim();
  final tagged = RegExp(r'^[vV]?(\d+)$').firstMatch(trimmed);
  if (tagged != null) return int.tryParse(tagged.group(1)!);
  final named = RegExp(r'[-_ ][vV](\d+)(?:\D|$)').firstMatch(trimmed);
  if (named != null) return int.tryParse(named.group(1)!);
  return null;
}

int _compareSemantic(List<int> a, List<int> b) {
  final length = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < length; i++) {
    final av = i < a.length ? a[i] : 0;
    final bv = i < b.length ? b[i] : 0;
    if (av != bv) return av.compareTo(bv);
  }
  return 0;
}

/// Returns true when [info] is newer than the running app version.
bool isNewerRelease(
  UpdateInfo info, {
  required String currentVersion,
  required int currentBuild,
}) {
  if (info.buildNumber != null && currentBuild > 0) {
    if (info.buildNumber != currentBuild) {
      return info.buildNumber! > currentBuild;
    }
    return false;
  }

  final candidate = info.semanticVersion ?? parseSemanticVersion(info.versionLabel);
  final current = parseSemanticVersion(currentVersion);
  if (candidate != null && current != null) {
    return _compareSemantic(candidate, current) > 0;
  }
  return false;
}

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Downloads and verifies an APK, reporting progress from 0.0 to 1.0.
class AppUpdateService {
  AppUpdateService({
    http.Client? client,
    this.owner = cremaUpdateOwner,
    this.repo = cremaUpdateRepo,
    Future<Directory> Function()? tempDirectoryProvider,
  }) : _client = client ?? http.Client(),
       _tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory;

  final http.Client _client;
  final String owner;
  final String repo;
  final Future<Directory> Function() _tempDirectoryProvider;

  String get releasesPageUrl => 'https://github.com/$owner/$repo/releases/latest';

  Future<UpdateInfo?> fetchLatest({
    required String currentVersion,
    required int currentBuild,
  }) async {
    final uri = Uri.parse(
      'https://api.github.com/repos/$owner/$repo/releases/latest',
    );
    final response = await _client
        .get(
          uri,
          headers: {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'Crema/$currentVersion',
          },
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw UpdateException(
        'Update server returned HTTP ${response.statusCode}.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw const UpdateException('Invalid update response from server.');
    }
    if (decoded is! Map) {
      throw const UpdateException('Invalid update response from server.');
    }

    final info = UpdateInfo.fromGitHub(Map<String, dynamic>.from(decoded));
    if (info == null) return null;
    if (!isNewerRelease(
      info,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
    )) {
      return null;
    }
    return info;
  }

  /// Downloads the APK for [info] into a temporary `updates/` directory.
  ///
  /// The partial file is written with a `.part` suffix and renamed only after
  /// the SHA-256 digest matches (when the release provides one).
  Future<String> downloadApk(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final asset = info.apkAsset;
    if (asset == null) {
      throw const UpdateException('This release does not include an APK.');
    }

    final tempDir = await _tempDirectoryProvider();
    final updatesDir = Directory(
      '${tempDir.path}${Platform.pathSeparator}updates',
    );
    await updatesDir.create(recursive: true);

    final fileName = _safeFileName(asset.name);
    final target = File('${updatesDir.path}${Platform.pathSeparator}$fileName');
    final partFile = File('${target.path}.part');
    if (await partFile.exists()) await partFile.delete();
    if (await target.exists()) await target.delete();

    final request = http.Request('GET', Uri.parse(asset.downloadUrl));
    request.headers['User-Agent'] = 'Crema/${info.versionLabel}';
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw UpdateException(
        'Download failed with HTTP ${response.statusCode}.',
      );
    }

    final total = response.contentLength != null && response.contentLength! > 0
        ? response.contentLength!
        : (asset.sizeBytes > 0 ? asset.sizeBytes : null);

    final sink = partFile.openWrite();
    Digest? digest;
    final digestSink = _DigestSink((value) => digest = value);
    final hashSink = sha256.startChunkedConversion(digestSink);
    var received = 0;
    var sinkClosed = false;

    try {
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 60),
      )) {
        sink.add(chunk);
        hashSink.add(chunk);
        received += chunk.length;
        if (total != null && onProgress != null) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
      sinkClosed = true;
      hashSink.close();
    } catch (error) {
      if (!sinkClosed) {
        try {
          await sink.close();
        } catch (_) {}
      }
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      throw UpdateException('Download failed: $error');
    }

    final expected = asset.sha256;
    if (expected != null) {
      final actual = digest?.toString().toLowerCase();
      if (actual == null || actual != expected.toLowerCase()) {
        if (await partFile.exists()) await partFile.delete();
        throw const UpdateException('Downloaded update failed checksum check.');
      }
    }

    await partFile.rename(target.path);
    onProgress?.call(1);
    return target.path;
  }

  void dispose() {
    _client.close();
  }
}

class _DigestSink implements Sink<Digest> {
  _DigestSink(this._onDigest);

  final void Function(Digest) _onDigest;

  @override
  void add(Digest data) => _onDigest(data);

  @override
  void close() {}
}

String _safeFileName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  if (cleaned.isEmpty) return 'crema-update.apk';
  return cleaned.toLowerCase().endsWith('.apk') ? cleaned : '$cleaned.apk';
}

/// Result of asking the Android system installer to open an APK.
enum ApkInstallResult {
  started,
  permissionRequired,
  failed,
}

/// Platform hooks needed by the update flow. Kept abstract for tests.
abstract class UpdatePlatform {
  bool get isAndroid;
  bool get isIOS;

  Future<void> openUrl(String url);

  Future<ApkInstallResult> installApk(String path);

  Future<void> openInstallPermissionSettings();
}

/// Production platform implementation.
///
/// Android installs go through the native `updater` method channel in
/// `MainActivity.kt`; iOS opens the release page because iOS does not allow an
/// app to install an unsigned IPA by itself.
class MethodChannelUpdatePlatform implements UpdatePlatform {
  static const channelName = 'com.thanawutwongkongkeaw.crema/updater';
  static const MethodChannel _channel = MethodChannel(channelName);

  @override
  bool get isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  bool get isIOS => !kIsWeb && Platform.isIOS;

  @override
  Future<void> openUrl(String url) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened) {
      throw const UpdateException('Could not open the download page.');
    }
  }

  @override
  Future<ApkInstallResult> installApk(String path) async {
    if (!isAndroid) return ApkInstallResult.failed;
    try {
      final result = await _channel.invokeMethod<String>(
        'installApk',
        {'path': path},
      );
      switch (result) {
        case 'started':
          return ApkInstallResult.started;
        case 'permission_required':
          return ApkInstallResult.permissionRequired;
        default:
          return ApkInstallResult.failed;
      }
    } on PlatformException {
      return ApkInstallResult.failed;
    }
  }

  @override
  Future<void> openInstallPermissionSettings() async {
    if (!isAndroid) return;
    await _channel.invokeMethod<void>('openInstallPermissionSettings');
  }
}
