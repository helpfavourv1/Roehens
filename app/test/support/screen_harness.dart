import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/app/app_providers.dart';
import 'package:roehens/core/contracts/permission_contract.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/core/services/connection_tester.dart';
import 'package:roehens/platform/store/store_config.dart';

import 'fake_player.dart';
import 'fake_probes.dart';
import 'fakes.dart';
import 'live_fakes.dart';
import 'provider_fakes.dart';

/// The real composition root with every phone-facing piece replaced by a
/// fake, so a screen test drives the real providers.
class ScreenHarness {
  ScreenHarness._(
    this.app,
    this.sessions,
    this.ptz,
    this.storage,
    this.discovery,
    this.files,
    this.probes,
    this.purchase,
    this.permissionFake,
    this.links,
    this.networkChecks,
    this.flagsSource,
    this.consent,
  );

  final AppProviders app;

  /// Every player session the pool created, in creation order.
  final List<FakePlayerSession> sessions;
  final FakePtz ptz;
  final FakeStorage storage;
  final FakeDiscovery discovery;
  final FakeFileTransfer files;
  final FakeProbes probes;
  final FakePurchase purchase;
  final FakePermission permissionFake;
  final FakeLinks links;
  final FakeNetworkChecks networkChecks;
  final FakeFlags flagsSource;
  final FakeConsent consent;

  int get consentCalls => consent.gatherCalls;

  static Future<ScreenHarness> boot(
    WidgetTester tester, {
    List<Camera> cameras = const <Camera>[],
    bool ptzSupported = true,
    PermissionStatus permission = PermissionStatus.notRequired,
    PermissionStatus? afterRequest,
  }) async {
    final List<FakePlayerSession> sessions = <FakePlayerSession>[];
    final FakePtz ptz = FakePtz(supported: ptzSupported);
    final FakeStorage storage = FakeStorage();
    final FakeDiscovery discovery = FakeDiscovery();
    final FakeFileTransfer files = FakeFileTransfer();
    final FakeProbes probes = FakeProbes();
    final FakePurchase purchase = FakePurchase();
    final FakePermission permissionFake = FakePermission(
      permission,
      afterRequest: afterRequest,
    );
    final FakeLinks links = FakeLinks();
    final FakeNetworkChecks networkChecks = FakeNetworkChecks();
    final FakeFlags flagsSource = FakeFlags();
    final FakeConsent consent = FakeConsent();
    for (final Camera c in cameras) {
      storage.cameras[c.id] = c;
    }
    final AppProviders? app = await tester.runAsync(
      () => AppProviders.create(
        config: StoreConfig.googlePlay,
        overrides: AppOverrides(
          keyValueStore: FakeKeyValueStore(),
          storage: storage,
          vault: FakeVault(),
          purchase: purchase,
          ad: FakeAd(),
          consent: consent,
          permission: permissionFake,
          discovery: discovery,
          fileTransfer: files,
          links: links,
          networkChecks: networkChecks,
          flagsSource: flagsSource,
          helpLoader: (String path) async => File(path).readAsStringSync(),
          connectionTester: ConnectionTester(probes: probes),
          clock: FakeClock(),
          videoBuilder: fakeVideoView,
          sessionFactory: (_) {
            final FakePlayerSession s = FakePlayerSession();
            sessions.add(s);
            return s;
          },
          ptz: ptz,
          posterFetcher: (_, _, _) async => null,
        ),
      ),
    );
    addTearDown(() async {
      await tester.runAsync(app!.dispose);
    });
    return ScreenHarness._(
      app!,
      sessions,
      ptz,
      storage,
      discovery,
      files,
      probes,
      purchase,
      permissionFake,
      links,
      networkChecks,
      flagsSource,
      consent,
    );
  }
}

/// Lets timers, animations and the pool's staggered starts run.
Future<void> settle(WidgetTester tester, {int milliseconds = 1200}) async {
  for (int i = 0; i < milliseconds ~/ 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
