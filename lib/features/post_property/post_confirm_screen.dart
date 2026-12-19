import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/post_property/partner_application.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/spec_role_flow.dart';
import 'package:homizi/ui/kit/kit.dart';

class OwnerPostOutcome {
  const OwnerPostOutcome({
    required this.draft,
    required this.verifyLater,
    required this.serverPublished,
    this.message = '',
  });

  final ListingDraft draft;
  final bool verifyLater;
  final bool serverPublished;

  /// What the publish call answered, such as
  /// "Saved as a draft. Rent must be at least ₹2,000".
  final String message;
}

/// The publish answer when the server kept a home as a draft because its
/// rent is below ₹2,000.
const rentTooLowRefusal = 'Rent must be at least ₹2,000';

/// Shown on the "Saved as a draft" screen for that case.
const rentTooLowDraftReason = 'Rent must be at least ₹2,000 to publish.';

/// True only when this post was saved as a draft because rent is under ₹2,000.
bool draftBecauseRentTooLow(OwnerPostOutcome? outcome) {
  if (outcome == null || outcome.serverPublished) {
    return false;
  }
  return outcome.message.contains(rentTooLowRefusal);
}

/// The existing editor for this saved home, opened on top of the
/// confirmation so Back returns to it.
String editDraftLocation(ListingDraft draft) {
  final id = draft.id?.trim() ?? '';
  final params = <String>[
    if (id.isNotEmpty) 'id=${Uri.encodeQueryComponent(id)}',
  ];
  if (draft.listingIntent == 'pg' || draft.posterKind == posterPg) {
    params.add('pg=1');
  } else if (draft.listedBy == 'broker' || draft.posterKind == posterBroker) {
    params.add('broker=1');
  }
  return params.isEmpty
      ? RoutePaths.listingEditor
      : '${RoutePaths.listingEditor}?${params.join('&')}';
}

class OwnerPostOutcomeController extends Notifier<OwnerPostOutcome?> {
  @override
  OwnerPostOutcome? build() => null;

  void set(OwnerPostOutcome? next) => state = next;
}

final ownerPostOutcomeProvider =
    NotifierProvider<OwnerPostOutcomeController, OwnerPostOutcome?>(
      OwnerPostOutcomeController.new,
    );

