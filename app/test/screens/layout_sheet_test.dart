import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/screens/layout_sheet.dart';

import '../support/live_fakes.dart';
import '../support/pump_app.dart';
import '../support/screen_harness.dart';

void main() {
  Future<ScreenHarness> open(
    WidgetTester tester, {
    int count = 3,
    Size size = const Size(400, 1400),
  }) async {
    final ScreenHarness h = await ScreenHarness.boot(
      tester,
      cameras: <Camera>[
        for (int i = 0; i < count; i++)
          cameraWithSub(id: 'c$i', name: 'Cam $i', sortIndex: i),
      ],
    );
    await pumpApp(
      tester,
      // The sheet that shows it scrolls, so the test does too.
      Align(
        alignment: AlignmentDirectional.topCenter,
        child: SizedBox(
          height: size.height,
          child: const SingleChildScrollView(child: LayoutSheetContent()),
        ),
      ),
      providers: h.app,
      size: size,
    );
    await settle(tester, milliseconds: 300);
    return h;
  }

  testWidgets('choosing a size changes the grid', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final ScreenHarness h = await open(tester);
    expect(h.app.layout.value.pageSize, 4);

    await tester.tap(find.text('9'));
    await settle(tester, milliseconds: 300);

    expect(h.app.layout.value.pageSize, 9);
    expect(find.text('9 cameras per page'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('cameras can be moved up and down; the ends cannot', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final ScreenHarness h = await open(tester);

    await tester.tap(find.bySemanticsLabel('Move Cam 1 up'));
    await settle(tester, milliseconds: 300);
    expect(h.app.layout.value.cameraIds, <String>['c1', 'c0', 'c2']);

    await tester.tap(find.bySemanticsLabel('Move Cam 0 down'));
    await settle(tester, milliseconds: 300);
    expect(h.app.layout.value.cameraIds, <String>['c1', 'c2', 'c0']);
    semantics.dispose();
  });

  testWidgets('the auto-cycle interval is per layout, with a default', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await open(tester);
    expect(h.app.layout.value.autoCycleSeconds, isNull);

    await tester.tap(find.text('30 s'));
    await settle(tester, milliseconds: 300);
    expect(h.app.layout.value.autoCycleSeconds, 30);

    await tester.tap(find.text('Use default'));
    await settle(tester, milliseconds: 300);
    expect(h.app.layout.value.autoCycleSeconds, isNull);
  });

  testWidgets('dragging a handle onto a row moves the camera there', (
    WidgetTester tester,
  ) async {
    final ScreenHarness h = await open(tester);
    final Finder handles = find.byWidgetPredicate(
      (Widget w) => w is Draggable<int>,
    );
    expect(handles, findsNWidgets(3));

    final Offset from = tester.getCenter(handles.at(2));
    final Offset to = tester.getCenter(find.text('Cam 0'));
    final TestGesture gesture = await tester.startGesture(from);
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    await gesture.moveTo(Offset(from.dx, to.dy));
    await tester.pump();
    await gesture.up();
    await settle(tester, milliseconds: 300);

    expect(h.app.layout.value.cameraIds, <String>['c2', 'c0', 'c1']);
  });

  testWidgets('dragging near the bottom edge scrolls a long list', (
    WidgetTester tester,
  ) async {
    await open(tester, count: 17, size: const Size(400, 700));
    final Finder handle = find.byWidgetPredicate(
      (Widget w) => w is Draggable<int>,
    );
    await tester.ensureVisible(handle.first);
    await settle(tester, milliseconds: 300);
    final ScrollableState list = Scrollable.of(tester.element(handle.first));
    final double before = list.position.pixels;

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(handle.first),
    );
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await tester.pump();
    final double x = tester.getCenter(handle.first).dx;
    expect(find.text('Cam 0'), findsNWidgets(2), reason: 'drag started');
    expect(list.position.maxScrollExtent, greaterThan(0), reason: 'can scroll');
    await gesture.moveTo(Offset(x, 690));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(list.position.pixels, greaterThan(before));
    await gesture.up();
    await settle(tester, milliseconds: 300);
  });
}
