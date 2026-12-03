import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/app/app.dart';
import 'package:roehens/app/boot_failure_app.dart';
import 'package:roehens/core/contracts/permission_contract.dart';
import 'package:roehens/core/errors/global_error_handler.dart';
import 'package:roehens/core/models/camera.dart';

import '../support/live_fakes.dart';
import '../support/screen_harness.dart';

Future<GlobalErrorHandler> launch(
  WidgetTester tester,
  ScreenHarness h, {
  Size size = const Size(400, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final GlobalErrorHandler errors = GlobalErrorHandler();
  addTearDown(errors.dispose);
  await tester.pumpWidget(RoehensApp(providers: h.app, errors: errors));
  await settle(tester, milliseconds: 600);
  return errors;
}

Future<void> finishOnboarding(WidgetTester tester) async {
  await tester.tap(find.text('Skip'));
  await settle(tester, milliseconds: 800);
}

Future<void> end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await settle(tester, milliseconds: 5000);
}

void main() {
  testWidgets('a first launch starts with onboarding', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await launch(tester, h);

    expect(find.text('All your cameras in one place'), findsOneWidget);
    expect(find.text('Live'), findsNothing); // no tab bar yet
    await end(tester);
  });

  testWidgets('finishing onboarding opens Live', (WidgetTester tester) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await launch(tester, h);
    await finishOnboarding(tester);

    expect(find.text('No cameras yet'), findsWidgets);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('Cameras'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(h.app.onboarding.needsOnboarding, isFalse);
    await end(tester);
  });

  testWidgets('a returning person goes straight to Live', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(
      tester,
      cameras: <Camera>[cameraWithSub(id: 'a', name: 'Porch')],
    );
    await tester.runAsync(h.app.onboarding.complete);
    await launch(tester, h);

    expect(find.text('All your cameras in one place'), findsNothing);
    expect(find.text('Porch'), findsOneWidget);
    expect(h.sessions, isNotEmpty);
    await end(tester);
  });

  testWidgets(
    'where the system asks, the local network explanation comes next',
    (WidgetTester tester) async {
      final ScreenHarness h = await ScreenHarness.boot(
        tester,
        permission: PermissionStatus.unknown,
        afterRequest: PermissionStatus.granted,
      );
      await launch(tester, h);
      await finishOnboarding(tester);

      expect(find.text('Find cameras on your network'), findsOneWidget);
      expect(find.text('Live'), findsNothing);

      await tester.tap(find.text('Continue'));
      await settle(tester, milliseconds: 800);
      expect(find.text('Live'), findsOneWidget);
      expect(h.permissionFake.status, PermissionStatus.granted);
      await end(tester);
    },
  );

  testWidgets('ads start only after the first-launch steps', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await launch(tester, h);
    expect(h.consentCalls, 0, reason: 'not during onboarding');

    await finishOnboarding(tester);
    await settle(tester, milliseconds: 600);
    expect(h.consentCalls, greaterThan(0));
    await end(tester);
  });

  testWidgets(
    'an unrecoverable error shows the fallback, and Try again returns',
    (WidgetTester tester) async {
      final ScreenHarness h = await ScreenHarness.boot(tester);
      final GlobalErrorHandler errors = await launch(tester, h);
      await tester.runAsync(h.app.onboarding.complete);

      errors.handle(StateError('boom'));
      await settle(tester, milliseconds: 800);
      expect(find.text('Something went wrong'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await settle(tester, milliseconds: 800);
      expect(find.text('Something went wrong'), findsNothing);
      expect(errors.fatalError.value, isNull);
      await end(tester);
    },
  );

  testWidgets(
    'leaving the app releases every player, returning restores them',
    (WidgetTester tester) async {
      final ScreenHarness h = await ScreenHarness.boot(
        tester,
        cameras: <Camera>[
          cameraWithSub(id: 'a', name: 'Porch'),
          cameraWithSub(id: 'b', name: 'Garage', sortIndex: 1),
        ],
      );
      await tester.runAsync(h.app.onboarding.complete);
      await launch(tester, h);
      expect(h.sessions.length, 2);

      // Leaving: the system reports inactive, then hidden. Returning goes
      // through inactive, as the framework requires.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await settle(tester, milliseconds: 600);
      expect(h.sessions.every((s) => s.disposed), isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester, milliseconds: 1500);
      expect(h.sessions.length, 4);
      await end(tester);
    },
  );

  testWidgets('a system dialog (inactive) does not stop the video', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(
      tester,
      cameras: <Camera>[cameraWithSub(id: 'a', name: 'Porch')],
    );
    await tester.runAsync(h.app.onboarding.complete);
    await launch(tester, h);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(tester, milliseconds: 600);
    expect(h.sessions.single.disposed, isFalse);
    await end(tester);
  });

  testWidgets('memory pressure leaves one decoder', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(
      tester,
      cameras: <Camera>[
        for (int i = 0; i < 3; i++)
          cameraWithSub(id: 'c$i', name: 'Cam $i', sortIndex: i),
      ],
    );
    await tester.runAsync(h.app.onboarding.complete);
    await launch(tester, h);
    expect(h.app.live.plan.liveCount, 3);

    tester.binding.handleMemoryPressure();
    await settle(tester, milliseconds: 800);
    expect(h.app.live.plan.liveCount, 1);

    // After the hold, the normal budget returns.
    await tester.pump(const Duration(minutes: 3));
    await settle(tester, milliseconds: 800);
    expect(h.app.live.plan.liveCount, 3);
    await end(tester);
  });

  testWidgets('if the app cannot start, a plain screen offers Try again', (
    WidgetTester tester,
  ) async {
    int retries = 0;
    await tester.pumpWidget(BootFailureApp(onRetry: () => retries++));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(
      find.text('Report this'),
      findsNothing,
    ); // no providers to report with
    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });
}
