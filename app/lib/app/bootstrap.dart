import 'package:roehens/core/models/app_settings.dart';

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:roehens/core/constants/app_constants.dart';
import 'package:roehens/app/app_providers.dart';
import 'package:roehens/ui/icons/icon_license.dart';

/// Everything that must exist before the first frame: the binding, the video
/// engine, the app's version, and the providers with their local data loaded.
/// Network work (the store, the flags) starts in the background inside
/// [AppProviders.create], so launch is not held up by the network.
Future<AppProviders> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  // The bundled fonts' licenses join the open-source licenses screen.
  registerIconLicense();
  final PackageInfo info = await PackageInfo.fromPlatform();
  final AppProviders app = await AppProviders.create(
    appVersion: info.version,
    buildNumber: info.buildNumber,
    flagsUrl: Uri.parse(AppConstants.flagsUrl),
  );
  // Counted for the occasional press-and-hold tip.
  unawaited(
    app.settings.update(
      (AppSettings s) => s.copyWith(launches: s.launches + 1),
    ),
  );
  return app;
}
