import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/app/app.dart';
import 'package:roehens/core/errors/global_error_handler.dart';
import 'package:roehens/core/contracts/discovery_contract.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/core/models/discovery_result.dart';

import '../support/live_fakes.dart';
import '../support/screen_harness.dart';

Future<ScreenHarness> openApp(
  WidgetTester tester, {
  List<Camera> cameras = const <Camera>[],
}) async {
  final ScreenHarness h = await ScreenHarness.boot(tester, cameras: cameras);
  await tester.runAsync(h.app.onboarding.complete);
  tester.view.physicalSize = const Size(400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final GlobalErrorHandler errors = GlobalErrorHandler();
  addTearDown(errors.dispose);
  await tester.pumpWidget(RoehensApp(providers: h.app, errors: errors));
  await settle(tester, milliseconds: 800);
  return h;
}

Future<void> end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await settle(tester, milliseconds: 5000);
}

void main() {
  testWidgets('Live offers the add form and network discovery', (
    WidgetTester tester,
  ) async {
    await openApp(tester);

    await tester.tap(find.text('Add camera').first);
    await settle(tester, milliseconds: 800);
    expect(find.text('Stream address'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await settle(tester, milliseconds: 800);
    expect(find.text('No cameras yet'), findsWidgets);

    await tester.tap(find.text('Find cameras on my network'));
    await settle(tester, milliseconds: 800);
    expect(find.text('Looking for cameras on your network…'), findsOneWidget);
    await end(tester);
  });

  testWidgets('a discovered camera opens the form with its address', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await openApp(tester);
    await tester.tap(find.text('Find cameras on my network'));
    await settle(tester, milliseconds: 800);

    h.discovery.controller.add(
      const DiscoveryFound(
        DiscoveryResult(
          host: '10.0.0.8',
          port: 80,
          source: DiscoverySource.onvif,
          name: 'Garage',
        ),
      ),
    );
    h.discovery.controller.add(const DiscoveryFinished());
    await settle(tester, milliseconds: 400);
    await tester.tap(find.text('Garage'));
    await settle(tester, milliseconds: 1000);

    expect(find.text('Add camera'), findsWidgets);
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .any((EditableText e) => e.controller.text == '10.0.0.8'),
      isTrue,
    );
    await end(tester);
  });

  testWidgets('saving a camera returns to the list with it on show', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await openApp(tester);
    await tester.tap(find.text('Add camera').first);
    await settle(tester, milliseconds: 800);
    await tester.enterText(find.byType(EditableText).at(1), 'Porch');
    await tester.enterText(find.byType(EditableText).at(2), '192.168.1.20');
    await tester.tap(find.text('Save'));
    await settle(tester, milliseconds: 1200);

    expect(h.app.cameras.value.cameras.length, 1);
    expect(find.text('Porch'), findsOneWidget);
    expect(h.sessions, isNotEmpty);
    await end(tester);
  });

  testWidgets('Settings opens, and Help opens from it', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.text('Settings'));
    await settle(tester, milliseconds: 600);
    expect(find.text('Appearance'), findsOneWidget);

    await tester.tap(find.text('Help'));
    await settle(tester, milliseconds: 1000);
    expect(find.text('Away from home'), findsWidgets);
    expect(find.text('Diagnostics'), findsWidgets);
    await end(tester);
  });

  testWidgets('Help can start adding a camera', (WidgetTester tester) async {
    await openApp(tester);
    await tester.tap(find.text('Settings'));
    await settle(tester, milliseconds: 600);
    await tester.tap(find.text('Help'));
    await settle(tester, milliseconds: 1000);

    await tester.tap(find.text('Same Wi-Fi').first);
    await settle(tester, milliseconds: 800);
    await tester.tap(find.text('Add a camera'));
    await settle(tester, milliseconds: 800);
    expect(find.text('Stream address'), findsOneWidget);
    await end(tester);
  });

  testWidgets('a camera can be opened fullscreen and closed', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await openApp(
      tester,
      cameras: <Camera>[cameraWithSub(id: 'a', name: 'Porch')],
    );
    await tester.tap(find.text('Porch'));
    await settle(tester, milliseconds: 800);
    expect(h.app.live.focusedId, 'a');

    await tester.tap(find.bySemanticsLabel('Close'));
    await settle(tester, milliseconds: 800);
    expect(h.app.live.focusedId, isNull);
    await end(tester);
  });

  testWidgets('the Cameras tab lists cameras and edits one', (
    WidgetTester tester,
  ) async {
    await openApp(
      tester,
      cameras: <Camera>[cameraWithSub(id: 'a', name: 'Porch')],
    );
    await tester.tap(find.text('Cameras'));
    await settle(tester, milliseconds: 600);
    await tester.longPress(find.text('Porch'));
    await settle(tester, milliseconds: 600);
    await tester.tap(find.text('Edit'));
    await settle(tester, milliseconds: 1000);
    expect(find.text('Edit camera'), findsOneWidget);
    await end(tester);
  });
}
