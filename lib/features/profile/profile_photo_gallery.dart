import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// Swipeable cover of every profile photo, with page dots and a counter.
///
/// Used at the top of the profile (H1). With no photos it shows [fallback].
class ProfilePhotoGallery extends StatefulWidget {
  const ProfilePhotoGallery({
    required this.urls,
    required this.fallback,
    this.height = 220,
    super.key,
  });

  final List<String> urls;
  final Widget fallback;
  final double height;

  @override
  State<ProfilePhotoGallery> createState() => _ProfilePhotoGalleryState();
}

class _ProfilePhotoGalleryState extends State<ProfilePhotoGallery> {
  final _pages = PageController();
  var _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.urls;
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: urls.isEmpty
            ? widget.fallback
            : Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    key: const Key('profile-gallery'),
                    controller: _pages,
                    physics: const BouncingScrollPhysics(),
                    itemCount: urls.length,
                    onPageChanged: (page) => setState(() => _page = page),
                    itemBuilder: (context, index) => GestureDetector(
                      key: Key('profile-gallery-photo-$index'),
                      onTap: () => openProfilePhotoViewer(
                        context,
                        urls: urls,
                        start: index,
                      ),
                      child: ProfilePhoto(url: urls[index]),
                    ),
                  ),
                  // Soft shade so the dots and counter read on any photo.
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0, .3, .7, 1],
                          colors: [
                            Color(0x47101624),
                            Color(0x00101624),
                            Color(0x00101624),
                            Color(0x59101624),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (urls.length > 1) ...[
                    Positioned(
                      top: 12,
                      right: 12,
                      child: _Counter(label: '${_page + 1}/${urls.length}'),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 12,
                      child: IgnorePointer(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < urls.length; i++)
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                curve: const Cubic(0.2, 0.8, 0.2, 1),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                width: i == _page ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i == _page
                                      ? HomiziColors.white
                                      : const Color(0x8CFFFFFF),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x99172033),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          key: const Key('profile-gallery-count'),
          style: const TextStyle(
            color: HomiziColors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// One network photo that fades in and keeps a calm placeholder.
class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({required this.url, this.fit = BoxFit.cover, super.key});

  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    // Decode at screen size, not camera size, so swiping stays smooth.
    final width =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round();
    return ColoredBox(
      color: HomiziColors.line,
      child: Image.network(
        url,
        fit: fit,
        cacheWidth: width > 0 ? width : null,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, sync) => sync
            ? child
            : AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOut,
                child: child,
              ),
        errorBuilder: (context, error, stack) => const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: HomiziColors.muted,
          ),
        ),
      ),
    );
  }
}

/// A grid of every photo, three across. Tapping one opens the viewer.
class ProfilePhotoGrid extends StatelessWidget {
  const ProfilePhotoGrid({required this.urls, super.key});

  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: urls.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: .8,
      ),
      itemBuilder: (context, index) => GestureDetector(
        key: Key('profile-grid-photo-$index'),
        onTap: () => openProfilePhotoViewer(context, urls: urls, start: index),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: ProfilePhoto(url: urls[index]),
        ),
      ),
    );
  }
}

/// Full-screen swipe through all photos, closed with the Back button.
Future<void> openProfilePhotoViewer(
  BuildContext context, {
  required List<String> urls,
  int start = 0,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0xF2101624),
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondary) =>
          _PhotoViewer(urls: urls, start: start),
      transitionsBuilder: (context, animation, secondary, child) =>
          FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          ),
    ),
  );
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.urls, required this.start});

  final List<String> urls;
  final int start;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final _pages = PageController(initialPage: widget.start);
  late var _page = widget.start;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('profile-photo-viewer'),
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: widget.urls.length,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, index) => InteractiveViewer(
                maxScale: 4,
                child: Center(
                  child: ProfilePhoto(
                    url: widget.urls[index],
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 4,
              left: 4,
              child: IconButton(
                key: const Key('profile-photo-viewer-back'),
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back, color: HomiziColors.white),
              ),
            ),
            if (widget.urls.length > 1)
              Positioned(
                top: 16,
                right: 16,
                child: _Counter(label: '${_page + 1}/${widget.urls.length}'),
              ),
          ],
        ),
      ),
    );
  }
}
