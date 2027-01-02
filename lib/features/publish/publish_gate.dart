import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/listing_posted_screen.dart';
import 'package:homizi/features/listings/published_search.dart';
import 'package:homizi/features/post_property/owner_extras.dart';
import 'package:homizi/features/profile_create/own_verification.dart';
import 'package:homizi/features/publish/brief_live_screen.dart';
import 'package:homizi/features/publish/published_activity.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/kit/homizi_confirm_dialog.dart';

/// Signed-out publishing opens sign-in and does not write.
/// Returns true when [signedInProvider] allows the publish to continue.
Future<bool> requireSignedInToPublish(
  BuildContext context,
  WidgetRef ref,
) async {
  if (ref.read(signedInProvider)) {
    return true;
  }
  if (!context.mounted) {
    return false;
  }
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    final here = router.routeInformationProvider.value.uri.toString();
    ref.read(signInReturnPathProvider.notifier).remember(here);
    await router.push(signInGateLogin(returnTo: here, signup: false));
    return false;
  }
  await showDialog<bool>(
    context: context,
    barrierColor: homiziDialogBarrier,
    builder: (dialogContext) => const HomiziConfirmDialog(
      key: Key('sign-in-prompt'),
      icon: Icons.login_rounded,
      art: 'role_home',
      title: 'Sign in to continue',
      italic: 'continue',
      body:
          'This stays on your account. After sign-in you come back to this step.',
      confirmLabel: 'Sign in',
      cancelLabel: 'Not now',
      confirmKey: Key('sign-in-prompt-continue'),
    ),
  );
  return false;
}

void rememberPublishedBrief(
  WidgetRef ref,
  RequirementDraft draft, {
  required bool onServer,
}) {
  final verified = ref.read(ownVerificationProvider).isVerified;
  final place = [
    draft.city.trim(),
    ...draft.localityList,
  ].where((part) => part.isNotEmpty).join(' · ');
  ref
      .read(publishedActivityProvider.notifier)
      .remember(
        PublishedActivityItem(
          id: draft.id ?? place,
          kind: PublishedKind.brief,
          title: draft.seekerKind == 'roommate'
              ? 'Roommate brief'
              : 'Seeker brief',
          place: place,
          unverified: !verified,
          onServer: onServer,
        ),
      );
}

Future<void> showBriefLive(
  BuildContext context,
  WidgetRef ref,
  RequirementDraft draft, {
  required bool onServer,
}) async {
  rememberPublishedBrief(ref, draft, onServer: onServer);
  if (!context.mounted) {
    return;
  }
  final verified = ref.read(ownVerificationProvider).isVerified;
  final place = [
    draft.city.trim(),
    ...draft.localityList,
  ].where((part) => part.isNotEmpty).join(' · ');
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (context) =>
          BriefLiveScreen(place: place, onServer: onServer, verified: verified),
    ),
  );
}

/// Records a complete home in search and My activity.
void rememberPublishedHome(
  WidgetRef ref,
  ListingDraft draft, {
  required bool onServer,
}) {
  if (releaseGaps(draft).isNotEmpty) {
    return;
  }
  final verified = ref.read(ownVerificationProvider).isVerified;
  ref
      .read(publishedSearchProvider.notifier)
      .remember(draft, hostVerified: verified);
  final place = [
    draft.locality.trim(),
    draft.city.trim(),
  ].where((part) => part.isNotEmpty).join(', ');
  ref
      .read(publishedActivityProvider.notifier)
      .remember(
        PublishedActivityItem(
          id: draft.id ?? draft.title,
          kind: PublishedKind.home,
          title: draft.title.trim().isEmpty
              ? 'Untitled home'
              : draft.title.trim(),
          place: place,
          unverified: !verified,
          onServer: onServer,
        ),
      );
}

/// Records a home as published and opens the confirmation when it is complete.
/// Returns true when the confirmation was shown.
Future<bool> finishListingPublish(
  BuildContext context,
  WidgetRef ref, {
  required ListingWriteResult result,
}) async {
  final draft = result.draft;
  final ready = releaseGaps(draft).isEmpty;
  final verified = ref.read(ownVerificationProvider).isVerified;
  rememberPublishedHome(ref, draft, onServer: result.publishedByServer);
  // When the server refused publish_listing, the editor shows its reason
  // instead of a "posted" page that claimed the home shows in search.
  final refused =
      !result.publishedByServer &&
      result.message.startsWith('Saved as a draft. ');
  final live = result.publishedByServer || (ready && !refused);
  if (!live || !context.mounted) {
    if (context.mounted && _needsListingDocs(result.message)) {
      // ID or ownership proof is missing: open the same upload panel the
      // post flow uses, so the host can add them and publish again.
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (pageContext) => HzPage(
            scaffoldKey: const Key('listing-docs-needed'),
            plain: 'Add your',
            italic: 'documents',
            subtitle: 'Needed before this home goes live',
            onBack: () => Navigator.of(pageContext).maybePop(),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Consumer(
                  builder: (_, docsRef, _) => Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Hz.wash,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const HzArt('scene_verified', size: 48),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            key: const Key('listing-docs-message'),
                            homiziText(
                              pageContext,
                              docsRef.watch(ownerDocsProvider).ready
                                  ? 'Documents added. Go back and tap Publish again.'
                                  : result.message,
                            ),
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: Hz.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                OwnerVerifyPanel(
                  onVerifyLater: () => Navigator.of(pageContext).maybePop(),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return false;
  }
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (context) => ListingPostedScreen(
        draft: draft,
        serverPublished: result.publishedByServer,
        publisherVerified: verified,
      ),
    ),
  );
  return true;
}

bool _needsListingDocs(String message) =>
    message.contains(publishRefusal('id_document', listing: true)) ||
    message.contains(publishRefusal('ownership_document', listing: true));
