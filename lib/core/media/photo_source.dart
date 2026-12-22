import 'dart:convert';
import 'dart:typed_data';

/// How a photo reference should be drawn.
enum PhotoKind { empty, asset, network, dataUrl }

PhotoKind photoKind(String? ref) {
  final value = ref?.trim() ?? '';
  if (value.isEmpty) {
    return PhotoKind.empty;
  }
  if (value.startsWith('data:image/')) {
    return PhotoKind.dataUrl;
  }
  if (value.startsWith('https://') || value.startsWith('http://')) {
    return PhotoKind.network;
  }
  if (value.startsWith('assets/')) {
    return PhotoKind.asset;
  }
  return PhotoKind.empty;
}

Uint8List? dataUrlBytes(String ref) {
  final comma = ref.indexOf(',');
  if (comma < 0 || comma + 1 >= ref.length) {
    return null;
  }
  try {
    return base64Decode(ref.substring(comma + 1));
  } on FormatException {
    return null;
  }
}

/// Public demo media served with the web build.
const demoMediaOrigin = 'https://homizi.netlify.app/demo_media';

String demoMediaUrl(String fileName) => '$demoMediaOrigin/$fileName';

/// The one URL every stored photo (avatar, profile photo, listing photo) is
/// drawn from: the plain storage object.
///
/// Supabase image transformations are not enabled on this project, so any
/// `/storage/v1/render/image/...` address answers 403 and the photo paints
/// blank. A render address (public or signed) is turned back into the object
/// address, and the transform query (`width`, `height`, `quality`, `resize`,
/// `format`) is dropped. Every other part of the URL, such as a signed
/// `token` or a `v` cache stamp, is kept. Resizing happens on the device with
/// one cache dimension (`cacheWidth`) at the image widget.
String storageImageUrl(String ref) {
  final trimmed = ref.trim();
  const render = '/storage/v1/render/image/';
  const object = '/storage/v1/object/';
  if (!trimmed.contains(render)) {
    return trimmed;
  }
  final rewritten = trimmed.replaceFirst(render, object);
  final query = rewritten.indexOf('?');
  if (query < 0) {
    return rewritten;
  }
  final base = rewritten.substring(0, query);
  final kept = [
    for (final part in rewritten.substring(query + 1).split('&'))
      if (part.isNotEmpty && !_transformKeys.contains(part.split('=').first))
        part,
  ];
  return kept.isEmpty ? base : '$base?${kept.join('&')}';
}

const _transformKeys = {'width', 'height', 'quality', 'resize', 'format'};

const demoPhotoFiles = <String>[
  'living_01.webp',
  'living_02.webp',
  'living_03.webp',
  'living_04.webp',
  'living_05.webp',
  'bed_01.webp',
  'bed_02.webp',
  'bed_03.webp',
  'bed_04.webp',
  'kitchen_01.webp',
  'kitchen_02.webp',
  'kitchen_03.webp',
  'bath_01.webp',
  'bath_02.webp',
  'exterior_01.webp',
  'exterior_02.webp',
  'exterior_03.webp',
  'balcony_01.webp',
  'balcony_02.webp',
  'dining_01.webp',
  'workspace_01.webp',
];

const demoAvatarFiles = <String>[
  'avatar_01.webp',
  'avatar_02.webp',
  'avatar_03.webp',
  'avatar_04.webp',
  'avatar_05.webp',
  'avatar_06.webp',
];

/// Bundled copies for demo mode and Android. Same frames as [demoMediaUrl].
List<String> bundledPhotos(int start, int count) {
  final total = demoPhotoFiles.length;
  final n = count.clamp(3, 6);
  return [
    for (var i = 0; i < n; i++)
      'assets/photos/${demoPhotoFiles[(start + i) % total]}',
  ];
}

String bundledAvatar(int index) {
  const files = demoAvatarFiles;
  final slot = index.abs() % files.length;
  return 'assets/avatars/${files[slot]}';
}

/// Neutral bundled portrait for a person who has not uploaded a photo.
///
/// The same id always gets the same file. This is display-only. It is never
/// written to `profiles.avatar_path` or `photoRef`.
String placeholderAvatarFor(String personId) {
  final id = personId.trim();
  var hash = 17;
  for (final unit in id.codeUnits) {
    hash = (hash * 33 + unit) & 0x7fffffff;
  }
  return bundledAvatar(hash);
}

/// A photo this person saved. Empty when they have not added one.
String? savedPersonPhoto({String? photoRef, List<String> gallery = const []}) {
  final stored = photoRefForDisplay(photoRef);
  if (stored != null &&
      stored.isNotEmpty &&
      !stored.startsWith('assets/avatars/')) {
    return stored;
  }
  for (final ref in gallery) {
    final shown = photoRefForDisplay(ref);
    if (shown != null &&
        shown.isNotEmpty &&
        !shown.startsWith('assets/avatars/')) {
      return shown;
    }
  }
  return null;
}

/// The photo this person saved, or an empty string when they have none.
///
/// Never a stock face: callers draw the person's initial for an empty value.
/// [personId] is kept so callers do not change.
String personPortrait({
  required String personId,
  String? photoRef,
  List<String> gallery = const [],
}) {
  return savedPersonPhoto(photoRef: photoRef, gallery: gallery) ?? '';
}

/// Stable bundled frame when a network photo cannot be drawn.
String fallbackHomePhoto(int seed) {
  const files = demoPhotoFiles;
  final index = seed.abs() % files.length;
  return 'assets/photos/${files[index]}';
}

/// Demo media is stored as `https://homizi.netlify.app/demo_media/<file>`.
/// That host does not send CORS headers, and Flutter web decodes network
/// images by fetching bytes, so those URLs paint blank. The same frames are
/// bundled, so a known file is drawn from assets instead.
String? photoRefForDisplay(String? ref) {
  final value = ref?.trim() ?? '';
  if (value.isEmpty) {
    return null;
  }
  if (value.startsWith('assets/') || value.startsWith('data:image/')) {
    return value;
  }
  final file = _photoFileName(value);
  if (demoPhotoFiles.contains(file)) {
    return 'assets/photos/$file';
  }
  if (demoAvatarFiles.contains(file)) {
    return 'assets/avatars/$file';
  }
  if (photoKind(value) == PhotoKind.network) {
    return storageImageUrl(value);
  }
  return null;
}

/// Photo refs for a card. An empty or failed set becomes bundled home frames.
List<String> displayPhotoList(List<String> refs, {int seed = 0}) {
  final shown = <String>[];
  for (final ref in refs) {
    final next = photoRefForDisplay(ref);
    if (next != null && next.isNotEmpty) {
      shown.add(next);
    }
  }
  if (shown.isEmpty) {
    return bundledPhotos(seed, 3);
  }
  return shown;
}

String _photoFileName(String value) {
  final noQuery = value.split('?').first;
  final slash = noQuery.lastIndexOf('/');
  final name = slash < 0 ? noQuery : noQuery.substring(slash + 1);
  return name.toLowerCase();
}
