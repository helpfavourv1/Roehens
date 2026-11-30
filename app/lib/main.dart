import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:roehens/app/app.dart';
import 'package:roehens/app/app_providers.dart';
import 'package:roehens/app/boot_failure_app.dart';
import 'package:roehens/app/bootstrap.dart';
import 'package:roehens/core/errors/global_error_handler.dart';

/// Starts Roehens. Every error that escapes, in Flutter, on the platform side
/// or in a zone, goes to one handler; an unrecoverable one shows the full
/// screen fallback instead of a blank screen.
void main() {
  final GlobalErrorHandler errors = GlobalErrorHandler();
  errors.runGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    errors.installFlutterErrorHook();
    PlatformDispatcher.instance.onError = errors.onPlatformError;
    unawaited(_start(errors));
  });
}

Future<void> _start(GlobalErrorHandler errors) async {
  try {
    final AppProviders providers = await bootstrap();
    runApp(RoehensApp(providers: providers, errors: errors));
  } catch (error, stack) {
    errors.handle(error, stack);
    runApp(BootFailureApp(onRetry: () => unawaited(_start(errors))));
  }
}
