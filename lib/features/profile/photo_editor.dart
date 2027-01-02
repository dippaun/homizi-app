import 'dart:async';
import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';
import 'package:image/image.dart' as img;

/// Longest side kept for a stored profile photo. Phone photos are far larger
/// than a profile ever shows, and the editor stays quick on a phone browser.
const profilePhotoMaxSide = 1600;

/// Side of the square profile photo (avatar) that is stored.
const profileAvatarSide = 1024;

/// One crop shape the person can pick. A null [ratio] is a free crop.
class PhotoRatio {
  const PhotoRatio(this.label, this.ratio);

  final String label;

  /// Width divided by height. Null lets the person drag any shape.
  final double? ratio;
}

const photoRatios = <PhotoRatio>[
  PhotoRatio('1:1', 1),
  PhotoRatio('4:5', 4 / 5),
  PhotoRatio('16:9', 16 / 9),
  PhotoRatio('Free', null),
];

/// Decodes a picked file, applies its camera rotation, shrinks it to
/// [profilePhotoMaxSide] and returns a JPEG. Null when the bytes are not an
/// image the app can read.
Future<Uint8List?> prepareForEditing(Uint8List bytes) async {
  await Future<void>.delayed(Duration.zero);
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Object {
    return null;
  }
  if (decoded == null) {
    return null;
  }
  decoded = img.bakeOrientation(decoded);
  final longest = decoded.width > decoded.height
      ? decoded.width
      : decoded.height;
  if (longest > profilePhotoMaxSide) {
    decoded = decoded.width >= decoded.height
        ? img.copyResize(decoded, width: profilePhotoMaxSide)
        : img.copyResize(decoded, height: profilePhotoMaxSide);
  }
  return _jpeg(decoded);
}

/// Turns a JPEG by [quarterTurns] quarter turns clockwise (negative is
/// anticlockwise).
Future<Uint8List?> rotateJpeg(Uint8List bytes, int quarterTurns) async {
  await Future<void>.delayed(Duration.zero);
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    return null;
  }
  return _jpeg(img.copyRotate(decoded, angle: 90.0 * quarterTurns));
}

