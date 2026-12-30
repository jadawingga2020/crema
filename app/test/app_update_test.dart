import 'dart:convert';
import 'dart:io';

import 'package:crema/screens/settings_screen.dart';
import 'package:crema/services/app_update.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/state/update_controller.dart';
import 'package:crema/widgets/update_dialog.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _v25Digest =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

Map<String, dynamic> _releaseJson({
  String tag = 'v25',
  String name = 'CREMA v25 (1.23.0)',
  String assetName = 'Crema-v25.apk',
  String digest = 'sha256:$_v25Digest',
}) {
  return {
    'tag_name': tag,
    'name': name,
    'html_url': 'https://github.com/jadawingga2020/crema/releases/tag/$tag',
    'body': 'Release notes',
    'published_at': '2026-12-27T00:00:00Z',
    'assets': [
      {
        'name': assetName,
        'browser_download_url':
            'https://github.com/jadawingga2020/crema/releases/download/$tag/$assetName',
        'size': 1024,
        'digest': digest,
      },
    ],
  };
}

UpdateInfo _info({
  int build = 25,
  String label = 'v25',
  String? digest,
  int sizeBytes = 1024,
}) {
  return UpdateInfo(
    versionLabel: label,
    title: 'CREMA $label',
    notes: 'Release notes',
    releaseUrl: 'https://github.com/jadawingga2020/crema/releases/tag/$label',
    tagName: label,
    buildNumber: build,
    semanticVersion: const [1, 23, 0],
    apkAsset: ReleaseAsset(
      name: 'Crema-v25.apk',
      downloadUrl:
          'https://github.com/jadawingga2020/crema/releases/download/v25/Crema-v25.apk',
      sizeBytes: sizeBytes,
      sha256: digest ?? _v25Digest,
    ),
  );
}

class _StubClient extends http.BaseClient {
  _StubClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

class _FakePlatform implements UpdatePlatform {
  _FakePlatform({required this.isAndroid, this.isIOS = false});

  @override
  final bool isAndroid;

  @override
  final bool isIOS;

  final List<String> openedUrls = [];
  final List<String> installedPaths = [];
  bool openedPermissionSettings = false;
  ApkInstallResult installResult = ApkInstallResult.started;

  @override
  Future<void> openUrl(String url) async {
    openedUrls.add(url);
  }

  @override
  Future<ApkInstallResult> installApk(String path) async {
    installedPaths.add(path);
    return installResult;
  }

  @override
  Future<void> openInstallPermissionSettings() async {
    openedPermissionSettings = true;
  }
}

class _FakeService extends AppUpdateService {
  _FakeService({this.latest});

  UpdateInfo? latest;
  String downloadPath = '/cache/updates/Crema-v25.apk';
  Object? fetchError;
  Object? downloadError;
  int fetchCount = 0;
  int downloadCount = 0;

  @override
  String get releasesPageUrl =>
      'https://github.com/jadawingga2020/crema/releases/latest';

  @override
  Future<UpdateInfo?> fetchLatest({
    required String currentVersion,
    required int currentBuild,
  }) async {
    fetchCount++;
    if (fetchError != null) throw fetchError!;
    return latest;
  }

