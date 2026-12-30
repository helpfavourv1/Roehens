import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:roehens/app/app_providers.dart';
import 'package:roehens/app/app_scope.dart';
import 'package:roehens/core/errors/app_error.dart';
import 'package:roehens/core/errors/error_class.dart';
import 'package:roehens/core/errors/result.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/core/services/camera_repository.dart';
import 'package:roehens/l10n/app_localizations.dart';
import 'package:roehens/screens/support/screen_labels.dart';
import 'package:roehens/ui/components/app_button.dart';
import 'package:roehens/ui/components/app_dialog.dart';
import 'package:roehens/ui/components/app_list_row.dart';
import 'package:roehens/ui/components/app_section.dart';
import 'package:roehens/ui/components/app_sheet.dart';
import 'package:roehens/ui/components/app_toast.dart';
import 'package:roehens/ui/icons/app_icons.dart';

enum _Choice { refresh, fullscreen, edit, delete }

/// The press-and-hold menu of a Live tile.
Future<void> showTileMenu(
  BuildContext context, {
  required Camera camera,
  required VoidCallback onFullscreen,
  required VoidCallback onEdit,
}) async {
  final AppProviders app = AppScope.of(context);
  final AppLocalizations l10n = AppLocalizations.of(context);
  final _Choice? choice = await showAppSheet<_Choice>(
    context,
    title: camera.name,
    dismissLabel: l10n.settingsDeleteCancel,
    builder: (BuildContext sheet) {
      Widget row(String title, AppIconName icon, _Choice value) {
        return AppListRow(
          title: title,
          leading: icon,
          showChevron: false,
          onTap: () => Navigator.of(sheet).pop(value),
        );
      }

      return AppSection(
        children: <Widget>[
          row(l10n.tileRefresh, AppIconName.refresh, _Choice.refresh),
          row(l10n.tileFullscreen, AppIconName.cameraDome, _Choice.fullscreen),
          row(l10n.tileEdit, AppIconName.settings, _Choice.edit),
          row(l10n.actionDelete, AppIconName.delete, _Choice.delete),
        ],
      );
    },
  );
  if (!context.mounted) {
    return;
  }
  switch (choice) {
    case null:
      return;
    case _Choice.refresh:
      unawaited(app.live.retry(camera.id));
    case _Choice.fullscreen:
      onFullscreen();
    case _Choice.edit:
      onEdit();
    case _Choice.delete:
      await _confirmDelete(context, app, l10n, camera);
  }
}

Future<void> _confirmDelete(
  BuildContext context,
  AppProviders app,
  AppLocalizations l10n,
  Camera camera,
) async {
  final bool? yes = await showAppDialog<bool>(
    context,
    dismissLabel: l10n.settingsDeleteCancel,
    builder: (BuildContext dialog) {
      return AppDialog(
        title: camera.name,
        message: l10n.tileDeleteBody,
        actions: <AppDialogAction>[
          AppDialogAction(
            label: l10n.actionDelete,
            kind: AppButtonKind.destructive,
            onPressed: () => Navigator.of(dialog).pop(true),
          ),
          AppDialogAction(
            label: l10n.settingsDeleteCancel,
            onPressed: () => Navigator.of(dialog).pop(false),
          ),
        ],
      );
    },
  );
  if (yes != true || !context.mounted) {
    return;
  }
  final Result<DeletedCamera> result = await app.cameras.delete(camera.id);
  if (!context.mounted) {
    return;
  }
  final DeletedCamera? deleted = result.valueOrNull;
  if (deleted == null) {
    AppToast.show(
      context,
      message: errorMessage(
        l10n,
        result.errorOrNull ?? const AppError(ErrorClass.fatal),
      ),
    );
    return;
  }
  app.undo.offer(deleted);
  AppToast.show(
    context,
    message: l10n.cameraDeleted(camera.name),
    actionLabel: l10n.actionUndo,
    duration: app.undo.window,
    onAction: () => unawaited(app.undo.undo()),
  );
}