class OwnerPostedScreen extends ConsumerWidget {
  const OwnerPostedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outcome = ref.watch(ownerPostOutcomeProvider);
    final partner = ref.watch(currentRoleProvider) == HomiziRole.broker;
    if (outcome == null) {
      // A reload lost what was just posted. Open the real listings instead
      // of a made-up "Saved as a draft".
      final pg = pgOwnerActive(ref.watch(pgOwnerModeProvider));
      final target = partner
          ? RoutePaths.brokerListings
          : pg
          ? RoutePaths.postPg
          : RoutePaths.ownerDashboard;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go(target);
        }
      });
      return const Scaffold(
        key: Key('post-owner-done-redirect'),
        backgroundColor: HomiziColors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final draft = outcome.draft;
    final title = draft.title.trim().isEmpty
        ? 'Your property'
        : draft.title.trim();
    final place = [
      if (draft.locality.trim().isNotEmpty) draft.locality.trim(),
      if (draft.city.trim().isNotEmpty) draft.city.trim(),
    ].join(', ');
    final live = outcome.serverPublished == true;
    // A shared room is posted to find a roommate, not to register as owner.
    final sharer =
        draft.listingIntent == 'shared_space' ||
        draft.posterKind == 'room_sharer';
    return HandoffScaffold(
      scaffoldKey: const Key('post-owner-done'),
      backgroundColor: HomiziColors.white,
      bottom: HandoffBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HandoffCta(
              buttonKey: const Key('post-go-dashboard'),
              label: partner
                  ? 'Open my desk'
                  : draft.listingIntent == 'pg'
                  ? 'My PG'
                  : sharer
                  ? 'See roommates'
                  : 'Accurate matching',
              onPressed: () {
                if (partner) {
                  context.go(RoutePaths.partnerHome);
                  return;
                }
                if (draft.listingIntent == 'pg') {
                  context.go(RoutePaths.postPg);
                  return;
                }
                if (sharer) {
                  context.go(RoutePaths.roommate);
                  return;
                }
                context.push(
                  '${RoutePaths.registerPlan}?role=owner&after=post',
                );
              },
            ),
            const SizedBox(height: 8),
            HandoffSecondaryCta(
              buttonKey: const Key('post-back-home'),
              label: 'Back to Home',
              onPressed: () {
                ref.read(publishedNoticeProvider.notifier).mark();
                context.go(RoutePaths.home);
              },
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        children: [
          Center(
            child: HandoffPop(
              child: _PostedMark(title: title, live: live),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            homiziText(
              context,
              live ? 'Your listing is live' : 'Saved as a draft',
            ),
            textAlign: TextAlign.center,
            style: handoffHeadline.copyWith(fontSize: 25),
          ),
          const SizedBox(height: 8),
          Text(
            homiziText(context, title),
            textAlign: TextAlign.center,
            style: handoffBody.copyWith(fontWeight: FontWeight.w700),
          ),
          if (draft.listingIntent == 'pg') ...[
            const SizedBox(height: 8),
            Text(
              homiziText(context, 'Paying guest listing'),
              key: const Key('post-pg-confirmed'),
              textAlign: TextAlign.center,
              style: handoffLabel.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
          if (place.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(place, textAlign: TextAlign.center, style: handoffLabel),
          ],
          if (draftBecauseRentTooLow(outcome)) ...[
            const SizedBox(height: 12),
            Text(
              homiziText(context, rentTooLowDraftReason),
              key: const Key('post-draft-rent-reason'),
              textAlign: TextAlign.center,
              style: handoffLabel.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: HomiziColors.logoOrange,
              ),
            ),
            Center(
              child: TextButton.icon(
                key: const Key('post-draft-edit-rent'),
                onPressed: () => context.push(editDraftLocation(draft)),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(homiziText(context, 'Edit rent')),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            homiziText(
              context,
              live
                  ? 'We\'re showing it to verified tenants. You\'ll get a notification for each interest.'
                  : 'It is not live yet, so seekers cannot see it. Open it from your listings to finish what is missing.',
            ),
            textAlign: TextAlign.center,
            style: handoffLabel.copyWith(fontSize: 15, height: 1.5),
          ),
          if (draft.listingIntent != 'shared_space' &&
              draft.posterKind != 'room_sharer') ...[
            const SizedBox(height: 16),
            HandoffRowGroup(
              children: [
                HandoffRow(
                  leading: const IconTile(
                    icon: Icons.schedule,
                    meaning: IconTileMeaning.alerts,
                    label: 'Ownership check',
                  ),
                  title: 'Ownership check',
                  subtitle: outcome.verifyLater == false
                      ? 'Uploaded with this listing'
                      : 'Done within a day',
                  divider: false,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PostedMark extends StatelessWidget {
  const _PostedMark({required this.title, required this.live});

  final String title;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      height: 140,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: HomiziColors.successWash,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const HomiziAnimation(
            HomiziAnim.successTick,
            width: 64,
            height: 64,
            fallback: Icon(
              Icons.check_circle,
              size: 48,
              color: HomiziColors.success,
            ),
          ),
          const SizedBox(height: 8),
          if (live) const HandoffPill(label: 'Live', tone: HandoffTone.success),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: handoffLabel,
          ),
        ],
      ),
    );
  }
}

class PartnerSuccessScreen extends ConsumerWidget {
  const PartnerSuccessScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final application = ref.watch(partnerApplicationProvider);
    final id = application.applicationId.trim().isEmpty
        ? 'PP----------'
        : application.applicationId;
    return HandoffScaffold(
      scaffoldKey: const Key('post-partner-success'),
      backgroundColor: HomiziColors.white,
      bottom: HandoffBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HandoffCta(
              buttonKey: const Key('post-go-dashboard'),
              label: 'Post Property',
              onPressed: () => context.push(RoutePaths.postProperty),
            ),
            const SizedBox(height: 8),
            HandoffSecondaryCta(
              buttonKey: const Key('post-back-home'),
              label: 'Back to Home',
              onPressed: () => context.go(RoutePaths.home),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
        children: [
          const Center(
            child: HomiziAnimation(
              HomiziAnim.successTick,
              width: 96,
              height: 96,
              fallback: HandoffPop(
                child: Icon(
                  Icons.check_circle,
                  key: Key('post-success-check'),
                  size: 72,
                  color: HomiziColors.success,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            homiziText(context, 'Registration Successful!'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              color: HomiziColors.ink,
              fontWeight: FontWeight.w800,
              fontSize: 26,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            homiziText(
              context,
              application.savedOnServer
                  ? 'Your partner application is saved on your account.'
                  : 'Your partner application is saved.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
          ),
          if (application.missing.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              homiziText(
                context,
                'Still to add: ${application.missing.join(', ')}.',
              ),
              key: const Key('post-partner-missing'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HomiziColors.caution,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            Center(
              child: TextButton(
                key: const Key('post-partner-add-details'),
                onPressed: () => context.push(
                  '${RoutePaths.registerPlan}?role='
                  '${application.partnerType == 'pg' ? 'pg_owner' : 'broker'}'
                  '&after=profile',
                ),
                child: Text(homiziText(context, 'Add details')),
              ),
            ),
          ],
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: HomiziColors.homiziLavender,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, 'Application ID'),
                          style: const TextStyle(
                            color: HomiziColors.inkSoft,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          id,
                          key: const Key('post-application-id'),
                          style: const TextStyle(
                            color: HomiziColors.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('post-copy-id'),
                    tooltip: homiziText(context, 'Copy'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: id));
                      if (!context.mounted) {
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            homiziText(context, 'Application ID copied'),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.copy,
                      color: HomiziColors.logoOrange,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            homiziText(
              context,
              'Post a property next. After that, Home, Chat, and Profile are your screens. Chat lists people who select your properties.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
          ),
        ],
      ),
    );
  }
}
