import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/screens/main_shell.dart';

import '../support/live_fakes.dart';
import '../support/pump_app.dart';
import '../support/screen_harness.dart';

class Taps {
  final List<String> log = <String>[];
  Widget shell() {
    return MainShell(
      onAddCamera: () => log.add('add'),
      onFindCameras: () => log.add('find'),
      onEditCamera: (_) {},
      onOpenHelp: () => log.add('help'),
      onOpenCameras: () => log.add('cameras'),
      onOpenSettings: () => log.add('settings'),
      onSameWifi: () => log.add('wifi'),
      onAwayFromHome: () => log.add('away'),
    );
  }
}

void main() {
  testWidgets('home has the wordmark, three header icons and five actions', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final ScreenHarness h = await ScreenHarness.boot(
      tester,
      cameras: <Camera>[
        cameraWithSub(id: 'a', name: 'Porch'),
        cameraWithSub(id: 'b', name: 'Garage', sortIndex: 1),
      ],
    );
    final Taps taps = Taps();
    await pumpApp(tester, taps.shell(), providers: h.app);
    await settle(tester);

    expect(find.text('Roehens'), findsOneWidget);
    // No bottom bar: the tab names are gone.
    expect(find.text('Live'), findsNothing);
    for (final String label in <String>[
      'Help',
      'Cameras',
      'Settings',
      'Same Wi-Fi',
      'Away from home',
      'Start auto-cycle',
      'Layout',
      'Add camera',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }

    for (final String label in <String>[
      'Help',
      'Cameras',
      'Settings',
      'Same Wi-Fi',
      'Away from home',
      'Add camera',
    ]) {
      await tester.tap(find.bySemanticsLabel(label));
    }
    expect(taps.log, <String>[
      'help',
      'cameras',
      'settings',
      'wifi',
      'away',
      'add',
    ]);
    semantics.dispose();
  });

  testWidgets('press and hold shows what an icon does', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(tester, Taps().shell(), providers: h.app);
    await settle(tester, milliseconds: 400);

    await tester.longPress(find.bySemanticsLabel('Away from home'));
    await settle(tester, milliseconds: 400);
    expect(find.text('Away from home'), findsOneWidget);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, milliseconds: 5000);
  });

  testWidgets('layout and auto-cycle wait until there are cameras to use', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(tester, Taps().shell(), providers: h.app);
    await settle(tester, milliseconds: 400);

    for (final String label in <String>['Layout', 'Start auto-cycle']) {
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(label))
            .flagsCollection
            .isEnabled,
        Tristate.isFalse,
        reason: label,
      );
    }
    // The icons that do not need a camera stay available.
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Add camera').first)
          .flagsCollection
          .isEnabled,
      Tristate.isTrue,
    );
    semantics.dispose();
  });
}
