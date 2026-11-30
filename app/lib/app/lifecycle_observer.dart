import 'package:flutter/widgets.dart';
import 'package:roehens/app/app_providers.dart';

/// Tells the app when it leaves and returns to the screen, and when the system
/// is short of memory. Leaving disposes every player, except that the camera
/// playing in picture-in-picture keeps going until that window closes (D15).
class AppLifecycleObserver with WidgetsBindingObserver {
  AppLifecycleObserver(this._app);

  final AppProviders _app;
  bool _away = false;
  bool _attached = false;

  void attach() {
    if (_attached) {
      return;
    }
    _attached = true;
    WidgetsBinding.instance.addObserver(this);
    _app.pip.isInPip.addListener(_pipChanged);
  }

  void detach() {
    if (!_attached) {
      return;
    }
    _attached = false;
    WidgetsBinding.instance.removeObserver(this);
    _app.pip.isInPip.removeListener(_pipChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _away = false;
        _app.onResume();
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _away = true;
        // The one active session stays alive while the picture-in-picture
        // window is open; it is released when that window closes.
        if (!_app.pip.isInPip.value) {
          _app.onPause();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        // A system dialog or a permission prompt: the app is still visible.
        break;
    }
  }

  void _pipChanged() {
    if (!_app.pip.isInPip.value && _away) {
      _app.onPause();
    }
  }

  @override
  void didHaveMemoryPressure() {
    _app.live.onMemoryPressure();
  }
}
