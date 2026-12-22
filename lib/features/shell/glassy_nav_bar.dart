import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/shell/min_touch.dart';

/// Full-width bar docked to the bottom edge of the phone frame.
///
/// The surface runs into the bottom safe area. Icons and labels stay in
/// the band above that inset. Active tabs use a filled icon and a bold
/// label in [HomiziColors.logoOrange]. Inactive tabs use [HomiziColors.ink]
/// at [GlassyNavigationBar.inactiveOpacity].
class GlassyNavigationBar extends StatelessWidget {
  const GlassyNavigationBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.accentSelected = false,
    this.maxWidth = 480,
    super.key,
  });

  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  /// Retained so existing call sites keep compiling. Active chrome is
  /// always [HomiziColors.logoOrange] on the docked bar.
  final bool accentSelected;

  /// Retained so existing call sites keep compiling. The bar is the full
  /// width it is given; it no longer floats as a centred pill.
  final double maxWidth;

  /// Height of the tappable icon-and-label row, above the safe inset.
  static const double barHeight = 64;

  /// Side of each tab icon. Selected and idle share this size.
  static const double iconSize = 24;

  /// Ink on white at this alpha is about 6:1, so idle labels stay
  /// readable while reading as quieter than the active tab.
  static const double inactiveOpacity = 0.72;

  /// The canvas's idle tab colour.
  static const idleColor = Color(0xFF7A8396);

  /// Space the bar takes at the bottom of the screen, including the
  /// home-indicator inset the surface paints into.
  static double slotHeight(double bottomInset) => barHeight + bottomInset;

  static double bottomInsetOf(BuildContext context) {
    return bottomInsetFrom(MediaQuery.of(context));
  }

  static double bottomInsetFrom(MediaQueryData media) {
    final view = media.viewPadding.bottom;
    final padding = media.padding.bottom;
    return view > padding ? view : padding;
  }

  @override
  Widget build(BuildContext context) {
    final count = destinations.length;
    if (count == 0) {
      return const SizedBox.shrink();
    }

    final inset = bottomInsetOf(context);
    return KeyedSubtree(
      key: const Key('glassy-nav'),
      child: DecoratedBox(
        // The canvas bar: near-white, one warm hairline on top, no art.
        decoration: const BoxDecoration(
          color: Color(0xF7FFFFFF),
          border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
        ),
        child: SizedBox(
          height: slotHeight(inset),
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: _NavItem(
                        itemKey: Key('glassy-nav-item-$i'),
                        destination: destinations[i],
                        selected: i == selectedIndex,
                        // Six tabs share 390px: a point smaller keeps
                        // "Roommates" and "Priorities" whole.
                        compact: count >= 6,
                        onTap: () => onDestinationSelected(i),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.itemKey,
    required this.destination,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final Key itemKey;
  final NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.selected
        ? HomiziColors.logoOrange
        : GlassyNavigationBar.idleColor;
    final iconWidget = widget.selected
        ? (widget.destination.selectedIcon ?? widget.destination.icon)
        : widget.destination.icon;
    final hoverDuration = motionDuration(
      context,
      const Duration(milliseconds: 180),
    );
    final labelStyle =
        (Theme.of(context).textTheme.labelSmall ?? const TextStyle()).copyWith(
          fontSize: widget.compact ? 10 : 11,
          height: 1.1,
          fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w600,
          color: color,
        );
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.destination.label,
      child: FocusableActionDetector(
        onShowFocusHighlight: (show) => setState(() => _focused = show),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            key: widget.itemKey,
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedOpacity(
                  duration: hoverDuration,
                  curve: Curves.easeOutCubic,
                  opacity: _hovered && !widget.selected ? 1 : 0,
                  child: DecoratedBox(
                    key: _hovered ? const Key('glassy-nav-hover') : null,
                    decoration: const BoxDecoration(
                      color: HomiziColors.inkHover,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
                if (_focused)
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.fromBorderSide(
                        BorderSide(color: HomiziColors.logoOrange, width: 2),
                      ),
                    ),
                    child: SizedBox.expand(),
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: GlassyNavigationBar.barHeight,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Center(
                            // UI kit: a light orange pill behind the
                            // active tab's icon.
                            child: AnimatedContainer(
                              duration: hoverDuration,
                              curve: Curves.easeOutCubic,
                              width: 52,
                              height: GlassyNavigationBar.iconSize + 6,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: widget.selected
                                    ? const Color(0xFFFFF1EB)
                                    : HomiziColors.clear,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: SizedBox(
                                width: GlassyNavigationBar.iconSize,
                                height: GlassyNavigationBar.iconSize,
                                child: IconTheme(
                                  data: IconThemeData(
                                    color: color,
                                    size: GlassyNavigationBar.iconSize,
                                  ),
                                  child: iconWidget,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.destination.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: labelStyle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
