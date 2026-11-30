import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:roehens/l10n/app_localizations.dart';
import 'package:roehens/ui/components/app_button.dart';
import 'package:roehens/ui/components/app_error_state.dart';
import 'package:roehens/ui/components/app_scaffold.dart';
import 'package:roehens/ui/icons/app_icons.dart';
import 'package:roehens/ui/tokens/app_tokens.dart';

/// Shown only when the app could not even start (its storage or services
/// failed before the providers existed). It has no providers, so it offers
/// Try again and nothing else.
class BootFailureApp extends StatelessWidget {
  const BootFailureApp({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppTokensData tokens = AppTokensData.resolve(
      brightness: Brightness.dark,
    );
    return WidgetsApp(
      color: tokens.colors.bgPrimary,
      localizationsDelegates: const <LocalizationsDelegate<Object?>>[
        AppLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) {
        return PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (
            BuildContext c,
            Animation<double> a,
            Animation<double> s,
          ) => builder(c),
        );
      },
      builder: (BuildContext context, Widget? child) {
        return AppTokens(
          data: tokens,
          child: DefaultTextStyle(
            style: tokens.typography.body.copyWith(
              color: tokens.colors.textPrimary,
            ),
            child: child!,
          ),
        );
      },
      home: Builder(
        builder: (BuildContext context) {
          final AppLocalizations l10n = AppLocalizations.of(context);
          return AppScaffold(
            body: AppErrorState(
              icon: AppIconName.warning,
              title: l10n.fatalTitle,
              message: l10n.fatalBody,
              primaryLabel: l10n.fatalRetry,
              onPrimary: onRetry,
            ),
          );
        },
      ),
    );
  }
}
