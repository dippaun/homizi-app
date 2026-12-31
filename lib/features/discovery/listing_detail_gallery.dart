import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/listings/domain/photo_caption.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_final_listbar.dart';

/// The canvas listing photo: a story bar on top, back on the left and
/// compare, share and the heart on the right; the room and count on the
/// bottom left, the price on the bottom right, and the white sheet lip.
class ListingDetailGallery extends StatefulWidget {
  const ListingDetailGallery({
    required this.assets,
    required this.labels,
    required this.heroTag,
    required this.saved,
    required this.onSave,
    required this.onShare,
    required this.onReport,
    this.liked = false,
    this.onHeart,
    this.showHeart = true,
    this.onSkip,
    this.onRequestPhotos,
    this.price,
    super.key,
  });

  final List<String> assets;
  final List<String> labels;
  final String heroTag;

  /// Kept in the person's saved list.
  final bool saved;

  /// Adds or removes the home from the saved list (in the menu).
  final VoidCallback? onSave;
  final VoidCallback onShare;
  final VoidCallback onReport;

  /// The interest is on the server: the heart is filled.
  final bool liked;

  /// The heart: sends the interest ("I'm interested").
  final VoidCallback? onHeart;

  /// The owner's own home has no heart.
  final bool showHeart;

  /// Passes on the home (in the menu). Null hides the item.
  final VoidCallback? onSkip;

  /// Asks the host for more photos (in the menu). Null hides the item.
  final VoidCallback? onRequestPhotos;

  /// The monthly rent, already formatted. Null hides the price pill.
  final String? price;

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
    final heroHeight = (height * 0.46).clamp(300, 420).toDouble();
    final route = ModalRoute.of(context);
    final current = route == null || route.isCurrent;
    final price = (widget.price ?? '').trim();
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
          // Canvas shade: dark at the top and bottom so the glass reads.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x80172033),
                    Color(0x00172033),
                    Color(0x00172033),
                    Color(0x8C172033),
                  ],
                  stops: [0, 0.26, 0.62, 1],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  if (photos.length > 1)
                    IgnorePointer(
                      child: HzStorySegments(
                        key: const Key('listing-story-bar'),
                        count: photos.length,
                        index: _index,
                      ),
                    )
                  else
                    const SizedBox(height: 3),
                  const SizedBox(height: 9),
                  _overlay(context),
                ],
              ),
            ),
          ),
          if (photos.isNotEmpty)
            Positioned(
              left: 16,
              right: price.isEmpty ? 16 : 150,
              bottom: 44,
              child: Align(
                alignment: Alignment.centerLeft,
                child: HzGlassPill(
                  key: const Key('listing-photo-counter'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          homiziText(context, _labelAt(_index)),
                          key: Key('listing-gallery-caption-$_index'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _pillText,
                        ),
                      ),
                      const Text(' · ', style: _pillText),
                      Text('${_index + 1}/${photos.length}', style: _pillText),
                    ],
                  ),
                ),
              ),
            ),
          if (price.isNotEmpty)
            Positioned(
              right: 16,
              bottom: 40,
              child: HzPhotoPrice(
                key: const Key('listing-photo-price'),
                price: price,
              ),
            ),
          // The white sheet starts over the photo, as on the canvas.
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            child: IgnorePointer(
              child: Container(
                height: 27,
                alignment: Alignment.bottomCenter,
                padding: const EdgeInsets.only(bottom: 13),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Hz.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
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
      height: 42,
      child: Row(
        children: [
          const _RoundBack(),
          const Spacer(),
          _MoreMenu(
            saved: widget.saved,
            onSave: widget.onSave,
            onSkip: widget.onSkip,
            onRequestPhotos: widget.onRequestPhotos,
            onReport: widget.onReport,
          ),
          const SizedBox(width: 8),
          HzGlassButton(
            key: const Key('listing-share'),
            tooltip: 'Share',
            icon: Icons.ios_share_rounded,
            onPressed: widget.onShare,
          ),
          if (widget.showHeart) ...[
            const SizedBox(width: 8),
            HzGlassButton(
              key: const Key('listing-save'),
              tooltip: widget.liked ? 'Interest sent' : "I'm interested",
              icon: widget.liked
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              iconSize: 19,
              iconColor: widget.liked ? Hz.orange : Colors.white,
              onPressed: widget.liked ? null : widget.onHeart,
            ),
          ],
        ],
      ),
    );
  }
}

const _pillText = TextStyle(
  color: Colors.white,
  fontSize: 12,
  fontWeight: FontWeight.w700,
);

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
    return HzGlassButton(
      key: const Key('listing-back'),
      tooltip: 'Back',
      icon: Icons.chevron_left_rounded,
      iconSize: 26,
      onPressed: () => HomiziBackButton.leave(context),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return GlassIconButton(
      icon: icon,
      label: homiziText(context, tooltip),
      onPressed: onPressed,
    );
  }
}

/// The canvas compare-and-filter round. The app has no compare page, so
/// it holds the home's other actions: save to the list, skip and report.
class _MoreMenu extends StatelessWidget {
  const _MoreMenu({
    required this.saved,
    required this.onSave,
    required this.onSkip,
    required this.onReport,
    this.onRequestPhotos,
  });

  final bool saved;
  final VoidCallback? onSave;
  final VoidCallback? onSkip;
  final VoidCallback? onRequestPhotos;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    const itemStyle = TextStyle(color: HomiziColors.ink);
    return PopupMenuButton<String>(
      key: const Key('listing-more'),
      tooltip: homiziText(context, 'More'),
      padding: EdgeInsets.zero,
      color: HomiziColors.white,
      onSelected: (value) {
        switch (value) {
          case 'save':
            onSave?.call();
          case 'skip':
            onSkip?.call();
          case 'photos':
            onRequestPhotos?.call();
          case 'report':
            onReport();
        }
      },
      itemBuilder: (context) => [
        if (onSave != null)
          PopupMenuItem<String>(
            value: 'save',
            child: Text(
              homiziText(context, saved ? 'Remove from saved' : 'Save'),
              key: const Key('listing-save-list'),
              style: itemStyle,
            ),
          ),
        if (onSkip != null)
          PopupMenuItem<String>(
            value: 'skip',
            child: Text(
              homiziText(context, 'Skip'),
              key: const Key('listing-skip'),
              style: itemStyle,
            ),
          ),
        if (onRequestPhotos != null)
          PopupMenuItem<String>(
            value: 'photos',
            child: Text(
              homiziText(context, 'Request photos'),
              key: const Key('request-photos'),
              style: itemStyle,
            ),
          ),
        PopupMenuItem<String>(
          value: 'report',
          child: Text(
            homiziText(context, 'Report'),
            key: const Key('listing-report'),
            style: itemStyle,
          ),
        ),
      ],
      child: const HzGlassCircle(icon: Icons.tune_rounded),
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
