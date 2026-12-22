import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/broker_flow/broker_listing_extras.dart';
import 'package:homizi/features/host_flow/listing_spec.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/rent_cost_breakdown.dart';
import 'package:homizi/features/publish/unverified_badge.dart';
import 'package:homizi/features/publish/verify_later_nudge.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// End of the listing flow. One back control. Does not claim a server publish
/// unless [serverPublished] is true.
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
    final photosVerified = draftPhotosVerified(draft);
    final theme = Theme.of(context);
    return Scaffold(
      key: const Key('listing-posted'),
      backgroundColor: Colors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: const HomiziBackButton(),
        title: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${homiziText(context, 'Listing')} ',
                style: Hz.serifName.copyWith(fontSize: 24),
              ),
              TextSpan(
                text: homiziText(context, serverPublished ? 'live' : 'saved'),
                style: Hz.serif.copyWith(fontSize: 24),
              ),
            ],
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                // The host's own cover photo; no stock image stands in.
                child: SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: draft.photos.isEmpty
                      ? const ColoredBox(
                          color: HomiziColors.mist,
                          child: Icon(
                            Icons.photo_outlined,
                            color: HomiziColors.muted,
                          ),
                        )
                      : ListingSlotImage(
                          photo: orderedPhotoSlots(draft.photos).first,
                        ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: HzArt(
                  serverPublished ? 'scene_verified' : 'step_rules',
                  size: 96,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                homiziText(
                  context,
                  serverPublished
                      ? 'Your listing is live and appears in search.'
                      : 'Saved as a draft. It is not live yet, so seekers cannot see it.',
                ),
                style: Hz.display.copyWith(fontSize: 18, letterSpacing: 0),
              ),
              const SizedBox(height: 16),
              Text(
                homiziText(
                  context,
                  draft.title.trim().isEmpty
                      ? 'Untitled home'
                      : draft.title.trim(),
                ),
                style: Hz.display.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(
                  context,
                  [
                    if (draft.locality.trim().isNotEmpty) draft.locality.trim(),
                    if (draft.city.trim().isNotEmpty) draft.city.trim(),
                  ].join(', '),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (publisherVerified)
                    const VerifiedBadge(label: 'Host verified', showCheck: true)
                  else
                    const UnverifiedBadge(),
                  if (draft.listedBy == 'broker') const ListedByBrokerBadge(),
                ],
              ),
              const SizedBox(height: 8),
              VerifiedBadge(
                label: photosVerified ? 'Photos verified' : 'Photos declared',
                showCheck: photosVerified,
              ),
              if (!publisherVerified) ...[
                const SizedBox(height: 16),
                const VerifyLaterNudge(),
              ],
              const SizedBox(height: 8),
              Text(
                homiziText(
                  context,
                  publisherVerified
                      ? (photosVerified
                            ? 'Host verified is the identity check. Photos verified means this photo set was marked reviewed. Sample photos in the demo can show as reviewed without a staff check. Rent, rules, and nearby places stay declared by the host.'
                            : 'Host verified is the identity check. Photos declared means the host uploaded them and a photo check is still pending. Rent, rules, and nearby places are declared by the host.')
                      : (photosVerified
                            ? 'Photos verified means this photo set was marked reviewed. Identity verification can wait. Rent, rules, and nearby places stay declared by the host.'
                            : 'Photos declared means the host uploaded them and a photo check is still pending. Identity verification can wait. Rent, rules, and nearby places are declared by the host.'),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: HomiziColors.muted,
                ),
              ),
              const SizedBox(height: 16),
              RentCostBreakdown(
                cost: RentingCost.fromDraft(draft),
                detailed: true,
              ),
              const SizedBox(height: 20),
              HzCta(
                buttonKey: const Key('listing-find-seekers'),
                label: 'Find suitable seekers',
                onPressed: () {
                  final id = draft.id;
                  final path = id == null || id.isEmpty
                      ? RoutePaths.seekers
                      : '${RoutePaths.seekers}?listing=$id';
                  context.push(path);
                },
              ),
              const SizedBox(height: 10),
              HzCardButton(
                label: 'Home',
                onPressed: () => HomiziBackButton.leave(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
