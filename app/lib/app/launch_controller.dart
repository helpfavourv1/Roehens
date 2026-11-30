import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:roehens/app/app_providers.dart';
import 'package:roehens/core/contracts/consent_contract.dart';
import 'package:roehens/core/contracts/permission_contract.dart';
import 'package:roehens/screens/local_network_rationale_screen.dart';

/// Where the first screens of a launch stand.
enum LaunchStep { starting, onboarding, rationale, ready }

/// The order of the first launch (D6): onboarding, then the local network
/// explanation where the system asks, then the tracking prompt (iOS only),
/// then ad consent and the ads SDK. Ads never start before every earlier
/// step is done. A person who has finished onboarding skips straight on.
class LaunchController extends ChangeNotifier {
  LaunchController(this._app);

  final AppProviders _app;

  LaunchStep _step = LaunchStep.starting;
  LaunchStep get step => _step;

  Future<void> begin() async {
    if (_app.onboarding.needsOnboarding) {
      _set(LaunchStep.onboarding);
      return;
    }
    await _afterOnboarding();
  }

  Future<void> onboardingFinished() => _afterOnboarding();

  Future<void> rationaleDone() => _afterRationale();

  Future<void> _afterOnboarding() async {
    final PermissionStatus status = await _app.permission.localNetworkStatus();
    if (!_app.onboarding.value.localNetworkRationaleSeen &&
        LocalNetworkRationaleScreen.isNeeded(status)) {
      _set(LaunchStep.rationale);
      return;
    }
    await _afterRationale();
  }

  Future<void> _afterRationale() async {
    final TrackingStatus tracking = await _app.tracking.currentStatus();
    if (tracking == TrackingStatus.notDetermined &&
        !_app.onboarding.value.attPromptShown) {
      await _app.tracking.requestAuthorization();
      await _app.onboarding.markAttPromptShown();
    }
    _set(LaunchStep.ready);
    // Consent, then the ads SDK, in the background: the app is already usable.
    unawaited(_app.adState.start());
  }

  void _set(LaunchStep step) {
    _step = step;
    notifyListeners();
  }
}
