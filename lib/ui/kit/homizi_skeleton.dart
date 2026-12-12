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
      decoration: BoxDecoration(
        color: HomiziColors.white,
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
  const RowListSkeleton({this.count = 6, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return HomiziShimmer(
      key: const Key('row-list-skeleton'),
      child: ClipRect(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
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
