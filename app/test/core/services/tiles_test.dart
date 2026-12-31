import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/models/app_settings.dart';
import 'package:roehens/core/services/long_press_hint.dart';
import 'package:roehens/widgets/camera_grid.dart';

void main() {
  test('tiles grow toward 4:3 and never past it', () {
    expect(CameraGrid.heightFor(360, 2000, 2, 4), 270);
    expect(CameraGrid.heightFor(360, 100, 2, 4), 202.5);
    expect(CameraGrid.heightFor(360, 480, 2, 4), 238);
  });

  test('one or two cameras stack on an upright phone only', () {
    expect(CameraGrid.shapeFor(2, 2, 2, 360, 600), (1, 2));
    expect(CameraGrid.shapeFor(2, 2, 1, 360, 600), (1, 1));
    expect(CameraGrid.shapeFor(2, 2, 3, 360, 600), (2, 2));
    expect(CameraGrid.shapeFor(2, 2, 2, 640, 300), (2, 2));
    expect(CameraGrid.shapeFor(2, 1, 2, 800, 1200), (2, 1));
  });

  test('every layout keeps tiles between 16:9 and 4:3', () {
    for (final (int columns, int rows) in <(int, int)>[
      (1, 1), (1, 2), (2, 2), (2, 3), (3, 3), (3, 4), (4, 4), //
    ]) {
      for (final (double width, double height) in <(double, double)>[
        (360, 600),
        (800, 1100),
        (640, 300),
      ]) {
        final double tile = (width - 4 * (columns - 1)) / columns;
        final double h = CameraGrid.heightFor(tile, height, rows, 4);
        expect(tile / h, inInclusiveRange(4 / 3 - 0.001, 16 / 9 + 0.001));
      }
    }
  });

  test('the tip shows early, then rarely, and stops once learned', () {
    final DateTime now = DateTime(2026, 12, 29);
    bool show(AppSettings s) => LongPressHint.shouldShow(s, now);
    expect(show(const AppSettings(launches: 2)), isTrue);
    expect(show(const AppSettings(launches: 4)), isFalse);
    expect(show(const AppSettings(launches: 20)), isTrue);
    expect(
      show(AppSettings(launches: 20, hintDay: LongPressHint.dayOf(now))),
      isFalse,
    );
    expect(show(const AppSettings(launches: 1, longPressUses: 3)), isFalse);
  });
}