  @override
  Future<String> downloadApk(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    downloadCount++;
    onProgress?.call(0.5);
    if (downloadError != null) throw downloadError!;
    onProgress?.call(1.0);
    return downloadPath;
  }
}

Future<UpdateController> _createController(
  _FakePlatform platform,
  _FakeService service, {
  SharedPreferences? prefs,
}) async {
  final resolvedPrefs = prefs ?? await SharedPreferences.getInstance();
  final controller = UpdateController(
    service: service,
    platform: platform,
    currentVersion: '1.22.0',
    currentBuildNumber: 24,
    prefs: resolvedPrefs,
  );
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _pumpSettings(
  WidgetTester tester,
  UpdateController update,
) async {
  final prefs = await SharedPreferences.getInstance();
  final scale = ScaleController(prefs: prefs);
  final repo = ShotRepository(prefs);
  await repo.load();
  final brew = BrewController(scale: scale, repository: repo, prefs: prefs);
  addTearDown(() {
    brew.dispose();
    scale.dispose();
  });

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ScaleController>.value(value: scale),
        ChangeNotifierProvider<ShotRepository>.value(value: repo),
        ChangeNotifierProvider<BrewController>.value(value: brew),
        ChangeNotifierProvider<UpdateController>.value(value: update),
      ],
      child: const MaterialApp(home: Scaffold(body: SettingsScreen())),
    ),
  );
  await tester.pumpAndSettle();

  final scrollable = find
      .descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('settings-update-primary')),
    300,
    scrollable: scrollable,
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('release parsing', () {
    test('parses tag, build, semantic version and APK digest', () {
      final info = UpdateInfo.fromGitHub(_releaseJson())!;

      expect(info.versionLabel, 'v25');
      expect(info.buildNumber, 25);
      expect(info.semanticVersion, [1, 23, 0]);
      expect(info.apkName, 'Crema-v25.apk');
      expect(info.sha256, _v25Digest);
      expect(info.apkSize, 1024);
      expect(info.releaseUrl, contains('/tag/v25'));
    });

    test('prefers universal APK and ignores non-APK assets', () {
      final json = _releaseJson();
      json['assets'] = [
        {
          'name': 'Crema-arm64.apk',
          'browser_download_url':
              'https://github.com/jadawingga2020/crema/releases/download/v25/Crema-arm64.apk',
          'size': 10,
          'digest': 'sha256:$_v25Digest',
        },
        {
          'name': 'Crema-universal.apk',
          'browser_download_url':
              'https://github.com/jadawingga2020/crema/releases/download/v25/Crema-universal.apk',
          'size': 20,
          'digest': 'sha256:$_v25Digest',
        },
        {
          'name': 'release.zip',
          'browser_download_url':
              'https://github.com/jadawingga2020/crema/releases/download/v25/release.zip',
          'size': 30,
        },
      ];

      final info = UpdateInfo.fromGitHub(json)!;
      expect(info.apkName, 'Crema-universal.apk');
      expect(
        info.apkUrl,
        'https://github.com/jadawingga2020/crema/releases/download/v25/Crema-universal.apk',
      );
    });

    test('rejects untrusted release and download URLs', () {
      expect(
        isTrustedReleaseUrl('https://github.com/jadawingga2020/crema/releases/tag/v31'),
        isTrue,
      );
      expect(
        isTrustedReleaseUrl('http://github.com/jadawingga2020/crema/releases/tag/v31'),
        isFalse,
      );
      expect(
        isTrustedReleaseUrl('https://evil.example/jadawingga2020/crema/releases/tag/v31'),
        isFalse,
      );
      expect(
        isTrustedDownloadUrl(
          'https://github.com/jadawingga2020/crema/releases/download/v31/Crema-v31.apk',
        ),
        isTrue,
      );
      expect(
        isTrustedDownloadUrl('https://evil.example/Crema-v31.apk'),
        isFalse,
      );
      expect(
        isTrustedDownloadUrl('intent://evil#Intent;end'),
        isFalse,
      );
    });
  });

  group('version comparison', () {
    test('compares build numbers first', () {
      final newer = UpdateInfo.fromGitHub(_releaseJson(tag: 'v25'))!;
      final same = UpdateInfo.fromGitHub(_releaseJson(tag: 'v24'))!;
      final older = UpdateInfo.fromGitHub(_releaseJson(tag: 'v23'))!;

      expect(
        isNewerRelease(newer, currentVersion: '1.22.0', currentBuild: 24),
        isTrue,
      );
      expect(
        isNewerRelease(same, currentVersion: '1.22.0', currentBuild: 24),
        isFalse,
      );
      expect(
        isNewerRelease(older, currentVersion: '1.22.0', currentBuild: 24),
        isFalse,
      );
    });

    test('falls back to semantic versions when no build number exists', () {
      final newer = UpdateInfo.fromGitHub(
        _releaseJson(
          tag: 'release-2026',
          name: 'Crema 1.23.0',
          assetName: 'Crema-release.apk',
        ),
      )!;
      final older = UpdateInfo.fromGitHub(
        _releaseJson(
          tag: 'release-2025',
          name: 'Crema 1.21.9',
          assetName: 'Crema-release.apk',
        ),
      )!;

      expect(newer.buildNumber, isNull);
      expect(
        isNewerRelease(newer, currentVersion: '1.22.0', currentBuild: 24),
        isTrue,
      );
      expect(
        isNewerRelease(older, currentVersion: '1.22.0', currentBuild: 24),
        isFalse,
      );
    });
  });

  group('AppUpdateService', () {
    test('fetchLatest returns update info for a newer release', () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), contains('/releases/latest'));
        expect(request.headers['User-Agent'], 'Crema/1.22.0');
        return http.Response(jsonEncode(_releaseJson()), 200);
      });
      final service = AppUpdateService(client: client);

      final info = await service.fetchLatest(
        currentVersion: '1.22.0',
        currentBuild: 24,
      );

      expect(info, isNotNull);
      expect(info!.versionLabel, 'v25');
      service.dispose();
    });

    test('fetchLatest returns null when already on the latest build', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode(_releaseJson(tag: 'v24')), 200),
      );
      final service = AppUpdateService(client: client);

      final info = await service.fetchLatest(
        currentVersion: '1.22.0',
        currentBuild: 24,
      );

      expect(info, isNull);
      service.dispose();
    });

    test('fetchLatest surfaces server errors', () async {
      final client = MockClient((_) async => http.Response('nope', 500));
      final service = AppUpdateService(client: client);

      await expectLater(
        service.fetchLatest(currentVersion: '1.22.0', currentBuild: 24),
        throwsA(isA<UpdateException>()),
      );
      service.dispose();
    });

    test('downloadApk writes the file, reports progress and verifies SHA-256',
        () async {
      final bytes = List<int>.generate(1024, (i) => i % 251);
      final digest = sha256.convert(bytes).toString();
      final chunks = [
        bytes.sublist(0, 256),
        bytes.sublist(256, 512),
        bytes.sublist(512, 768),
        bytes.sublist(768),
      ];
      final tempDir = await Directory.systemTemp.createTemp('crema_update_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final client = _StubClient((request) async {
        expect(
          request.url.toString(),
          'https://github.com/jadawingga2020/crema/releases/download/v25/Crema-v25.apk',
        );
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable(chunks),
          200,
          contentLength: bytes.length,
        );
      });
      final service = AppUpdateService(
        client: client,
        tempDirectoryProvider: () async => tempDir,
      );
      final info = _info(digest: digest);
      final progress = <double>[];

      final path = await service.downloadApk(
        info,
        onProgress: progress.add,
      );

      final file = File(path);
      expect(await file.exists(), isTrue);
      expect(await file.readAsBytes(), bytes);
      expect(await File('$path.part').exists(), isFalse);
      expect(progress, isNotEmpty);
      expect(progress.last, 1.0);
      expect(progress.length, greaterThan(1));
    });

    test('downloadApk rejects a checksum mismatch and deletes the partial file',
        () async {
      final bytes = List<int>.filled(64, 7);
      final tempDir = await Directory.systemTemp.createTemp('crema_update_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final client = _StubClient((_) async {
        return http.StreamedResponse(
          Stream<List<int>>.value(bytes),
          200,
          contentLength: bytes.length,
        );
      });
      final service = AppUpdateService(
        client: client,
        tempDirectoryProvider: () async => tempDir,
      );

      await expectLater(
        service.downloadApk(_info(sizeBytes: bytes.length)),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.message,
            'message',
            contains('checksum'),
          ),
        ),
      );

      final updatesDir = Directory('${tempDir.path}/updates');
      if (await updatesDir.exists()) {
        expect(await updatesDir.list().toList(), isEmpty);
      }
    });

    test('downloadApk rejects missing SHA-256 checksum', () async {
      final tempDir = await Directory.systemTemp.createTemp('crema_update_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final service = AppUpdateService(
        client: _StubClient((_) async => throw StateError('should not fetch')),
        tempDirectoryProvider: () async => tempDir,
      );
      final info = UpdateInfo(
        versionLabel: 'v25',
        title: 'CREMA v25',
        notes: '',
        releaseUrl:
            'https://github.com/jadawingga2020/crema/releases/tag/v25',
        tagName: 'v25',
        buildNumber: 25,
        apkAsset: const ReleaseAsset(
          name: 'Crema-v25.apk',
          downloadUrl:
              'https://github.com/jadawingga2020/crema/releases/download/v25/Crema-v25.apk',
          sizeBytes: 1024,
        ),
      );
      await expectLater(
        service.downloadApk(info),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.message,
            'message',
            contains('SHA-256'),
          ),
        ),
      );
    });

    test('downloadApk rejects unsafe redirects to untrusted hosts', () async {
      final tempDir = await Directory.systemTemp.createTemp('crema_update_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final client = _StubClient((request) async {
        expect(request.followRedirects, isFalse);
        return http.StreamedResponse(
          const Stream<List<int>>.empty(),
          302,
          headers: {'location': 'https://evil.example/fake.apk'},
        );
      });
      final service = AppUpdateService(
        client: client,
        tempDirectoryProvider: () async => tempDir,
      );
      await expectLater(
        service.downloadApk(_info()),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.message,
            'message',
            contains('Untrusted'),
          ),
        ),
      );
    });
  });

  group('UpdateController', () {
    test('Android downloads, installs and tracks progress', () async {
      final platform = _FakePlatform(isAndroid: true);
      final service = _FakeService(latest: _info());
      final controller = await _createController(platform, service);

      final statuses = <UpdateStatus>[];
      controller.addListener(() => statuses.add(controller.status));

      await controller.checkForUpdate();
      expect(controller.status, UpdateStatus.available);
      expect(controller.shouldAutoPrompt, isTrue);

      await controller.downloadAndInstall();

      expect(service.downloadCount, 1);
      expect(platform.installedPaths, ['/cache/updates/Crema-v25.apk']);
      expect(controller.downloadedPath, '/cache/updates/Crema-v25.apk');
      expect(controller.progress, 1.0);
      expect(controller.status, UpdateStatus.installPrompted);
      expect(statuses, contains(UpdateStatus.downloading));
      expect(statuses, contains(UpdateStatus.readyToInstall));
    });

    test('requests install permission, then retries installation', () async {
      final platform = _FakePlatform(isAndroid: true)
        ..installResult = ApkInstallResult.permissionRequired;
      final service = _FakeService(latest: _info());
      final controller = await _createController(platform, service);

      await controller.checkForUpdate();
      await controller.downloadAndInstall();
      expect(controller.status, UpdateStatus.permissionRequired);

      await controller.openInstallPermissionSettings();
      expect(platform.openedPermissionSettings, isTrue);
      expect(controller.status, UpdateStatus.readyToInstall);

      platform.installResult = ApkInstallResult.started;
      await controller.installDownloaded();
      expect(controller.status, UpdateStatus.installPrompted);
      expect(platform.installedPaths.length, 2);
    });

    test('iOS opens the release page instead of installing an APK', () async {
      final platform = _FakePlatform(isAndroid: false, isIOS: true);
      final service = _FakeService(latest: _info());
      final controller = await _createController(platform, service);

      await controller.checkForUpdate();
      await controller.downloadAndInstall();

      expect(service.downloadCount, 0);
      expect(platform.installedPaths, isEmpty);
      expect(platform.openedUrls, [
        'https://github.com/jadawingga2020/crema/releases/tag/v25',
      ]);
    });

    test('dismissing a version stops automatic prompts', () async {
      final prefs = await SharedPreferences.getInstance();
      final platform = _FakePlatform(isAndroid: true);
      final service = _FakeService(latest: _info());
      final controller = await _createController(
        platform,
        service,
        prefs: prefs,
      );

      await controller.checkForUpdate();
      expect(controller.shouldAutoPrompt, isTrue);
      await controller.dismissPrompt();
      expect(controller.shouldAutoPrompt, isFalse);
      expect(
        prefs.getString(UpdateController.dismissedVersionKey),
        'v25',
      );
    });

    test('silent launch with ignoreCache bypasses recent check timestamp',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        UpdateController.lastCheckKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      final platform = _FakePlatform(isAndroid: true);
      final service = _FakeService(latest: _info(build: 30, label: 'v30'));
      final controller = await _createController(
        platform,
        service,
        prefs: prefs,
      );

      // Without ignoreCache (e.g. quick resume), respects the 5-min cooldown.
      await controller.checkForUpdate(silent: true);
      expect(service.fetchCount, 0);

      // With ignoreCache (cold launch), always checks GitHub immediately.
      await controller.checkForUpdate(silent: true, ignoreCache: true);
      expect(service.fetchCount, 1);
      expect(controller.status, UpdateStatus.available);
      expect(controller.shouldAutoPrompt, isTrue);
    });

    test('silent failures stay quiet while manual checks show an error',
        () async {
      final platform = _FakePlatform(isAndroid: true);
      final service = _FakeService()
        ..fetchError = const UpdateException('offline');
      final controller = await _createController(platform, service);

      await controller.checkForUpdate(silent: true);
      expect(controller.status, UpdateStatus.idle);

      await controller.checkForUpdate();
      expect(controller.status, UpdateStatus.error);
      expect(controller.errorMessage, 'offline');
    });
  });

  group('Settings update UI', () {
    testWidgets('Android card shows update and installs from the card',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final platform = _FakePlatform(isAndroid: true);
      final service = _FakeService(latest: _info());
      final controller = await _createController(platform, service);
      await controller.checkForUpdate();
      await _pumpSettings(tester, controller);

      expect(find.text('Update available · v25'), findsOneWidget);
      expect(find.text('Update to v25'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings-update-primary')));
      await tester.pumpAndSettle();

      expect(platform.installedPaths, ['/cache/updates/Crema-v25.apk']);
      expect(
        find.text('Follow the system installer to finish updating.'),
        findsOneWidget,
      );
    });

    testWidgets('iOS card explains release page flow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final platform = _FakePlatform(isAndroid: false, isIOS: true);
      final service = _FakeService(latest: _info());
      final controller = await _createController(platform, service);
      await controller.checkForUpdate();
      await _pumpSettings(tester, controller);

      expect(find.text('Open release page'), findsOneWidget);
      expect(
        find.textContaining('Sideloadly or TestFlight'),
        findsOneWidget,
      );
    });

    testWidgets('update dialog shows formatted release notes without overflow on 320px',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final platform = _FakePlatform(isAndroid: true);
      final service = _FakeService(
        latest: UpdateInfo(
          versionLabel: 'v30',
          title: 'CREMA v30 (1.28.0) — Auto Update Popup',
          notes: '### มีอะไรใหม่\n- **เด้งแจ้งอัปเดตทันที**\n- แสดงรายละเอียดการปรับปรุง',
          releaseUrl: 'https://github.com/jadawingga2020/crema/releases/tag/v30',
          tagName: 'v30',
          buildNumber: 30,
          semanticVersion: const [1, 28, 0],
          apkAsset: const ReleaseAsset(
            name: 'Crema-v30.apk',
            downloadUrl:
                'https://github.com/jadawingga2020/crema/releases/download/v30/Crema-v30.apk',
            sizeBytes: 58967118,
          ),
        ),
      );
      final controller = await _createController(platform, service);
      await controller.checkForUpdate();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showUpdateDialog(context, controller),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('update-dialog-notes')), findsOneWidget);
      expect(find.text("WHAT'S NEW"), findsOneWidget);
      expect(
        find.text('มีอะไรใหม่\n• เด้งแจ้งอัปเดตทันที\n• แสดงรายละเอียดการปรับปรุง'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('update dialog offers Later and persists the dismissal',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final prefs = await SharedPreferences.getInstance();
      final platform = _FakePlatform(isAndroid: true);
      final service = _FakeService(latest: _info());
      final controller = await _createController(
        platform,
        service,
        prefs: prefs,
      );
      await controller.checkForUpdate();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showUpdateDialog(context, controller),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('update-dialog')), findsOneWidget);
      expect(find.text('Update available · v25'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('update-dialog-later')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('update-dialog')), findsNothing);
      expect(controller.shouldAutoPrompt, isFalse);
      expect(prefs.getString(UpdateController.dismissedVersionKey), 'v25');
    });
  });
}
