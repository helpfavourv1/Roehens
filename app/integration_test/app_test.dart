// Runs the real app on the emulator: real storage, real plugins and the live
// sample cameras on our website. Workflow `emulator_check`.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:roehens/app/app.dart';
import 'package:roehens/app/bootstrap.dart';
import 'package:roehens/core/errors/global_error_handler.dart';

void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first run, add both samples, watch them, open the screens', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();

    // Video never settles, so wait by the clock.
    Future<void> wait([int seconds = 1]) async {
      for (int i = 0; i < seconds * 4; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    Future<void> shot(String name) async {
      debugPrint('step $name');
      await wait();
      await binding.takeScreenshot(name);
    }

    // Long forms build lazily: scroll until the control exists.
    Future<void> reveal(Finder finder) async {
      for (int i = 0; i < 20 && finder.evaluate().isEmpty; i++) {
        final Finder lists = find.byWidgetPredicate(
          (Widget w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        await tester.drag(lists.last, const Offset(0, -250));
        await wait();
      }
    }

    Future<void> tap(Finder finder) async {
      await reveal(finder);
      await tester.ensureVisible(finder.first);
      await wait();
      await tester.tap(finder.first);
      await wait(2);
    }

    // Not main(): its error hooks would replace the test's own and hide failures.
    runApp(
      RoehensApp(providers: await bootstrap(), errors: GlobalErrorHandler()),
    );
    await wait(5);
    await binding.convertFlutterSurfaceToImage();
    await shot('50_app_start');
    if (find.text('Skip').evaluate().isNotEmpty) {
      await tap(find.text('Skip'));
    }
    await shot('51_app_empty_home');

    for (final String sample in <String>['Sample video', 'Sample snapshot']) {
      await tap(find.bySemanticsLabel('Add camera'));
      await tap(find.text(sample));
      await shot('52_form_$sample');
      await tap(find.text('Test connection'));
      await wait(8);
      await reveal(find.text('Test again'));
      await shot('53_tested_$sample');
      await tap(find.text('Save'));
      await wait(4);
    }

    await wait(8);
    await shot('54_home_two_cameras');
    expect(find.text('Sample video'), findsWidgets);

    await tester.longPress(find.text('Sample video').first);
    await wait(2);
    await shot('55_tile_menu');
    expect(find.text('Refresh'), findsOneWidget);
    await tap(find.text('Full screen'));
    await wait(5);
    await shot('56_fullscreen');
    await tester.binding.handlePopRoute();
    await wait(3);

    await tap(find.bySemanticsLabel('Layout'));
    await shot('57_layout_sheet');
    await tester.binding.handlePopRoute();
    await wait(2);

    await tap(find.bySemanticsLabel('Settings'));
    await shot('58_settings');
    await tester.binding.handlePopRoute();
    await wait(2);

    await tap(find.bySemanticsLabel('Help'));
    await shot('59_help');
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
