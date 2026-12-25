import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// Shimmer for skeleton loading. One gradient sweeps over every bone below
/// it every 1.2 s. Colours come from [HomiziColors]. Reduced motion, or a
/// muted ticker, keeps the bones still.
///
/// Skeletons are empty placeholder shapes only. They never draw demo
/// names, prices, dates or photos.
class HomiziShimmer extends StatefulWidget {
  const HomiziShimmer({required this.child, super.key});

  final Widget child;

  @override
  State<HomiziShimmer> createState() => _HomiziShimmerState();
}

class _HomiziShimmerState extends State<HomiziShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    if (still) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      container: true,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _sweep,
          child: widget.child,
          builder: (context, child) {
            final t = _sweep.value;
            return ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment(-1.6 + t * 3.2, 0),
                end: Alignment(-0.6 + t * 3.2, 0),
                colors: const [
                  HomiziColors.line,
                  HomiziColors.soft,
                  HomiziColors.line,
                ],
              ).createShader(bounds),
              child: child,
            );
          },
        ),
      ),
    );
  }
}

/// One grey bone. Put several inside a [HomiziShimmer].
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({this.width, this.height = 12, this.radius = 8, super.key});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: HomiziColors.line,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Placeholder in the shape of a home card: photo, two text lines, a chip row.
class ListingCardSkeleton extends StatelessWidget {
  const ListingCardSkeleton({this.photoHeight = 180, super.key});

  final double photoHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      // No fill: the sweep paints every solid pixel, so a filled card would
      // hide its own bones.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HomiziColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(height: photoHeight, radius: 14),
          const SizedBox(height: 12),
          const FractionallySizedBox(
            widthFactor: 0.7,
            child: SkeletonBox(height: 16),
          ),
          const SizedBox(height: 8),
          const FractionallySizedBox(widthFactor: 0.45, child: SkeletonBox()),
          const SizedBox(height: 12),
          const Row(
            children: [
              SkeletonBox(width: 64, height: 24, radius: 12),
              SizedBox(width: 8),
              SkeletonBox(width: 64, height: 24, radius: 12),
              SizedBox(width: 8),
              SkeletonBox(width: 48, height: 24, radius: 12),
            ],
          ),
        ],
      ),
    );
  }
}

/// Placeholder in the shape of a list row: round avatar and two lines.
class ListRowSkeleton extends StatelessWidget {
  const ListRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SkeletonBox(width: 48, height: 48, radius: 24),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: 0.55,
                  child: SkeletonBox(height: 14),
                ),
                SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: 0.85,
                  child: SkeletonBox(height: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A scroll-free column of home card skeletons for a list that is loading.
class ListingListSkeleton extends StatelessWidget {
  const ListingListSkeleton({
    this.count = 3,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 0),
    super.key,
  });

  final int count;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return HomiziShimmer(
      key: const Key('listing-list-skeleton'),
      child: ClipRect(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: padding,
          child: Column(
            children: [
              for (var i = 0; i < count; i++) const ListingCardSkeleton(),
            ],
          ),
        ),
      ),
    );
  }
}

/// A scroll-free column of row skeletons for chats, likes and leads.
class RowListSkeleton extends StatelessWidget {
  const RowListSkeleton({
    this.count = 6,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 0),
    super.key,
  });

  final int count;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return HomiziShimmer(
      key: const Key('row-list-skeleton'),
      child: ClipRect(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: padding,
          child: Column(
            children: [for (var i = 0; i < count; i++) const ListRowSkeleton()],
          ),
        ),
      ),
    );
  }
}

