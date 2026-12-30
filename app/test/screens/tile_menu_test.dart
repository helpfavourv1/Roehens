import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/screens/main_shell.dart';
import 'package:roehens/widgets/camera_tile.dart';

import '../support/live_fakes.dart';
import '../support/pump_app.dart';
import '../support/screen_harness.dart';

void main() {
  testWidgets('press and hold offers the menu, and delete asks first', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await ScreenHarness.boot(
      tester,
      cameras: <Camera>[cameraWithSub(id: 'a', name: 'Porch')],
    );
    await pumpApp(
      tester,
      MainShell(
        onAddCamera: () {},
        onFindCameras: () {},
        onEditCamera: (_) {},
        onOpenHelp: () {},
        onOpenCameras: () {},
        onOpenSettings: () {},
        onSameWifi: () {},
        onAwayFromHome: () {},
      ),
      providers: h.app,
    );
    await settle(tester);

    await tester.longPress(find.byType(CameraTile));
    await settle(tester, milliseconds: 600);
    for (final String label in <String>[
      'Refresh',
      'Full screen',
      'Edit camera',
      'Delete',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    await tester.tap(find.text('Delete'));
    await settle(tester, milliseconds: 600);
    expect(h.app.cameras.value.cameras, hasLength(1));

    await tester.tap(find.text('Delete'));
    await settle(tester, milliseconds: 600);
    expect(h.app.cameras.value.cameras, isEmpty);
    // Let the undo toast run out before the test ends.
    await tester.pump(const Duration(seconds: 10));
  });
}
