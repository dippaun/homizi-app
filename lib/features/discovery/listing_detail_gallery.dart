import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/listings/domain/photo_caption.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

/// Tall full-bleed hero with glass controls, and the full-screen gallery.
class ListingDetailGallery extends StatefulWidget {
  const ListingDetailGallery({
    required this.assets,
    required this.labels,
    required this.heroTag,
    required this.verified,
    required this.saved,
    required this.onSave,
    required this.onShare,
    required this.onReport,
    super.key,
  });

  final List<String> assets;
  final List<String> labels;
  final String heroTag;
  final bool verified;
  final bool saved;
  final VoidCallback? onSave;
  final VoidCallback onShare;
  final VoidCallback onReport;

  @override
  State<ListingDetailGallery> createState() => _ListingDetailGalleryState();
}

class _ListingDetailGalleryState extends State<ListingDetailGallery> {
  late final PageController _page;
  var _index = 0;

  @override
  void initState() {
    super.initState();
    _page = PageController();
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  List<String> get _photos =>
      widget.assets.isEmpty ? const <String>[] : widget.assets;

  String _labelAt(int index) {
    if (index < widget.labels.length &&
        widget.labels[index].trim().isNotEmpty) {
      return widget.labels[index].trim();
    }
    if (index < widget.assets.length) {
      return photoSemanticsLabel(
        roomLabel: roomLabelForAsset(widget.assets[index]),
      );
    }
    return 'Photo';
  }

  void _open() {
    if (_photos.isEmpty) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ListingPhotoGalleryPage(
          assets: _photos,
          labels: [for (var i = 0; i < _photos.length; i++) _labelAt(i)],
          initialIndex: _index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = _photos;
    final height = MediaQuery.sizeOf(context).height;
    final heroHeight = (height * 0.42).clamp(280, 400).toDouble();
    final route = ModalRoute.of(context);
    final current = route == null || route.isCurrent;
    final hero = SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photos.isEmpty)
            const ListingPhoto(fallbackAsset: 'assets/images/real/living.webp')
          else
            GestureDetector(
              key: const Key('listing-hero'),
              onTap: _open,
              child: PageView.builder(
                controller: _page,
                itemCount: photos.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (context, index) {
                  return ListingPhoto(
                    asset: photos[index],
                    semanticLabel: _labelAt(index),
                  );
                },
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_overlay(context)],
              ),
            ),
          ),
          if (photos.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 20,
              child: IgnorePointer(
                child: Center(
                  child: HomiziPageDots(count: photos.length, index: _index),
                ),
              ),
            ),
          Positioned(
            left: 16,
            right: 96,
            bottom: 46,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.verified) ...[
                  const _VerifiedPropertyBadge(),
                  const SizedBox(height: 8),
                ],
                if (photos.isNotEmpty)
                  _GlassPillText(
                    key: Key('listing-gallery-caption-$_index'),
                    text: homiziText(context, _labelAt(_index)),
                  ),
              ],
            ),
          ),
          if (photos.isNotEmpty)
            Positioned(
              right: 16,
              bottom: 46,
              child: _Counter(index: _index, total: photos.length),
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HeroMode(
          enabled: current && TickerMode.valuesOf(context).enabled,
          child: Hero(tag: widget.heroTag, child: hero),
        ),
      ],
    );
  }

  Widget _overlay(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            children: [
              const _RoundBack(),
              const Spacer(),
              _RoundIconButton(
                key: const Key('listing-save'),
                tooltip: widget.saved ? 'Remove save' : 'Save',
                icon: widget.saved ? Icons.bookmark : Icons.bookmark_border,
                color: HomiziColors.logoOrange,
                onPressed: widget.onSave,
              ),
              const SizedBox(width: 8),
              _RoundIconButton(
                key: const Key('listing-share'),
                tooltip: 'Share',
                icon: Icons.share_outlined,
                onPressed: widget.onShare,
              ),
              const SizedBox(width: 8),
              _ReportMenu(onReport: widget.onReport),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundBack extends StatelessWidget {
  const _RoundBack();

  @override
  Widget build(BuildContext context) {
    if (!TickerMode.valuesOf(context).enabled) {
      return const SizedBox.shrink();
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return const SizedBox.shrink();
    }
    return _RoundIconButton(
      key: const Key('listing-back'),
      tooltip: 'Back',
      icon: Icons.arrow_back,
      onPressed: () => HomiziBackButton.leave(context),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color = HomiziColors.ink,
    super.key,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GlassIconButton(
      icon: icon,
      label: homiziText(context, tooltip),
      color: color,
      onPressed: onPressed,
    );
  }
}

class _ReportMenu extends StatelessWidget {
  const _ReportMenu({required this.onReport});

  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.glassStrong,
      shape: const CircleBorder(
        side: BorderSide(color: HomiziColors.glassEdge),
      ),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<String>(
        key: const Key('listing-more'),
        tooltip: homiziText(context, 'More'),
        padding: EdgeInsets.zero,
        color: HomiziColors.white,
        onSelected: (value) {
          if (value == 'report') {
            onReport();
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            value: 'report',
            child: Text(
              homiziText(context, 'Report'),
              key: const Key('listing-report'),
              style: const TextStyle(color: HomiziColors.ink),
            ),
          ),
        ],
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.more_horiz, color: HomiziColors.ink, size: 22),
        ),
      ),
    );
  }
}

