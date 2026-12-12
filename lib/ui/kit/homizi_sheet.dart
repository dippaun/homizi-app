import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_motion.dart';

/// How long a HOMIZI sheet takes to slide up.
const homiziSheetIn = HomiziMotion.sheetIn;

/// How long it takes to slide away.
const homiziSheetOut = HomiziMotion.sheetOut;

/// Top corners of every HOMIZI sheet.
const homiziSheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
);

/// The one bottom sheet for HOMIZI: slides up in 250 ms over a dimmed
/// backdrop, 16 px top corners, a drag handle and white surface from
/// [HomiziColors]. Reduced motion opens it without the slide.
///
/// Takes the same arguments as [showModalBottomSheet] that the app uses.
Future<T?> showHomiziSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = true,
  bool? showDragHandle,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = false,
  Color? backgroundColor,
  BoxConstraints? constraints,
}) {
  final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return showModalBottomSheet<T>(
    context: context,
    builder: builder,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    // A sheet that paints its own see-through surface keeps its own look.
    showDragHandle:
        showDragHandle ?? (backgroundColor == null || backgroundColor.a > 0),
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useRootNavigator: useRootNavigator,
    backgroundColor: backgroundColor ?? HomiziColors.white,
    barrierColor: HomiziColors.ink.withValues(alpha: 0.45),
    shape: homiziSheetShape,
    clipBehavior: Clip.antiAlias,
    constraints: constraints,
    sheetAnimationStyle: still
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: HomiziMotion.sheetIn,
            reverseDuration: HomiziMotion.sheetOut,
            curve: HomiziMotion.ease,
            reverseCurve: HomiziMotion.ease,
          ),
  );
}
