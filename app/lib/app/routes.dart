import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:roehens/screens/onboarding_screen.dart';
import 'package:roehens/app/app_scope.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/core/models/discovery_result.dart';
import 'package:roehens/screens/camera_edit_screen.dart';
import 'package:roehens/screens/cameras_screen.dart';
import 'package:roehens/screens/discovery_screen.dart';
import 'package:roehens/screens/help/help_article_screen.dart';
import 'package:roehens/screens/help/help_hub_screen.dart';
import 'package:roehens/screens/help/help_support.dart';
import 'package:roehens/screens/help/remote_access_wizard_screen.dart';
import 'package:roehens/screens/help/troubleshooter_screen.dart';
import 'package:roehens/screens/settings_screen.dart';
import 'package:roehens/ui/components/app_page_route.dart';
import 'package:roehens/ui/components/app_scaffold.dart';
import 'package:roehens/utils/context_extensions.dart';

/// How the screens reach each other. Screens ask for a place through a
/// callback; this is where each place is built, so no screen knows another's
/// route. There are no incoming deep links (spec): Help buttons open only
/// places inside Roehens or the phone's own Settings.
///
/// Live is home. Cameras, Settings, Help and the camera forms open over it,
/// each with a back arrow. While anything is open over Live its video stops
/// (`liveCovers`), and starts again when the last one closes.
class AppRoutes {
  AppRoutes._();

  /// Runs [open] with Live marked as covered, and uncovers it afterwards.
  static Future<T> overLive<T>(
    BuildContext context,
    Future<T> Function() open,
  ) async {
    final ValueNotifier<int> covers = AppScope.of(context).liveCovers;
    covers.value++;
    try {
      return await open();
    } finally {
      covers.value--;
    }
  }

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
  }) {
    return overLive<void>(context, () async {
      await openCameraEdit(
        context,
        prefill: prefill,
        onOpenTroubleshooter: () =>
            unawaited(openTroubleshooter(context, helpActions(context))),
        onOpenSameWifi: () => unawaited(
          openHelpArticle(context, 'lan_setup', helpActions(context)),
        ),
        onOpenAway: () =>
            unawaited(openRemoteAccessWizard(context, helpActions(context))),
      );
    });
  }

  static Future<void> editCamera(BuildContext context, Camera camera) {
    return overLive<void>(context, () async {
      await openCameraEdit(
        context,
        camera: camera,
        onOpenTroubleshooter: () =>
            unawaited(openTroubleshooter(context, helpActions(context))),
      );
    });
  }

  /// Network discovery; a tapped camera starts the add form with its
  /// address filled in, "by hand" starts it empty.
  static Future<void> findCameras(BuildContext context) {
    return overLive<void>(
      context,
      () => openDiscovery(
        context,
        onPick: (DiscoveryResult found) =>
            unawaited(addCamera(context, prefill: found)),
        onManual: () => unawaited(addCamera(context)),
      ),
    );
  }

  static Future<void> openHelpHub(BuildContext context) {
    return overLive<void>(
      context,
      () => openHelp(context, helpActions(context)),
    );
  }

  /// Help from the last onboarding page, before any camera exists.
  static Future<void> helpFromOnboarding(BuildContext context) {
    return openHelp(context, helpActions(context));
  }

  /// Help: setting up a camera on the home network.
  static Future<void> sameWifi(BuildContext context) {
    return overLive<void>(
      context,
      () => openHelpArticle(context, 'lan_setup', helpActions(context)),
    );
  }

  /// Help: reaching a camera away from home.
  static Future<void> awayFromHome(BuildContext context) {
    return overLive<void>(
      context,
      () => openRemoteAccessWizard(context, helpActions(context)),
    );
  }

  /// The camera list, over Live.
  static Future<void> openCameras(BuildContext context) {
    return overLive<void>(
      context,
      () => Navigator.of(context).push<void>(
        AppPageRoute<void>(
          reduceMotion: context.reduceMotion,
          builder: (BuildContext route) => AppScaffold(
            body: CamerasScreen(
              onBack: () => Navigator.of(route).maybePop(),
              onAddCamera: () => unawaited(addCamera(route)),
              onEditCamera: (Camera camera) =>
                  unawaited(editCamera(route, camera)),
            ),
          ),
        ),
      ),
    );
  }

  /// The first-run pages again. Finishing or skipping just closes them.
  static Future<void> openIntroAgain(BuildContext context) {
    return Navigator.of(context).push<void>(
      AppPageRoute<void>(
        reduceMotion: context.reduceMotion,
        builder: (BuildContext route) => AppScaffold(
          body: OnboardingScreen(
            onFinished: () => Navigator.of(route).maybePop(),
          ),
        ),
      ),
    );
  }

  /// Settings, over Live.
  static Future<void> openSettings(BuildContext context) {
    return overLive<void>(
      context,
      () => Navigator.of(context).push<void>(
        AppPageRoute<void>(
          reduceMotion: context.reduceMotion,
          builder: (BuildContext route) => AppScaffold(
            body: SettingsScreen(
              onBack: () => Navigator.of(route).maybePop(),
              onOpenHelp: () => unawaited(openHelpHub(route)),
              onReplayIntro: () => unawaited(openIntroAgain(route)),
            ),
          ),
        ),
      ),
    );
  }
}