/// Listing detail while it opens: tall photo, title lines, fact chips.
class ListingDetailSkeleton extends StatelessWidget {
  const ListingDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final photo = MediaQuery.sizeOf(context).height * 0.42;
    return HomiziShimmer(
      key: const Key('listing-detail-skeleton'),
      child: ClipRect(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: photo, radius: 0),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      widthFactor: 0.75,
                      child: SkeletonBox(height: 22),
                    ),
                    SizedBox(height: 10),
                    FractionallySizedBox(
                      widthFactor: 0.5,
                      child: SkeletonBox(height: 14),
                    ),
                    SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(child: SkeletonBox(height: 56, radius: 14)),
                        SizedBox(width: 10),
                        Expanded(child: SkeletonBox(height: 56, radius: 14)),
                        SizedBox(width: 10),
                        Expanded(child: SkeletonBox(height: 56, radius: 14)),
                      ],
                    ),
                    SizedBox(height: 20),
                    SkeletonBox(),
                    SizedBox(height: 8),
                    SkeletonBox(),
                    SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: 0.6,
                      child: SkeletonBox(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A swipe deck while the first cards load: one tall card, three buttons.
class DeckSkeleton extends StatelessWidget {
  const DeckSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final photo = MediaQuery.sizeOf(context).height * 0.5;
    return _SkeletonPage(
      name: 'deck-skeleton',
      children: [
        SkeletonBox(height: photo, radius: 24),
        const SizedBox(height: 20),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SkeletonBox(width: 56, height: 56, radius: 28),
            SizedBox(width: 24),
            SkeletonBox(width: 56, height: 56, radius: 28),
            SizedBox(width: 24),
            SkeletonBox(width: 56, height: 56, radius: 28),
          ],
        ),
      ],
    );
  }
}

/// A person or a single record while it opens: round photo, name, three
/// tiles, then rows.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SkeletonPage(
      name: 'profile-skeleton',
      children: [
        SizedBox(height: 12),
        Center(child: SkeletonBox(width: 112, height: 112, radius: 56)),
        SizedBox(height: 16),
        Center(child: SkeletonBox(width: 160, height: 20)),
        SizedBox(height: 10),
        Center(child: SkeletonBox(width: 110)),
        SizedBox(height: 24),
        _TileRowSkeleton(),
        SizedBox(height: 20),
        ListRowSkeleton(),
        ListRowSkeleton(),
        ListRowSkeleton(),
      ],
    );
  }
}

/// A numbers page while it loads: a header card, tiles, then rows.
class StatsSkeleton extends StatelessWidget {
  const StatsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SkeletonPage(
      name: 'stats-skeleton',
      children: [
        SkeletonBox(height: 132, radius: 24),
        SizedBox(height: 16),
        _TileRowSkeleton(),
        SizedBox(height: 20),
        SkeletonBox(width: 140, height: 16),
        SizedBox(height: 8),
        ListRowSkeleton(),
        ListRowSkeleton(),
        ListRowSkeleton(),
      ],
    );
  }
}

/// A chat while it opens: bubbles on both sides.
class ChatSkeleton extends StatelessWidget {
  const ChatSkeleton({super.key});

  static const _widths = [0.62, 0.48, 0.7, 0.36, 0.56, 0.44];

  @override
  Widget build(BuildContext context) {
    return _SkeletonPage(
      name: 'chat-skeleton',
      children: [
        for (final (index, width) in _widths.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Align(
              alignment: index.isEven
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: width,
                child: const SkeletonBox(height: 44, radius: 18),
              ),
            ),
          ),
      ],
    );
  }
}

/// A form while it opens: a heading, then label and field pairs.
class FormSkeleton extends StatelessWidget {
  const FormSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return _SkeletonPage(
      name: 'form-skeleton',
      children: [
        const SizedBox(height: 12),
        const SkeletonBox(width: 200, height: 24),
        const SizedBox(height: 24),
        for (var i = 0; i < 4; i++) ...const [
          SkeletonBox(width: 96),
          SizedBox(height: 10),
          SkeletonBox(height: 52, radius: 16),
          SizedBox(height: 20),
        ],
      ],
    );
  }
}

/// Three equal tiles side by side.
class _TileRowSkeleton extends StatelessWidget {
  const _TileRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: SkeletonBox(height: 72, radius: 16)),
        SizedBox(width: 10),
        Expanded(child: SkeletonBox(height: 72, radius: 16)),
        SizedBox(width: 10),
        Expanded(child: SkeletonBox(height: 72, radius: 16)),
      ],
    );
  }
}

/// One shimmering page of bones that never scrolls or overflows.
class _SkeletonPage extends StatelessWidget {
  const _SkeletonPage({required this.name, required this.children});

  final String name;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return HomiziShimmer(
      key: Key(name),
      child: ClipRect(
        child: SingleChildScrollView(
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
  }
}
