import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/core/models/discovery_result.dart';
import 'package:roehens/screens/camera_edit_screen.dart';
import 'package:roehens/screens/discovery_screen.dart';
import 'package:roehens/screens/help/help_hub_screen.dart';
import 'package:roehens/screens/help/help_support.dart';
import 'package:roehens/screens/help/troubleshooter_screen.dart';
import 'package:roehens/screens/settings_screen.dart';

/// How the screens reach each other. Screens ask for a place through a
/// callback; this is where each place is built, so no screen knows another's
/// route. There are no incoming deep links (spec): Help buttons open only
/// places inside Roehens or the phone's own Settings.
class AppRoutes {
  AppRoutes._();

  /// What Help may open.
  static HelpActions helpActions(BuildContext context) {
    return HelpActions(
      onAddCamera: () => unawaited(addCamera(context)),
      onFindCameras: () => unawaited(findCameras(context)),
    );
  }

  static Future<void> addCamera(
    BuildContext context, {
    DiscoveryResult? prefill,
  }) async {
    await openCameraEdit(
      context,
      prefill: prefill,
      onOpenTroubleshooter: () => unawaited(
        openTroubleshooter(context, helpActions(context)),
      ),
    );
  }

  static Future<void> editCamera(BuildContext context, Camera camera) async {
    await openCameraEdit(
      context,
      camera: camera,
      onOpenTroubleshooter: () => unawaited(
        openTroubleshooter(context, helpActions(context)),
      ),
    );
  }

  /// Network discovery; a tapped camera starts the add form with its
  /// address filled in, "by hand" starts it empty.
  static Future<void> findCameras(BuildContext context) {
    return openDiscovery(
      context,
      onPick: (DiscoveryResult found) =>
          unawaited(addCamera(context, prefill: found)),
      onManual: () => unawaited(addCamera(context)),
    );
  }

  /// Help from the last onboarding page, before any camera exists.
  static Future<void> helpFromOnboarding(BuildContext context) {
    return openHelp(context, helpActions(context));
  }

  /// The Settings tab.
  static Widget settings(BuildContext context) {
    return SettingsScreen(
      onOpenHelp: () => unawaited(openHelp(context, helpActions(context))),
    );
  }
}
