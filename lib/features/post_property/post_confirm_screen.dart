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
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch2.dart';
import 'package:homizi/ui/design/hz_signup.dart';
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
  /// "Saved as a draft. Rent must be at least ₹500".
  final String message;
}

/// The publish answer when the server kept a home as a draft because its
/// rent is below ₹500.
const rentTooLowRefusal = 'Rent must be at least ₹500';

/// Shown on the "Saved as a draft" screen for that case.
const rentTooLowDraftReason = 'Rent must be at least ₹500 to publish.';

/// True only when this post was saved as a draft because rent is under ₹500.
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
    final pg = application.partnerType == 'pg';
    return Scaffold(
      key: const Key('post-partner-success'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  const _ReviewArt(),
                  const SizedBox(height: 6),
                  const HzHeadline(
                    plain: "You're",
                    italic: 'in review',
                    center: true,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(
                      context,
                      'You can start preparing listings now.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14.5,
                      color: Hz.muted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFECE6E0)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          _StatusRow(
                            done: true,
                            title: 'Application sent',
                            line: application.savedOnServer
                                ? 'Your partner application is saved on your '
                                      'account.'
                                : 'Your partner application is saved.',
                          ),
                          const Divider(height: 1, color: Color(0xFFF0EBE6)),
                          const _StatusRow(
                            done: false,
                            title: 'Document check',
                            line: 'We check documents within a day.',
                          ),
                          const Divider(height: 1, color: Color(0xFFF0EBE6)),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        homiziText(context, 'Application ID'),
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          color: Hz.muted,
                                        ),
                                      ),
                                      Text(
                                        id,
                                        key: const Key('post-application-id'),
                                        style: Hz.display.copyWith(
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  key: const Key('post-copy-id'),
                                  tooltip: homiziText(context, 'Copy'),
                                  onPressed: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: id),
                                    );
                                    if (!context.mounted) {
                                      return;
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          homiziText(
                                            context,
                                            'Application ID copied',
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 20,
                                    color: Hz.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (application.missing.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1EB),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              homiziText(
                                context,
                                'Still to add: '
                                '${application.missing.join(', ')}.',
                              ),
                              key: const Key('post-partner-missing'),
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                height: 1.4,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFB3330F),
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('post-partner-add-details'),
                            onPressed: () => context.push(
                              '${RoutePaths.registerPlan}?role='
                              '${pg ? 'pg_owner' : 'broker'}'
                              '&after=profile',
                            ),
                            child: Text(
                              homiziText(context, 'Add details'),
                              style: const TextStyle(
                                color: Hz.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          homiziText(context, 'Meanwhile'),
                          style: Hz.display.copyWith(fontSize: 17),
                        ),
                      ),
                      Text(
                        homiziText(context, 'Ready now'),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF7A8396),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MeanwhileTile(
                        tileKey: const Key('post-partner-prepare'),
                        art: 'step_photo',
                        title: 'Prepare a listing',
                        line: 'Post a property next',
                        onTap: () => context.push(RoutePaths.postProperty),
                      ),
                      const SizedBox(width: 12),
                      if (!pg)
                        _MeanwhileTile(
                          tileKey: const Key('post-partner-demand'),
                          art: 'who_friends',
                          title: 'See seeker demand',
                          line: 'Briefs near you',
                          onTap: () => context.go(RoutePaths.partnerHome),
                        )
                      else
                        const Spacer(),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HzSignupButton(
                    buttonKey: const Key('post-back-home'),
                    label: 'Open my desk',
                    onPressed: () => context.go(RoutePaths.home),
                  ),
                  const SizedBox(height: 10),
                  HzOutlineButton(
                    buttonKey: const Key('post-go-dashboard'),
                    label: 'List a property',
                    onPressed: () => context.push(RoutePaths.postProperty),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The home-with-key picture, a soft glow and a green tick.
class _ReviewArt extends StatelessWidget {
  const _ReviewArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 230,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 220,
            height: 220,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Color(0x26F75620), Color(0x00F75620)],
              ),
            ),
          ),
          const HzArt('role_home', size: 220),
          Positioned(
            top: 4,
            right: 70,
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: Color(0xFF1E9E4F),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x401E9E4F),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.done,
    required this.title,
    required this.line,
  });

  final bool done;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? const Color(0xFF1E9E4F) : const Color(0xFFF0EBE6),
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.lock_outline_rounded,
              size: done ? 17 : 14,
              color: done ? Colors.white : const Color(0xFF8A8F99),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  style: Hz.display.copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 2),
                Text(
                  homiziText(context, line),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: Hz.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MeanwhileTile extends StatelessWidget {
  const _MeanwhileTile({
    required this.tileKey,
    required this.art,
    required this.title,
    required this.line,
    required this.onTap,
  });

  final Key tileKey;
  final String art;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        key: tileKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HzArt(art, size: 72),
              const SizedBox(height: 8),
              Text(
                homiziText(context, title),
                style: Hz.display.copyWith(fontSize: 14),
              ),
              const SizedBox(height: 2),
              Text(
                homiziText(context, line),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: Hz.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
