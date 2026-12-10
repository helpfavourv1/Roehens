import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:roehens/app/app_providers.dart';
import 'package:roehens/app/app_scope.dart';
import 'package:roehens/app/launch_controller.dart';
import 'package:roehens/app/lifecycle_observer.dart';
import 'package:roehens/app/routes.dart';
import 'package:roehens/core/errors/app_error.dart';
import 'package:roehens/core/errors/global_error_handler.dart';
import 'package:roehens/core/models/app_settings.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/l10n/app_localizations.dart';
import 'package:roehens/screens/fatal_error_screen.dart';
import 'package:roehens/screens/local_network_rationale_screen.dart';
import 'package:roehens/screens/main_shell.dart';
import 'package:roehens/screens/onboarding_screen.dart';
import 'package:roehens/ui/components/app_page_route.dart';
import 'package:roehens/ui/tokens/app_tokens.dart';
import 'package:roehens/ui/tokens/size_tokens.dart';
import 'package:roehens/utils/context_extensions.dart';

/// The whole app. A plain widgets-library host (no Material, which is leaving
/// the SDK): the design tokens and the providers sit above the navigator so
/// menus, toasts and sheets can read them too.
class RoehensApp extends StatefulWidget {
  const RoehensApp({super.key, required this.providers, required this.errors});

  final AppProviders providers;
  final GlobalErrorHandler errors;

  @override
  State<RoehensApp> createState() => _RoehensAppState();
}

class _RoehensAppState extends State<RoehensApp> {
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  late final LaunchController _launch = LaunchController(widget.providers);
  late final AppLifecycleObserver _lifecycle = AppLifecycleObserver(
    widget.providers,
  );
  bool _fatalShown = false;

  @override
  void initState() {
    super.initState();
    _lifecycle.attach();
    widget.errors.fatalError.addListener(_onFatal);
    unawaited(_launch.begin());
  }

  @override
  void dispose() {
    widget.errors.fatalError.removeListener(_onFatal);
    _lifecycle.detach();
    _launch.dispose();
    super.dispose();
  }

  /// An unrecoverable error puts the calm full-screen fallback over the app.
  void _onFatal() {
    final AppError? error = widget.errors.fatalError.value;
    final NavigatorState? navigator = _navigator.currentState;
    if (error == null || _fatalShown || navigator == null) {
      return;
    }
    _fatalShown = true;
    unawaited(
      navigator
          .push<void>(
            AppPageRoute<void>(
              fullscreenDialog: true,
              builder: (BuildContext _) => PopScope(
                canPop: false,
                child: FatalErrorScreen(
                  onRetry: () {
                    widget.errors.clearFatal();
                    _navigator.currentState?.pop();
                  },
                ),
              ),
            ),
          )
          .whenComplete(() => _fatalShown = false),
    );
  }

  Brightness _brightness(BuildContext context, AppThemeMode mode) {
    return switch (mode) {
      AppThemeMode.light => Brightness.light,
      AppThemeMode.dark => Brightness.dark,
      AppThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppProviders app = widget.providers;
    final AppTokensData dark = AppTokensData.resolve(
      brightness: Brightness.dark,
    );
    return AppScope(
      providers: app,
      child: ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[app.theme, app.locale]),
        builder: (BuildContext context, Widget? _) {
          return WidgetsApp(
            navigatorKey: _navigator,
            title: 'Roehens',
            color: dark.colors.bgPrimary,
            locale: app.locale.value,
            localizationsDelegates: const <LocalizationsDelegate<Object?>>[
              AppLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) {
                  return AppPageRoute<T>(
                    settings: settings,
                    builder: builder,
                    reduceMotion: context.reduceMotion,
                  );
                },
            builder: (BuildContext context, Widget? navigator) {
              final AppTokensData tokens = AppTokensData.resolve(
                brightness: _brightness(context, app.theme.value),
              );
              return MediaQuery.withClampedTextScaling(
                minScaleFactor: 1,
                maxScaleFactor: AppSizes.maxTextScale,
                child: AppTokens(
                  data: tokens,
                  child: DefaultTextStyle(
                    style: tokens.typography.body.copyWith(
                      color: tokens.colors.textPrimary,
                    ),
                    child: navigator!,
                  ),
                ),
              );
            },
            home: _Launch(controller: _launch),
          );
        },
      ),
    );
  }
}

/// The first screen: onboarding, the local network explanation, or the app.
class _Launch extends StatelessWidget {
  const _Launch({required this.controller});

  final LaunchController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        return switch (controller.step) {
          LaunchStep.starting => ColoredBox(
            color: context.colors.bgPrimary,
            child: const SizedBox.expand(),
          ),
          LaunchStep.onboarding => OnboardingScreen(
            onFinished: () => unawaited(controller.onboardingFinished()),
            onOpenHelp: () => unawaited(AppRoutes.helpFromOnboarding(context)),
          ),
          LaunchStep.rationale => LocalNetworkRationaleScreen(
            onDone: () => unawaited(controller.rationaleDone()),
          ),
          LaunchStep.ready => MainShell(
            onAddCamera: () => unawaited(AppRoutes.addCamera(context)),
            onFindCameras: () => unawaited(AppRoutes.findCameras(context)),
            onEditCamera: (Camera camera) =>
                unawaited(AppRoutes.editCamera(context, camera)),
            onOpenHelp: () => unawaited(AppRoutes.openHelpHub(context)),
            onOpenCameras: () => unawaited(AppRoutes.openCameras(context)),
            onOpenSettings: () => unawaited(AppRoutes.openSettings(context)),
            onSameWifi: () => unawaited(AppRoutes.sameWifi(context)),
            onAwayFromHome: () => unawaited(AppRoutes.awayFromHome(context)),
          ),
        };
      },
    );
  }
}
