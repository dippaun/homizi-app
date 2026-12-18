import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';

/// JSON the web viewer draws. Only http(s) portraits are included; a storage
/// key or bundled asset stays an initials pin, the same fallback as the plan.
Map<String, Object?> homiHouseSceneSpec(
  HomiHouse house, {
  required bool editing,
  String? highlightUserId,
}) {
  return {
    'name': house.name,
    'editing': editing,
    'rooms': [
      for (final room in house.rooms)
        {
          'id': room.id,
          'kind': room.kind,
          'label': room.label,
          'x': room.x,
          'y': room.y,
          'w': room.w,
          'h': room.h,
          'canAdd': editing && room.takesBeds && room.beds.length < 6,
          'beds': [
            for (final bed in room.beds) _bedSpec(house, bed, highlightUserId),
          ],
        },
    ],
  };
}

/// Public portrait URL, or null when the reference cannot be loaded as an image.
String? homiSceneAvatarUrl(String? path) {
  final shown = displayAvatarRef(path);
  if (shown == null) {
    return null;
  }
  if (shown.startsWith('https://') || shown.startsWith('http://')) {
    return shown;
  }
  return null;
}

Map<String, Object?> _bedSpec(
  HomiHouse house,
  HomiBed bed,
  String? highlightUserId,
) {
  final who = bed.occupant;
  final invite = bed.open ? house.inviteFor(bed.id) : null;
  final mine = who != null && who.userId == highlightUserId;
  final name = (who?.name ?? invite?.name ?? '').trim();
  final label = who != null
      ? (mine ? 'You' : who.firstName)
      : (invite != null ? 'Invited' : 'Open');
  return {
    'id': bed.id,
    'open': bed.open,
    'mine': mine,
    'invited': invite != null,
    'name': name,
    'label': label,
    'initials': _initials(name),
    'userId': who?.userId ?? invite?.userId ?? '',
    'avatarUrl': homiSceneAvatarUrl(who?.avatarPath ?? invite?.avatarPath),
  };
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return '';
  }
  String glyph(String word) {
    final runes = word.runes;
    if (runes.isEmpty) {
      return '';
    }
    return String.fromCharCode(runes.first).toUpperCase();
  }

  if (parts.length == 1) {
    return glyph(parts.first);
  }
  return '${glyph(parts.first)}${glyph(parts.last)}';
}
