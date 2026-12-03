import 'package:flutter/widgets.dart';

/// Remembers where a listing photo was on screen so the detail header can
/// grow out of that rectangle. Heroes cannot cross the shell and root
/// navigators, so the flight is drawn on the detail page itself.
class ListingPhotoFlight {
  static Rect? origin;
  static String? listingId;

  static void capture(BuildContext context, String id) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) {
      return;
    }
    origin = box.localToGlobal(Offset.zero) & box.size;
    listingId = id;
  }

  static Rect? take(String id) {
    if (listingId != id) {
      return null;
    }
    final rect = origin;
    origin = null;
    listingId = null;
    return rect;
  }
}
