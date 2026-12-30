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
