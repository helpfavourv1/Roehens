import 'package:flutter/widgets.dart';
import 'package:roehens/screens/home_screen.dart';

/// A Live screen with every callback harmless unless a test supplies one.
HomeScreen homeScreen({
  VoidCallback? onAdd,
  VoidCallback? onFind,
  VoidCallback? onHelp,
  VoidCallback? onCameras,
  VoidCallback? onSettings,
  VoidCallback? onSameWifi,
  VoidCallback? onAway,
}) {
  void nothing() {}
  return HomeScreen(
    onAddCamera: onAdd ?? nothing,
    onFindCameras: onFind ?? nothing,
    onEditCamera: (_) {},
    onOpenHelp: onHelp ?? nothing,
    onOpenCameras: onCameras ?? nothing,
    onOpenSettings: onSettings ?? nothing,
    onSameWifi: onSameWifi ?? nothing,
    onAwayFromHome: onAway ?? nothing,
  );
}
