import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/errors/app_error.dart';
import 'package:roehens/core/errors/error_class.dart';
import 'package:roehens/core/errors/result.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/core/models/diagnostics_report.dart';
import 'package:roehens/core/models/remote_flags.dart';
import 'package:roehens/screens/help/help_hub_screen.dart';
import 'package:roehens/screens/help/help_support.dart';
import 'package:roehens/screens/help/network_diagnostics_screen.dart';
import 'package:roehens/screens/help/remote_access_wizard_screen.dart';
import 'package:roehens/screens/help/troubleshooter_screen.dart';

import '../../support/live_fakes.dart';
import '../../support/pump_app.dart';
import '../../support/screen_harness.dart';

class Calls {
  int add = 0;
  int find = 0;
  HelpActions get actions =>
      HelpActions(onAddCamera: () => add++, onFindCameras: () => find++);
}

Future<void> end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await settle(tester, milliseconds: 5000);
}

void main() {
  const Size tall = Size(400, 4000);

  testWidgets('hub: four cards and all ten articles', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      HelpHubScreen(actions: Calls().actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);

    for (final String t in <String>[
      'Same Wi-Fi',
      'Away from home',
      'Troubleshoot',
      'Diagnostics',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    for (final String t in <String>[
      'VPN',
      'DDNS and port forward',
      'Static IP and port forward',
      'Third-party relay',
      'CGNAT',
      'Port selection',
      'Port security',
      'Codecs and bandwidth',
      'Router notes',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
  });

  testWidgets('hub: the kill switch hides the wizard and diagnostics', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    h.flagsSource.notifier.value = const RemoteFlags(
      killSwitches: <String, bool>{'helpContent': true},
    );
    await pumpApp(
      tester,
      HelpHubScreen(actions: Calls().actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);

    expect(find.text('Some help is switched off for now.'), findsOneWidget);
    expect(
      find.text('Reach your cameras from anywhere, step by step.'),
      findsNothing,
    );
    expect(find.text('Check this phone, a name or a port.'), findsNothing);
    expect(find.text('Set up on your home network'), findsWidgets);
  });

  testWidgets('article: steps, a copy block and an in-app button', (
    WidgetTester tester,
  ) async {
    final Calls calls = Calls();
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      HelpHubScreen(actions: calls.actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    await tester.tap(find.text('Same Wi-Fi').first);
    await settle(tester, milliseconds: 800);

    expect(find.textContaining('same router'), findsOneWidget);
    expect(find.text('554'), findsOneWidget);
    await tester.tap(find.text('Find cameras'));
    expect(calls.find, 1);
    await tester.tap(find.text('Add a camera'));
    expect(calls.add, 1);
    await end(tester);
  });

  testWidgets('article: copying a value puts it on the clipboard', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      HelpHubScreen(actions: Calls().actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    await tester.tap(find.text('Same Wi-Fi').first);
    await settle(tester, milliseconds: 800);

    await tester.tap(find.bySemanticsLabel('Copy').first);
    await settle(tester, milliseconds: 400);
    expect(copied, '554');
    expect(find.text('Copied'), findsOneWidget);
    semantics.dispose();
    await end(tester);
  });

  testWidgets('article: a target can open another article', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      HelpHubScreen(actions: Calls().actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    await tester.tap(find.text('DDNS and port forward'));
    await settle(tester, milliseconds: 800);
    await tester.tap(find.text('Read: Port security'));
    await settle(tester, milliseconds: 800);
    expect(find.textContaining('A VPN needs no camera port'), findsOneWidget);
    await end(tester);
  });

  testWidgets('wizard: with no camera it asks for one first', (
    WidgetTester tester,
  ) async {
    final Calls calls = Calls();
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      RemoteAccessWizardScreen(actions: calls.actions),
      providers: h.app,
    );
    await settle(tester, milliseconds: 500);
    expect(
      find.text('Add a camera first so Help can test it.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Add camera'));
    expect(calls.add, 1);
  });

  testWidgets('wizard: pick a path, walk its steps, test a step', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(
      tester,
      cameras: <Camera>[cameraWithSub(id: 'a', name: 'Porch')],
    );
    await pumpApp(
      tester,
      RemoteAccessWizardScreen(actions: Calls().actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    expect(
      find.text('Choose a way to reach your cameras'.toUpperCase()),
      findsOneWidget,
    );

    await tester.tap(find.text('VPN'));
    await settle(tester, milliseconds: 500);
    expect(find.text('Step 1 of 6'), findsOneWidget);

    // Nothing to test before the setup is done.
    expect(find.text('Test this step'), findsNothing);
    for (int i = 0; i < 4; i++) {
      await tester.tap(find.text('Next step'));
      await settle(tester, milliseconds: 400);
    }
    expect(find.text('Step 5 of 6'), findsOneWidget);

    await tester.ensureVisible(find.text('Test this step'));
    await tester.tap(find.text('Test this step'));
    await settle(tester, milliseconds: 800);
    expect(find.text('It works.'), findsOneWidget);
    expect(h.probes.calls, isNotEmpty);

    await tester.tap(find.text('Choose another way'));
    await settle(tester, milliseconds: 400);
    expect(find.text('Step 5 of 6'), findsNothing);
    await end(tester);
  });

  testWidgets('wizard: a failed test says why, and a bad port is caught', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(
      tester,
      cameras: <Camera>[cameraWithSub(id: 'a', name: 'Porch')],
    );
    h.probes.tcp = const Err<void>(AppError(ErrorClass.networkUnreachable));
    await pumpApp(
      tester,
      RemoteAccessWizardScreen(actions: Calls().actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    await tester.tap(find.text('VPN'));
    await settle(tester, milliseconds: 500);
    for (int i = 0; i < 4; i++) {
      await tester.tap(find.text('Next step'));
      await settle(tester, milliseconds: 400);
    }
    expect(find.text('Step 5 of 6'), findsOneWidget);

    await tester.ensureVisible(find.text('Test this step'));
    await tester.tap(find.text('Test this step'));
    await settle(tester, milliseconds: 800);
    expect(find.textContaining('Not working yet.'), findsOneWidget);
    expect(find.textContaining("Can't reach the camera"), findsOneWidget);

    await tester.enterText(find.byType(EditableText).last, '99999');
    await tester.ensureVisible(find.text('Test this step'));
    await tester.tap(find.text('Test this step'));
    await settle(tester, milliseconds: 400);
    expect(
      find.textContaining('Enter a port from 1 to 65535.'),
      findsOneWidget,
    );
    await end(tester);
  });

  testWidgets('troubleshooter: questions end in what to try', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      TroubleshooterScreen(actions: Calls().actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    expect(find.textContaining('same Wi-Fi as the camera'), findsOneWidget);
    expect(find.text('Back'), findsNothing); // nothing to go back to yet

    await tester.tap(find.text('No, it does not play at home'));
    await settle(tester, milliseconds: 400);
    await tester.tap(find.text("It can't reach the camera"));
    await settle(tester, milliseconds: 400);
    expect(find.text('WHAT TO TRY'), findsOneWidget);
    expect(find.textContaining('cannot find the camera'), findsOneWidget);
    expect(find.text('Same Wi-Fi'), findsOneWidget);

    await tester.tap(find.text('Start again'));
    await settle(tester, milliseconds: 400);
    expect(find.textContaining('same Wi-Fi as the camera'), findsOneWidget);
    await end(tester);
  });

  testWidgets('troubleshooter: back returns one question', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      TroubleshooterScreen(actions: Calls().actions),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    await tester.tap(find.text('Yes, it works at home'));
    await settle(tester, milliseconds: 400);
    expect(find.textContaining('only when you are away'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await settle(tester, milliseconds: 400);
    expect(find.textContaining('same Wi-Fi as the camera'), findsOneWidget);
    await end(tester);
  });

  testWidgets('diagnostics: nothing runs until a button is pressed', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      const NetworkDiagnosticsScreen(),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    expect(h.networkChecks.calls, isEmpty);
    expect(find.text('Run'), findsNWidgets(5));
  });

  testWidgets('diagnostics: this phone and the public address', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      const NetworkDiagnosticsScreen(),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);

    await tester.tap(find.text('Run').first);
    await settle(tester, milliseconds: 400);
    expect(find.text('192.168.1.23'), findsOneWidget);
    expect(find.text('192.168.1.1'), findsOneWidget);

    await tester.tap(find.text('Run').last);
    await settle(tester, milliseconds: 400);
    expect(find.text('203.0.113.7'), findsOneWidget);
    expect(find.text('This is a public address.'), findsOneWidget);
    expect(h.networkChecks.calls, <String>['local', 'public']);
  });

  testWidgets(
    'diagnostics: a shared address says port forwarding cannot work',
    (WidgetTester tester) async {
      final ScreenHarness h = await ScreenHarness.boot(tester);
      h.networkChecks.outcomes[DiagnosticCheck.publicAddress] =
          const CheckOutcome(
            check: DiagnosticCheck.publicAddress,
            status: CheckStatus.passed,
            detail: '100.64.3.2',
          );
      await pumpApp(
        tester,
        const NetworkDiagnosticsScreen(),
        providers: h.app,
        size: tall,
      );
      await settle(tester, milliseconds: 500);
      await tester.tap(find.text('Run').last);
      await settle(tester, milliseconds: 400);
      expect(
        find.text(
          'This address is shared by your provider (CGNAT). Port forwarding cannot work.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('diagnostics: host checks need a host; then they run', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    await pumpApp(
      tester,
      const NetworkDiagnosticsScreen(),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);

    await tester.tap(find.text('Run').at(2));
    await settle(tester, milliseconds: 300);
    expect(find.text('Enter a host name or address.'), findsWidgets);
    expect(h.networkChecks.calls, isEmpty);

    await tester.enterText(find.byType(EditableText).first, 'home.example');
    await tester.tap(find.text('Run').at(2));
    await settle(tester, milliseconds: 300);
    expect(find.text('203.0.113.9'), findsOneWidget);

    // The name lookup now says "Run again", so the host and port check is
    // the third of the four that still say "Run".
    await tester.tap(find.text('Run').at(2));
    await settle(tester, milliseconds: 300);
    expect(h.networkChecks.calls, contains('port home.example:554'));
    expect(find.text('42 ms'), findsOneWidget);
  });

  testWidgets('diagnostics: a failure is explained', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    h.networkChecks.outcomes[DiagnosticCheck.localNetwork] = const CheckOutcome(
      check: DiagnosticCheck.localNetwork,
      status: CheckStatus.failed,
      error: AppError(ErrorClass.networkUnreachable),
    );
    await pumpApp(
      tester,
      const NetworkDiagnosticsScreen(),
      providers: h.app,
      size: tall,
    );
    await settle(tester, milliseconds: 500);
    await tester.tap(find.text('Run').first);
    await settle(tester, milliseconds: 300);
    expect(
      find.textContaining("Failed: Can't reach the camera"),
      findsOneWidget,
    );
  });

  testWidgets('diagnostics: switched off by the kill switch', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(tester);
    h.flagsSource.notifier.value = const RemoteFlags(
      killSwitches: <String, bool>{'helpContent': true},
    );
    await pumpApp(tester, const NetworkDiagnosticsScreen(), providers: h.app);
    await settle(tester, milliseconds: 500);
    expect(find.text('Some help is switched off for now.'), findsOneWidget);
    expect(find.text('Run'), findsNothing);
  });
}
