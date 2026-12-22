import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A reference [PersonPhoto] can paint.
///
/// Assets, data URLs, and https URLs pass through. A storage key saved in
/// `profiles.avatar_path` becomes the public avatars-bucket URL. Every URL
/// goes through [storageImageUrl], so it is never a 403 render address. Null means
/// there is no photo, so the portrait may fall back to initials.
String? displayAvatarRef(String? ref) {
  final value = ref?.trim() ?? '';
  if (value.isEmpty) {
    return null;
  }
  final known = photoRefForDisplay(value);
  if (known != null) {
    return known;
  }
  if (!supabaseReady()) {
    return null;
  }
  final key = value.split('?').first;
  if (key.isEmpty || key.contains('://') || key.startsWith('assets/')) {
    return null;
  }
  try {
    return storageImageUrl(
      Supabase.instance.client.storage.from('avatars').getPublicUrl(key),
    );
  } on Object {
    return null;
  }
}
