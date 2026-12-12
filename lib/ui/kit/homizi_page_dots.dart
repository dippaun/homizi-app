import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// Page dots for a photo gallery. The current dot stretches into an orange
/// pill over 200 ms. Hidden for a single photo.
class HomiziPageDots extends StatelessWidget {
  const HomiziPageDots({
    required this.count,
    required this.index,
    this.max = 7,
    super.key,
  });

  final int count;
  final int index;

  /// Galleries longer than this show a window of dots around [index].
  final int max;

  @override
  Widget build(BuildContext context) {
    if (count < 2) {
      return const SizedBox.shrink();
    }
    final still = MediaQuery.disableAnimationsOf(context);
    final shown = count < max ? count : max;
    var first = index - shown ~/ 2;
    if (first < 0) first = 0;
    if (first > count - shown) first = count - shown;
    return Semantics(
      label: 'Photo ${index + 1} of $count',
      child: ExcludeSemantics(
        child: Row(
          key: const Key('photo-page-dots'),
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = first; i < first + shown; i++)
              AnimatedContainer(
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == index ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == index
                      ? HomiziColors.logoOrange
                      : HomiziColors.white.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33000000), blurRadius: 3),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A swipeable photo [PageView] with [HomiziPageDots] along its bottom edge.
class HomiziDotsPageView extends StatefulWidget {
  const HomiziDotsPageView({
    required this.itemCount,
    required this.itemBuilder,
    this.dotsBottom = 10,
    super.key,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double dotsBottom;

  @override
  State<HomiziDotsPageView> createState() => _HomiziDotsPageViewState();
}

class _HomiziDotsPageViewState extends State<HomiziDotsPageView> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: widget.itemCount,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: widget.itemBuilder,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: widget.dotsBottom,
          child: IgnorePointer(
            child: Center(
              child: HomiziPageDots(count: widget.itemCount, index: _index),
            ),
          ),
        ),
      ],
    );
  }
}
