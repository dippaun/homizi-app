import 'dart:async';
import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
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
      backgroundColor: HomiziColors.ink,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: Column(
              children: [
                _bar(),
                Expanded(child: _canvas()),
                if (!_failed) _tools(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar() {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          IconButton(
            key: const Key('photo-editor-cancel'),
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: HomiziColors.white),
          ),
          Expanded(
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HomiziColors.white,
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
            ),
          ),
          TextButton(
            key: const Key('photo-editor-done'),
            onPressed: _failed || _working == null || _busy || !_ready
                ? null
                : _done,
            child: const Text(
              'Done',
              style: TextStyle(
                color: HomiziColors.logoOrange,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _canvas() {
    final working = _working;
    if (_failed) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'That file could not be opened as a photo. Pick a JPEG, PNG or '
            'WebP photo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: HomiziColors.white),
          ),
        ),
      );
    }
    if (working == null) {
      return const Center(child: HomiziLoader());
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
            baseColor: HomiziColors.ink,
            maskColor: HomiziColors.shadowNight,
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
          const Positioned.fill(
            child: ColoredBox(
              color: HomiziColors.shadowStrong,
              child: Center(child: HomiziLoader()),
            ),
          ),
      ],
    );
  }

  Widget _tools() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Drag the photo, pinch or scroll to zoom, drag the corners to resize',
            textAlign: TextAlign.center,
            style: TextStyle(color: HomiziColors.white, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (!widget.circle)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                for (final ratio in photoRatios)
                  ChoiceChip(
                    key: Key('photo-ratio-${ratio.label}'),
                    label: Text(ratio.label),
                    selected: _ratio.label == ratio.label,
                    onSelected: (_) => _setRatio(ratio),
                    showCheckmark: false,
                    selectedColor: HomiziColors.logoOrange,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _ratio.label == ratio.label
                          ? HomiziColors.white
                          : HomiziColors.ink,
                    ),
                  ),
              ],
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const Key('photo-rotate-left'),
                tooltip: 'Rotate left',
                onPressed: _busy || !_ready
                    ? null
                    : () => unawaited(_rotate(-1)),
                icon: const Icon(Icons.rotate_left, color: HomiziColors.white),
              ),
              IconButton(
                key: const Key('photo-rotate-right'),
                tooltip: 'Rotate right',
                onPressed: _busy || !_ready
                    ? null
                    : () => unawaited(_rotate(1)),
                icon: const Icon(Icons.rotate_right, color: HomiziColors.white),
              ),
              TextButton.icon(
                key: const Key('photo-reset'),
                onPressed: _busy || !_ready ? null : _reset,
                icon: const Icon(Icons.restart_alt, color: HomiziColors.white),
                label: const Text(
                  'Reset',
                  style: TextStyle(color: HomiziColors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
