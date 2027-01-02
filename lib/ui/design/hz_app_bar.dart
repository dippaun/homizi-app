import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/ui/design/hz.dart';

/// The canvas title bar as a Scaffold app bar: the round white back button
/// (`.ib`) and a "Plain *italic*" title, the last word in Fraunces italic.
/// One Back button: it shows only while this page is the visible one.
class HzAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HzAppBar({
    this.title = '',
    this.onBack,
    this.back = true,
    this.backKey,
    this.trailing,
    this.color = Colors.white,
    super.key,
  });

  /// Shown whole. The last word is the italic accent.
  final String title;

  /// Defaults to [HomiziBackButton.leave].
  final VoidCallback? onBack;

  /// False on a tab page, which has no Back.
  final bool back;
  final Key? backKey;
  final Widget? trailing;
  final Color color;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  bool _visible(BuildContext context) {
    if (!TickerMode.valuesOf(context).enabled) {
      return false;
    }
    final route = ModalRoute.of(context);
    return route == null || route.isCurrent;
  }

  @override
  Widget build(BuildContext context) {
    final shown = homiziText(context, title).trim();
    final cut = shown.lastIndexOf(' ');
    final plain = cut < 0 ? '' : shown.substring(0, cut + 1);
    final italic = cut < 0 ? shown : shown.substring(cut + 1);
    final showBack = back && _visible(context);
    final tail = trailing;
    return ColoredBox(
      color: color,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: preferredSize.height,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
            child: Row(
              children: [
                if (showBack) ...[
                  KeyedSubtree(
                    key: backKey,
                    child: HzBackButton(
                      onPressed:
                          onBack ?? () => HomiziBackButton.leave(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: shown.isEmpty
                      ? const SizedBox.shrink()
                      : Text.rich(
                          TextSpan(
                            children: [
                              if (plain.isNotEmpty)
                                TextSpan(
                                  text: plain,
                                  style: Hz.display.copyWith(
                                    fontSize: 21,
                                    height: 1.2,
                                  ),
                                ),
                              TextSpan(
                                text: italic,
                                style: Hz.serif.copyWith(
                                  fontSize: 21,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
                ?tail,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
