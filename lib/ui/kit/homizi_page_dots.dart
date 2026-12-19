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

/// Story-style photo bars: each bar fills over [HomiziStoryBars.step], then
/// the gallery moves to the next photo.
abstract final class HomiziStoryBars {
  /// Time each photo stays before the next one.
  static const step = Duration(seconds: 4);

  /// Off in widget tests, so `pumpAndSettle` is not kept waiting forever.
  static bool autoplay = true;
}

/// A swipeable photo [PageView] with [HomiziPageDots] along its bottom edge.
///
/// With [storyTop] set it shows story bars at that height instead, and
/// moves to the next photo every [HomiziStoryBars.step].
class HomiziDotsPageView extends StatefulWidget {
  const HomiziDotsPageView({
    required this.itemCount,
    required this.itemBuilder,
    this.dotsBottom = 10,
    this.storyTop,
    super.key,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double dotsBottom;
  final double? storyTop;

  @override
  State<HomiziDotsPageView> createState() => _HomiziDotsPageViewState();
}

class _HomiziDotsPageViewState extends State<HomiziDotsPageView>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  final PageController _pages = PageController();
  late final AnimationController _bar;

  @override
  void initState() {
    super.initState();
    // Made here, never lazily: a first read inside dispose would try to
    // make a ticker while the tree is being torn down.
    _bar = AnimationController(vsync: this, duration: HomiziStoryBars.step)
      ..addStatusListener(_onBarDone);
  }

  bool get _story => widget.storyTop != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  void _restart() {
    if (!_story) return;
    final still =
        MediaQuery.disableAnimationsOf(context) || !HomiziStoryBars.autoplay;
    if (still || widget.itemCount < 2) {
      _bar.value = 1;
      return;
    }
    // Start after this frame, not while the tree is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bar.forward(from: 0);
    });
  }

  void _onBarDone(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted || !_pages.hasClients) {
      return;
    }
    if (!HomiziStoryBars.autoplay || widget.itemCount < 2) return;
    final next = (_index + 1) % widget.itemCount;
    if (next == 0) {
      _pages.jumpToPage(0);
    } else {
      _pages.animateToPage(
        next,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _bar.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pages,
          itemCount: widget.itemCount,
          onPageChanged: (i) {
            setState(() => _index = i);
            _restart();
          },
          itemBuilder: widget.itemBuilder,
        ),
        if (_story)
          Positioned(
            left: 14,
            right: 14,
            top: widget.storyTop,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _bar,
                builder: (context, _) => _StoryBars(
                  count: widget.itemCount,
                  index: _index,
                  progress: _bar.value,
                ),
              ),
            ),
          )
        else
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

class _StoryBars extends StatelessWidget {
  const _StoryBars({
    required this.count,
    required this.index,
    required this.progress,
  });

  final int count;
  final int index;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Photo ${index + 1} of $count',
      child: Row(
        key: const Key('photo-story-bars'),
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: _bar(_fill(i))),
          ],
        ],
      ),
    );
  }

  double _fill(int i) {
    if (i < index) return 1;
    return i == index ? progress : 0;
  }

  Widget _bar(double fill) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0x59FFFFFF)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fill,
              child: const ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ],
        ),
      ),
    );
  }
}
