import 'package:flutter/widgets.dart';
import 'package:roehens/app/app_providers.dart';
import 'package:roehens/app/app_scope.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/screens/home_screen.dart';
import 'package:roehens/ui/components/app_scaffold.dart';
import 'package:roehens/widgets/banner_ad_slot.dart';

/// Live, the home of the app, with the banner ad slot at the bottom edge.
///
/// Cameras, Settings and Help are separate screens opened from Live's header,
/// each with its own back arrow; there is no bottom bar. The slot collapses
/// under the keyboard and whenever another screen is open over Live (C8.4).
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.onAddCamera,
    required this.onFindCameras,
    required this.onEditCamera,
    required this.onOpenHelp,
    required this.onOpenCameras,
    required this.onOpenSettings,
    required this.onSameWifi,
    required this.onAwayFromHome,
  });

  final VoidCallback onAddCamera;
  final VoidCallback onFindCameras;
  final ValueChanged<Camera> onEditCamera;
  final VoidCallback onOpenHelp;
  final VoidCallback onOpenCameras;
  final VoidCallback onOpenSettings;
  final VoidCallback onSameWifi;
  final VoidCallback onAwayFromHome;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  bool _keyboardUp = false;
  int _widthDp = 0;

  /// Tells the ad slot about the keyboard and the width it may use. The
  /// provider notifies its listeners, so this runs after the frame.
  void _reportLayout(AppProviders app, MediaQueryData media) {
    final bool keyboard = media.viewInsets.bottom > 0;
    final int width = media.size.width.floor();
    if (keyboard == _keyboardUp && width == _widthDp) {
      return;
    }
    _keyboardUp = keyboard;
    _widthDp = width;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      app.adState.setKeyboardVisible(visible: keyboard);
      app.adState.setAvailableWidth(width);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppProviders app = AppScope.of(context);
    _reportLayout(app, MediaQuery.of(context));
    return AppScaffold(
      body: HomeScreen(
        onAddCamera: widget.onAddCamera,
        onFindCameras: widget.onFindCameras,
        onEditCamera: widget.onEditCamera,
        onOpenHelp: widget.onOpenHelp,
        onOpenCameras: widget.onOpenCameras,
        onOpenSettings: widget.onOpenSettings,
        onSameWifi: widget.onSameWifi,
        onAwayFromHome: widget.onAwayFromHome,
      ),
      bottomEmbed: BannerAdSlot(
        state: app.adState,
        viewBuilder: (Object view) =>
            view is Widget ? view : const SizedBox.shrink(),
      ),
    );
  }
}
