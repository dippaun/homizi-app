import 'package:flutter/material.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/home_live_view.dart';
import 'package:homizi/features/publish/unverified_badge.dart';
import 'package:homizi/features/publish/verify_later_nudge.dart';

/// End of the listing flow: the canvas "Your home is live" page. Does not
/// claim a server publish unless [serverPublished] is true.
class ListingPostedScreen extends StatelessWidget {
  const ListingPostedScreen({
    required this.draft,
    required this.serverPublished,
    this.publisherVerified = true,
    super.key,
  });

  final ListingDraft draft;
  final bool serverPublished;

  /// Identity check. Unverified publishers still see this home as live.
  final bool publisherVerified;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('listing-posted'),
      backgroundColor: Colors.white,
      body: HomeLiveView(
        draft: draft,
        live: serverPublished,
        onDone: () => HomiziBackButton.leave(context),
        extra: publisherVerified
            ? null
            : const Column(
                children: [
                  UnverifiedBadge(),
                  SizedBox(height: 12),
                  VerifyLaterNudge(),
                ],
              ),
      ),
    );
  }
}