class _VerifiedPropertyBadge extends StatelessWidget {
  const _VerifiedPropertyBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('listing-verified-property'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: HomiziColors.glassStrong,
        border: Border.all(color: HomiziColors.glassEdge),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified, size: 16, color: HomiziColors.success),
          const SizedBox(width: 6),
          Text(
            homiziText(context, 'Verified Property'),
            style: const TextStyle(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.index, required this.total});

  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('listing-photo-counter'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: HomiziColors.glassStrong,
        border: Border.all(color: HomiziColors.glassEdge),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        '${index + 1}/$total',
        style: const TextStyle(
          color: HomiziColors.ink,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }
}

/// Full-screen swipe of the same photos. One back button.
class ListingPhotoGalleryPage extends StatefulWidget {
  const ListingPhotoGalleryPage({
    required this.assets,
    required this.labels,
    required this.initialIndex,
    super.key,
  });

  final List<String> assets;
  final List<String> labels;
  final int initialIndex;

  @override
  State<ListingPhotoGalleryPage> createState() =>
      _ListingPhotoGalleryPageState();
}

class _ListingPhotoGalleryPageState extends State<ListingPhotoGalleryPage> {
  late final PageController _page;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.assets.length - 1);
    _page = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = _index < widget.labels.length
        ? widget.labels[_index]
        : 'Photo';
    return Scaffold(
      key: const Key('listing-gallery'),
      backgroundColor: HomiziColors.night,
      body: Stack(
        children: [
          PageView.builder(
            controller: _page,
            itemCount: widget.assets.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) {
              return ListingPhoto(
                asset: widget.assets[index],
                semanticLabel: index < widget.labels.length
                    ? widget.labels[index]
                    : 'Photo',
              );
            },
          ),
          Positioned(
            left: 12,
            top: 0,
            child: SafeArea(
              child: _RoundIconButton(
                tooltip: 'Back',
                icon: Icons.arrow_back,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ColoredBox(
              color: HomiziColors.white,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          homiziText(context, label),
                          style: const TextStyle(
                            color: HomiziColors.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${_index + 1}/${widget.assets.length}',
                        style: const TextStyle(
                          color: HomiziColors.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassPillText extends StatelessWidget {
  const _GlassPillText({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: HomiziColors.glassStrong,
        border: Border.all(color: HomiziColors.glassEdge),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: HomiziColors.ink,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// "Look around": a strip of the home's photos that opens the full gallery.
class ListingLookAround extends StatelessWidget {
  const ListingLookAround({
    required this.assets,
    required this.labels,
    this.compact = false,
    super.key,
  });

  final List<String> assets;
  final List<String> labels;

  /// Small square thumbnails with no heading, for the strip under the photo.
  final bool compact;

  String _label(int i) => i < labels.length && labels[i].trim().isNotEmpty
      ? labels[i].trim()
      : photoSemanticsLabel(roomLabel: roomLabelForAsset(assets[i]));

  @override
  Widget build(BuildContext context) {
    if (assets.length < 2) {
      return const SizedBox.shrink();
    }
    if (compact) {
      return SizedBox(
        key: const Key('listing-look-around'),
        height: 68,
        child: ListView.separated(
          key: const Key('listing-thumb-strip'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: assets.length,
          separatorBuilder: (context, index) => const SizedBox(width: 10),
          itemBuilder: (context, index) => Semantics(
            button: true,
            label: homiziText(context, _label(index)),
            child: GestureDetector(
              key: Key('listing-thumb-$index'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => ListingPhotoGalleryPage(
                    assets: assets,
                    labels: [for (var i = 0; i < assets.length; i++) _label(i)],
                    initialIndex: index,
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox.square(
                  dimension: 68,
                  child: ListingPhoto(asset: assets[index]),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Column(
      key: const Key('listing-look-around'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Look around'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: HomiziColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: ListView.separated(
            key: const Key('listing-thumb-strip'),
            scrollDirection: Axis.horizontal,
            itemCount: assets.length,
            separatorBuilder: (context, index) => const SizedBox(width: 10),
            itemBuilder: (context, index) => Semantics(
              button: true,
              label: homiziText(context, _label(index)),
              child: GestureDetector(
                key: Key('listing-thumb-$index'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => ListingPhotoGalleryPage(
                      assets: assets,
                      labels: [
                        for (var i = 0; i < assets.length; i++) _label(i),
                      ],
                      initialIndex: index,
                    ),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    width: 150,
                    child: ListingPhoto(asset: assets[index]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