/// A square PNG of at most [profileAvatarSide] pixels for the profile photo.
/// A photo that is not square is cut from its centre.
Future<Uint8List?> squareAvatarPng(Uint8List bytes) async {
  await Future<void>.delayed(Duration.zero);
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    return null;
  }
  final side = decoded.width < decoded.height ? decoded.width : decoded.height;
  final square = img.copyCrop(
    decoded,
    x: (decoded.width - side) ~/ 2,
    y: (decoded.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final small = side > profileAvatarSide
      ? img.copyResize(square, width: profileAvatarSide)
      : square;
  return Uint8List.fromList(img.encodePng(small));
}

Uint8List _jpeg(img.Image image) {
  if (!image.hasAlpha) {
    return Uint8List.fromList(img.encodeJpg(image, quality: 92));
  }
  final base = img.Image(width: image.width, height: image.height);
  img.fill(base, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(base, image);
  return Uint8List.fromList(img.encodeJpg(base, quality: 92));
}

/// Crop, zoom, pan and rotate a photo before it is saved. Pops with the
/// edited JPEG, or null when the person closes it. Back and close both return
/// to the screen that opened the editor.
class PhotoEditorPage extends StatefulWidget {
  const PhotoEditorPage({
    required this.bytes,
    this.circle = false,
    this.title = 'Edit photo',
    super.key,
  });

  /// The photo as picked. It is prepared (rotation fixed, shrunk) first.
  final Uint8List bytes;

  /// A round profile photo: square crop only, shown in a circle.
  final bool circle;
  final String title;

  /// Opens the editor over the current screen. Returns null when cancelled.
  static Future<Uint8List?> open(
    BuildContext context,
    Uint8List bytes, {
    bool circle = false,
    String title = 'Edit photo',
  }) {
    return Navigator.of(context).push<Uint8List>(
      MaterialPageRoute<Uint8List>(
        fullscreenDialog: true,
        builder: (_) =>
            PhotoEditorPage(bytes: bytes, circle: circle, title: title),
      ),
    );
  }

  @override
  State<PhotoEditorPage> createState() => _PhotoEditorPageState();
}

class _PhotoEditorPageState extends State<PhotoEditorPage> {
  final _controller = CropController();
  Uint8List? _original;
  Uint8List? _working;
  PhotoRatio _ratio = photoRatios[1];
  var _busy = false;
  var _failed = false;

  /// The crop view has decoded the photo and can take commands.
  var _ready = false;
  var _ratioDirty = false;

  @override
  void initState() {
    super.initState();
    if (widget.circle) {
      _ratio = photoRatios.first;
    }
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    final ready = await prepareForEditing(widget.bytes);
    if (!mounted) {
      return;
    }
    setState(() {
      _original = ready;
      _working = ready;
      _failed = ready == null;
    });
  }

  Future<void> _rotate(int turns) async {
    final current = _working;
    if (current == null || _busy || !_ready) {
      return;
    }
    setState(() => _busy = true);
    final next = await rotateJpeg(current, turns);
    if (!mounted) {
      return;
    }
    if (next != null) {
      _controller.image = next;
    }
    setState(() {
      _working = next ?? current;
      _busy = false;
    });
  }

  void _reset() {
    final first = _original;
    if (first == null || _busy || !_ready) {
      return;
    }
    _controller.image = first;
    setState(() {
      _working = first;
      _ratio = widget.circle ? photoRatios.first : photoRatios[1];
    });
    _controller.aspectRatio = _ratio.ratio;
  }

  void _setRatio(PhotoRatio ratio) {
    if (widget.circle) {
      return;
    }
    setState(() => _ratio = ratio);
    if (_ready) {
      _controller.aspectRatio = ratio.ratio;
    } else {
      _ratioDirty = true;
    }
  }

  void _onStatus(CropStatus status) {
    final ready = status == CropStatus.ready;
    if (ready == _ready) {
      return;
    }
    _ready = ready;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_ready && _ratioDirty) {
        _ratioDirty = false;
        _controller.aspectRatio = _ratio.ratio;
      }
      setState(() {});
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _done() {
    if (_busy || _working == null || !_ready) {
      return;
    }
    setState(() => _busy = true);
    if (widget.circle) {
      _controller.cropCircle();
    } else {
      _controller.crop();
    }
  }

  void _finish(Uint8List cropped) {
    // A circle crop comes back as a PNG with clear corners. Save one plain
    // JPEG so every ratio is stored the same way.
    final decoded = img.decodeImage(cropped);
    final out = decoded == null ? cropped : _jpeg(decoded);
    if (mounted) {
      Navigator.of(context).pop(out);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('photo-editor'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: Column(
              children: [
                _bar(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: ColoredBox(color: Hz.wash, child: _canvas()),
                    ),
                  ),
                ),
                if (!_failed) _tools(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar() {
    final title = widget.title.trim();
    final space = title.lastIndexOf(' ');
    final plain = space < 0 ? '' : title.substring(0, space);
    final italic = space < 0 ? title : title.substring(space + 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
      child: Row(
        children: [
          HzIconButton(
            buttonKey: const Key('photo-editor-cancel'),
            icon: Icons.close_rounded,
            label: 'Close',
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  if (plain.isNotEmpty) TextSpan(text: '$plain '),
                  TextSpan(
                    text: italic,
                    style: Hz.serif.copyWith(fontSize: 20),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Hz.display.copyWith(fontSize: 20, height: 1.2),
            ),
          ),
          TextButton(
            key: const Key('photo-editor-done'),
            onPressed: _failed || _working == null || _busy || !_ready
                ? null
                : _done,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Hz.accent,
              disabledForegroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFF0B9A6),
              minimumSize: const Size(72, 42),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _canvas() {
    final working = _working;
    if (_failed) {
      return const Center(
        child: HzEmptyLine(
          'That file could not be opened as a photo. Pick a JPEG, PNG or '
          'WebP photo.',
          art: 'step_photo',
        ),
      );
    }
    if (working == null) {
      return const Center(child: HomiziLoader(label: 'Opening your photo'));
    }
    return Stack(
      children: [
        Positioned.fill(
          child: Crop(
            key: const Key('photo-editor-crop'),
            image: working,
            controller: _controller,
            aspectRatio: _ratio.ratio,
            interactive: true,
            withCircleUi: widget.circle,
            baseColor: Hz.wash,
            maskColor: Colors.white.withValues(alpha: 0.62),
            radius: 4,
            progressIndicator: const HomiziLoader(),
            onStatusChanged: _onStatus,
            onCropped: (result) {
              switch (result) {
                case CropSuccess(:final croppedImage):
                  _finish(croppedImage);
                case CropFailure():
                  if (mounted) {
                    setState(() => _busy = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'That crop could not be made. Try again.',
                        ),
                      ),
                    );
                  }
              }
            },
          ),
        ),
        if (_busy)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.white.withValues(alpha: 0.7),
              child: const Center(
                child: HomiziLoader(label: 'Saving your photo'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _tools() {
    final off = _busy || !_ready;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Drag the photo, pinch or scroll to zoom, drag the corners to resize',
            textAlign: TextAlign.center,
            style: TextStyle(color: Hz.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          if (!widget.circle) ...[
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ratio in photoRatios)
                  HzChip(
                    chipKey: Key('photo-ratio-${ratio.label}'),
                    label: ratio.label,
                    selected: _ratio.label == ratio.label,
                    onTap: () => _setRatio(ratio),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Opacity(
                opacity: off ? 0.45 : 1,
                child: HzIconButton(
                  buttonKey: const Key('photo-rotate-left'),
                  icon: Icons.rotate_left_rounded,
                  label: 'Rotate left',
                  onPressed: () {
                    if (!off) {
                      unawaited(_rotate(-1));
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Opacity(
                opacity: off ? 0.45 : 1,
                child: HzIconButton(
                  buttonKey: const Key('photo-rotate-right'),
                  icon: Icons.rotate_right_rounded,
                  label: 'Rotate right',
                  onPressed: () {
                    if (!off) {
                      unawaited(_rotate(1));
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              TextButton.icon(
                key: const Key('photo-reset'),
                onPressed: off ? null : _reset,
                style: TextButton.styleFrom(
                  foregroundColor: Hz.ink,
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 20),
                label: const Text('Reset'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
