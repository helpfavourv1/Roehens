import 'package:roehens/core/models/app_settings.dart';

/// When to show "press and hold a tile": the first three launches, then every
/// tenth, at most once a day, and never after three long presses.
class LongPressHint {
  LongPressHint._();

  static int dayOf(DateTime time) =>
      time.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  static bool shouldShow(AppSettings settings, DateTime now) {
    if (settings.longPressUses >= 3) {
      return false;
    }
    if (settings.launches <= 3) {
      return true;
    }
    return settings.launches % 10 == 0 && settings.hintDay != dayOf(now);
  }
}
