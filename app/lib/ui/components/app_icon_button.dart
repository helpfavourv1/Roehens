import 'package:flutter/widgets.dart';
import 'package:roehens/ui/components/app_pressable.dart';
import 'package:roehens/ui/components/app_toast.dart';
import 'package:roehens/ui/icons/app_icon.dart';
import 'package:roehens/ui/icons/app_icons.dart';
import 'package:roehens/ui/tokens/color_tokens.dart';
import 'package:roehens/ui/tokens/radius_tokens.dart';
import 'package:roehens/ui/tokens/size_tokens.dart';
import 'package:roehens/utils/context_extensions.dart';

/// Where the button sits decides its colors.
enum AppIconButtonTone {
  /// On a normal surface.
  neutral,

  /// Chosen or active.
  selected,

  /// Over video: dark plate, white glyph.
  overVideo,

  /// A toggle that is on, over video: solid accent plate.
  overVideoSelected,
}

/// A 40x40 chip inside a 48x48 hit area. A bare icon is never a control.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.tone = AppIconButtonTone.neutral,
    this.size = AppSizes.iconNavBar,
    this.weight = AppIconWeight.bold,
    this.hintOnLongPress = false,
  });

  final AppIconName icon;

  /// What the button does, for screen readers. Required.
  final String semanticLabel;
  final VoidCallback? onPressed;
  final AppIconButtonTone tone;
  final double size;
  final AppIconWeight weight;

  /// Pressing and holding shows the label, so an icon is never a mystery.
  final bool hintOnLongPress;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.colors;
    final bool enabled = onPressed != null;
    final Color plate = switch (tone) {
      AppIconButtonTone.neutral => colors.bgTertiary,
      AppIconButtonTone.selected => colors.accentWash,
      AppIconButtonTone.overVideo => colors.overlayOnVideo,
      AppIconButtonTone.overVideoSelected => colors.accent,
    };
    Color glyph = switch (tone) {
      AppIconButtonTone.neutral => colors.textPrimary,
      AppIconButtonTone.selected => colors.accent,
      AppIconButtonTone.overVideo => colors.onVideoText,
      AppIconButtonTone.overVideoSelected => colors.textOnAccent,
    };
    if (!enabled) {
      glyph = colors.textTertiary;
    }
    return AppPressable(
      onTap: onPressed,
      onLongPress: hintOnLongPress
          ? () => AppToast.show(context, message: semanticLabel)
          : null,
      borderRadius: AppRadius.allMd,
      semanticLabel: semanticLabel,
      minHitSize: const Size.square(AppSizes.touchTarget),
      child: Opacity(
        opacity: onPressed == null ? AppSizes.disabledOpacity : 1,
        child: SizedBox.square(
          dimension: AppSizes.iconChip,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: plate,
              borderRadius: AppRadius.allMd,
            ),
            child: Center(
              child: AppIcon(
                icon,
                size: size,
                color: glyph,
                weight:
                    tone == AppIconButtonTone.selected ||
                        tone == AppIconButtonTone.overVideoSelected
                    ? AppIconWeight.fill
                    : weight,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
