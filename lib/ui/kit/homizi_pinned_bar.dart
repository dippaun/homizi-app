import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// A filter or sort row that stays at the top of a [CustomScrollView] while
/// the list scrolls under it. A soft shadow shows once content slides below.
class HomiziPinnedBar extends StatelessWidget {
  const HomiziPinnedBar({required this.child, this.height = 52, super.key});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _PinnedBarDelegate(child: child, height: height),
    );
  }
}

class _PinnedBarDelegate extends SliverPersistentHeaderDelegate {
  _PinnedBarDelegate({required this.child, required this.height});

  final Widget child;
  final double height;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final lifted = overlapsContent || shrinkOffset > 0;
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      key: const Key('pinned-filter-bar'),
      duration: still ? Duration.zero : const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: HomiziColors.white,
        boxShadow: lifted
            ? const [
                BoxShadow(
                  color: HomiziColors.hairline,
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ]
            : const [],
      ),
      alignment: Alignment.centerLeft,
      child: child,
    );
  }

  @override
  bool shouldRebuild(_PinnedBarDelegate oldDelegate) =>
      oldDelegate.child != child || oldDelegate.height != height;
}
