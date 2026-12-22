import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/ordered_range.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/range_field.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/interest/tenant_card.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_home_hero.dart';
import 'package:homizi/features/owner/owner_leads_sheet.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/owner/owner_top_seekers.dart';
import 'package:homizi/features/quality/quality_card.dart';
import 'package:homizi/features/trust/trust_badge_section.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

final ownerListingsProvider = FutureProvider.autoDispose<List<OwnerListing>>((
  ref,
) {
  return ref.watch(ownerGatewayProvider).myListings();
});

/// New leads across the owner's listings, for the Home badge.
final ownerNewLeadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final listings = await ref.watch(ownerListingsProvider.future);
  final gateway = ref.watch(ownerGatewayProvider);
  final perListing = await Future.wait([
    for (final listing in listings)
      gateway
          .leads(listing.id)
          .then(newLeadCount)
          .catchError((Object _) => 0, test: (error) => error is OwnerFailure),
  ]);
  return perListing.fold<int>(0, (sum, count) => sum + count);
});

class OwnerDashboardScreen extends ConsumerWidget {
  const OwnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    return Scaffold(
      key: const Key('owner-dashboard'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: listings.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => _DashboardMessage(
            title: 'Listings did not load',
            body: error is OwnerFailure
                ? error.message
                : 'Retry to read your listings.',
            action: 'Try again',
            onAction: () => ref.invalidate(ownerListingsProvider),
          ),
          data: (rows) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(ownerListingsProvider),
            child: rows.isEmpty
                ? const _OwnerEmptyHome()
                : _OwnerDeskHome(rows: rows),
          ),
        ),
      ),
    );
  }
}

/// The canvas owner home with at least one listing.
class _OwnerDeskHome extends StatelessWidget {
  const _OwnerDeskHome({required this.rows});

  final List<OwnerListing> rows;

  @override
  Widget build(BuildContext context) {
    final hero = ownerHeroListing(rows)!;
    final others = [
      for (final row in rows)
        if (row.id != hero.id) row,
    ];
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OwnerHomeHero(
            listings: rows,
            leading: const CurrentUserAvatar(),
            trailing: IconButton(
              key: const Key('owner-notifications'),
              tooltip: homiziText(context, 'Notifications'),
              onPressed: () => context.push(RoutePaths.notifications),
              icon: const Icon(Icons.notifications_none, color: Hz.ink),
            ),
            onListing: () => context.push(RoutePaths.listingStats(hero.id)),
            listingAction: canEditListing(hero.status)
                ? IconButton(
                    key: const Key('owner-edit-hero'),
                    tooltip: homiziText(context, 'Edit my listing'),
                    onPressed: () => context.push(
                      '${RoutePaths.listingEditor}?id=${hero.id}',
                    ),
                    icon: const Icon(Icons.tune, color: Hz.ink),
                  )
                : null,
          ),
          const SizedBox(height: 10),
          const HzDeskBanner(
            tagline: 'List once.\nMeet the right people.',
            headline: 'Find the best',
            italic: 'tenant',
            pills: ['Verified seekers', 'Smart match', 'Zero brokerage'],
          ),
          HzDeskStops(
            stops: [
              HzDeskStop(
                art: 'bhk_2',
                label: 'My listing',
                onTap: () => context.push(RoutePaths.listingStats(hero.id)),
              ),
              HzDeskStop(
                art: 'live_any',
                label: 'Seekers',
                key: const Key('owner-stop-seekers'),
                onTap: () => context.push(RoutePaths.hostSeekers),
              ),
              HzDeskStop(
                art: 'visit_yes',
                label: 'Visits',
                key: const Key('owner-stop-visits'),
                onTap: () => context.push(RoutePaths.hostVisits),
              ),
              HzDeskStop(
                art: 'visit_common',
                label: 'Leads',
                key: const Key('owner-stop-leads'),
                onTap: () => context.push(RoutePaths.hostLeads),
              ),
              HzDeskStop(
                art: 'role_flatmate',
                label: 'Flatmates',
                key: const Key('owner-stop-flatmates'),
                onTap: () => context.push(RoutePaths.hostTopMatches),
              ),
            ],
          ),
          const SizedBox(height: 6),
          HzDeskLink(
            linkKey: const Key('owner-best-seekers'),
            art: 'who_single',
            title: 'Best seekers for your home',
            subtitle: 'Ranked by HOMIZI fit',
            onTap: () => context.push(RoutePaths.hostSeekers),
          ),
          const OwnerTopSeekers(),
          HzDeskHead(rows.length > 1 ? 'Your listings' : 'Your listing'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: OwnerListingCard(listing: hero),
          ),
          for (final listing in others)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: OwnerListingCard(listing: listing, compact: true),
            ),
          const SizedBox(height: 18),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: ListingQualityCard(),
          ),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: TrustBadgeSection(),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: HzCta(
              buttonKey: const Key('owner-new-listing'),
              label: 'List another home',
              onPressed: () => context.push(RoutePaths.postProperty),
            ),
          ),
        ],
      ),
    );
  }
}

/// OwnerHomeEmpty on the canvas: no listing yet.
class _OwnerEmptyHome extends StatelessWidget {
  const _OwnerEmptyHome();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        Text(
          homiziText(context, 'Find your next tenant'),
          style: Hz.display.copyWith(fontSize: 20),
        ),
        const SizedBox(height: 14),
        HzEmptyPage(
          art: 'bhk_3',
          badge: 'Tenants searching now',
          title: 'List your first',
          italic: 'home',
          body:
              'Once your home is live, matched tenants, leads and visits show up here.',
          steps: const [
            ('step_rules', 'Add details', 'Rent, rooms, rules'),
            ('step_photo', 'Add photos', 'At least 5'),
            ('scene_verified', 'Go live', 'Meet tenants'),
          ],
          cta: 'List my first home',
          ctaKey: const Key('owner-new-listing'),
          onCta: () => context.push(RoutePaths.postProperty),
          footnote: 'Free to list · verified tenants only',
        ),
        const SizedBox(height: 20),
        const TrustBadgeSection(),
      ],
    );
  }
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HzArt('scene_chat', size: 120),
            const SizedBox(height: 12),
            Text(
              homiziText(context, title),
              style: Hz.display.copyWith(fontSize: 20),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              homiziText(context, body),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Hz.muted, height: 1.45),
            ),
            const SizedBox(height: 18),
            HzCta(label: action, onPressed: onAction),
          ],
        ),
      ),
    );
  }
}

/// One listing with its Edit, Pause, Delete and lead actions. Reused by the
/// partner workspace so brokers manage listings the same way.
class OwnerListingCard extends ConsumerStatefulWidget {
  const OwnerListingCard({
    required this.listing,
    this.compact = false,
    super.key,
  });

  final OwnerListing listing;

  /// A short row for second and later listings.
  final bool compact;

  @override
  ConsumerState<OwnerListingCard> createState() => OwnerListingCardState();
}

class OwnerListingCardState extends ConsumerState<OwnerListingCard> {
  var _busy = false;

  Future<void> _act(String action) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: demoListingActionTitle(action),
        detail: 'The home status is saved for this demo.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final message = await ref
          .read(ownerGatewayProvider)
          .act(widget.listing.id, action);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(homiziText(context, message))));
      ref.invalidate(ownerListingsProvider);
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmRemove() async {
    final yes = await confirmListingDelete(context, widget.listing.title);
    if (yes && mounted) {
      await _act('remove');
    }
  }

  Future<void> _confirmDeleteDraft() async {
    final yes = await confirmListingDelete(
      context,
      widget.listing.title,
      draft: true,
    );
    if (yes && mounted) {
      await _act('delete_draft');
    }
  }

  Future<void> _showViewers() async {
    setState(() => _busy = true);
    try {
      final people = await ref
          .read(ownerGatewayProvider)
          .listingViewers(widget.listing.id);
      if (!mounted) {
        return;
      }
      await showHomiziSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Text(
                homiziText(context, 'Viewers'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (people.isEmpty)
                Text(homiziText(context, 'No viewers yet.'))
              else
                for (final person in people)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      person.displayName.trim().isEmpty
                          ? homiziText(context, 'Name not added')
                          : person.displayName.trim(),
                    ),
                    subtitle: Text(person.viewedLabel),
                  ),
            ],
          );
        },
      );
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// Every other listing action, in one sheet.
  Future<void> _moreActions() async {
    final listing = widget.listing;
    final scheme = Theme.of(context).colorScheme;
    Widget tile(
      String key,
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool danger = false,
    }) {
      return ListTile(
        key: Key('$key-${listing.id}'),
        leading: Icon(icon, color: danger ? scheme.error : HomiziColors.ink),
        title: Text(
          homiziText(context, label),
          style: TextStyle(color: danger ? scheme.error : HomiziColors.ink),
        ),
        onTap: () {
          Navigator.of(context).pop();
          onTap();
        },
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile(
                'stats',
                Icons.bar_chart,
                'Stats',
                () => context.push(RoutePaths.listingStats(listing.id)),
              ),
              tile('leads', Icons.inbox_outlined, 'Leads', () {
                unawaited(_showLeads());
              }),
              tile('viewers', Icons.visibility_outlined, 'Viewers', () {
                unawaited(_showViewers());
              }),
              tile(
                'photos',
                Icons.photo_library_outlined,
                'Photos',
                () => context.push(
                  '${RoutePaths.listingEditor}?id=${listing.id}&photos=1',
                ),
              ),
              tile(
                'visits',
                Icons.event_outlined,
                'Visits',
                () => context.push(RoutePaths.hostVisits),
              ),
              if (canPauseListing(listing.status))
                tile('pause', Icons.pause_circle_outline, 'Pause', () {
                  unawaited(_act('pause'));
                }),
              if (canResumeListing(listing.status))
                tile('resume', Icons.play_circle_outline, 'Resume', () {
                  unawaited(_act('resume'));
                }),
              if (canMarkRented(listing.status))
                tile('rented', Icons.key_outlined, 'Mark rented', () {
                  unawaited(_act('mark_rented'));
                }),
              if (canRenewListing(listing.status))
                tile('renew', Icons.autorenew, 'Renew', () {
                  unawaited(_act('renew'));
                }),
              if (canDeleteDraft(listing.status))
                tile(
                  'delete-draft',
                  Icons.delete_outline,
                  'Delete draft',
                  () => unawaited(_confirmDeleteDraft()),
                  danger: true,
                ),
              if (canRemoveListing(listing.status))
                tile(
                  'delete-listing',
                  Icons.delete_outline,
                  'Delete',
                  () => unawaited(_confirmRemove()),
                  danger: true,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showTenants() async {
    setState(() => _busy = true);
    try {
      final people = await ref
          .read(ownerGatewayProvider)
          .interestedTenants(widget.listing.id);
      if (!mounted) {
        return;
      }
      await showHomiziSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheetContext) {
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.4,
            builder: (context, controller) {
              return _InterestedTenantsSheet(
                people: people,
                controller: controller,
                listingId: widget.listing.id,
              );
            },
          );
        },
      );
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openLeadChat(OwnerLead lead) async {
    if (!mounted) {
      return;
    }
    await openProfileChat(
      context,
      ref,
      otherUserId: lead.personUserId,
      name: lead.nameLabel,
      listingId: widget.listing.id,
      listingTitle: widget.listing.title,
      suggestGreeting: true,
      offerVisits: true,
    );
  }

  Future<void> _showLeads() async {
    setState(() => _busy = true);
    try {
      final leads = await ref
          .read(ownerGatewayProvider)
          .leads(widget.listing.id);
      if (!mounted) {
        return;
      }
      await showHomiziSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        backgroundColor: HomiziColors.white,
        builder: (sheetContext) {
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.4,
            builder: (context, controller) {
              return OwnerLeadsSheet(
                leads: leads,
                controller: controller,
                onOpenChat: _openLeadChat,
              );
            },
          );
        },
      );
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  String get _tone => switch (widget.listing.chip) {
    'live' => 'live',
    'draft' || 'in_review' => 'wait',
    _ => 'off',
  };

  String get _art {
    final title = widget.listing.title.toLowerCase();
    if (title.contains('1 rk') || title.contains('1rk')) {
      return 'bhk_1rk';
    }
    if (title.contains('1 bhk') || title.contains('1bhk')) {
      return 'bhk_1';
    }
    if (title.contains('3 bhk') || title.contains('3bhk')) {
      return 'bhk_3';
    }
    if (title.contains('4 bhk') || title.contains('4bhk')) {
      return 'bhk_4';
    }
    if (widget.listing.propertyType.contains('pg')) {
      return 'home_pg';
    }
    return 'bhk_2';
  }

  Widget _more() {
    return IconButton(
      key: Key('more-${widget.listing.id}'),
      tooltip: homiziText(context, 'More'),
      onPressed: _busy ? null : () => unawaited(_moreActions()),
      icon: const Icon(Icons.more_horiz, color: Hz.ink),
    );
  }

  Widget _status() {
    final listing = widget.listing;
    return HzStatusPill(
      pillKey: Key('status-${listing.chip}'),
      label: ownerChipLabel(listing.chip),
      tone: _tone,
    );
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final place = listing.place.trim();
    final hasPlace = place.isNotEmpty && place != ',';
    if (widget.compact) {
      return Container(
        key: Key('owner-listing-${listing.id}'),
        decoration: Hz.card(radius: 18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.push(RoutePaths.listingStats(listing.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              children: [
                HzArt(_art, size: 58),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.display.copyWith(
                          fontSize: 15,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          formatInr(listing.rentInr),
                          if (hasPlace) place,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                      const SizedBox(height: 6),
                      _status(),
                    ],
                  ),
                ),
                _more(),
              ],
            ),
          ),
        ),
      );
    }
    return Container(
      key: Key('owner-listing-${listing.id}'),
      decoration: Hz.card(
        radius: 22,
      ).copyWith(border: Border.all(color: const Color(0xFFF3E7E0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => context.push(RoutePaths.listingStats(listing.id)),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            child: SizedBox(
              height: 150,
              child: Stack(
                children: [
                  Center(child: HzArt(_art, size: 150)),
                  Positioned(left: 12, top: 12, child: _status()),
                  Positioned(right: 2, top: 2, child: _more()),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        listing.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.display.copyWith(
                          fontSize: 17,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatInr(listing.rentInr),
                      style: Hz.display.copyWith(
                        fontSize: 17,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
                if (hasPlace)
                  Text(
                    place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: HzStatTile(
                        tileKey: Key('views-${listing.id}'),
                        art: 'step_photo',
                        value: '${listing.views}',
                        label: 'views',
                        onTap: _busy ? null : () => unawaited(_showViewers()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: HzStatTile(
                        tileKey: Key('interested-${listing.id}'),
                        art: 'live_any',
                        value: '${listing.interests}',
                        label: 'interested',
                        onTap: _busy ? null : () => unawaited(_showTenants()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: HzStatTile(
                        tileKey: Key('visits-tile-${listing.id}'),
                        art: 'visit_yes',
                        value: '${listing.visitRequests}',
                        label: 'visits',
                        onTap: () => context.push(RoutePaths.hostVisits),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (canEditListing(listing.status)) ...[
                      Expanded(
                        flex: 4,
                        child: HzCardButton(
                          buttonKey: Key('edit-${listing.id}'),
                          primary: true,
                          label: 'Edit listing',
                          onPressed: _busy
                              ? null
                              : () => context.push(
                                  '${RoutePaths.listingEditor}?id=${listing.id}',
                                ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      flex: 3,
                      child: HzCardButton(
                        label: 'Photos',
                        onPressed: () => context.push(
                          '${RoutePaths.listingEditor}?id=${listing.id}&photos=1',
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: HzCardButton(
                        label: 'Stats',
                        onPressed: () =>
                            context.push(RoutePaths.listingStats(listing.id)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InterestedTenantsSheet extends StatefulWidget {
  const _InterestedTenantsSheet({
    required this.people,
    required this.controller,
    required this.listingId,
  });

  final List<InterestedTenant> people;
  final ScrollController controller;
  final String listingId;

  @override
  State<_InterestedTenantsSheet> createState() =>
      _InterestedTenantsSheetState();
}

class _InterestedTenantsSheetState extends State<_InterestedTenantsSheet> {
  int _min = InrRangeScale.min;
  int _max = InrRangeScale.max;

  @override
  Widget build(BuildContext context) {
    final open = openBounds(
      start: _min,
      end: _max,
      min: InrRangeScale.min,
      max: InrRangeScale.max,
    );
    final visible = [
      for (final person in widget.people)
        if (budgetOverlaps(
          min: person.budgetMinInr,
          max: person.budgetMaxInr,
          filterMin: open.start,
          filterMax: open.end,
        ))
          person,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                homiziText(context, 'Interested tenants'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              HomiziRangeField(
                label: 'Tenant budget',
                min: InrRangeScale.min,
                max: InrRangeScale.max,
                step: InrRangeScale.step,
                start: _min,
                end: _max,
                formatValue: formatInr,
                openAtBounds: true,
                minSemantics: 'Budget minimum (INR)',
                maxSemantics: 'Budget maximum (INR)',
                sliderKey: const Key('owner-tenant-budget-slider'),
                valueKey: const Key('owner-tenant-budget-value'),
                onChanged: (start, end) => setState(() {
                  _min = start;
                  _max = end;
                }),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.controller,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              if (widget.people.isEmpty)
                Text(homiziText(context, 'No interested tenants yet.'))
              else if (visible.isEmpty)
                Text(homiziText(context, 'No tenants in this budget.'))
              else
                for (final person in visible) ...[
                  const SizedBox(height: 12),
                  _InterestedTenantTile(
                    person: person,
                    listingId: widget.listingId,
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _InterestedTenantTile extends ConsumerWidget {
  const _InterestedTenantTile({required this.person, required this.listingId});

  final InterestedTenant person;
  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budget = person.budgetMinInr != null && person.budgetMaxInr != null
        ? '${formatInr(person.budgetMinInr!)}–${formatInr(person.budgetMaxInr!)}'
        : null;
    final graph = ref.watch(socialGraphProvider).asData?.value;
    final matched =
        graph != null &&
        graph.live &&
        graph.activeMatchIds.containsKey(person.userId);
    return HomiziMatchCard(
      title: person.displayName,
      price: budget,
      person: true,
      photos: [if (person.avatarUrl != null) person.avatarUrl!],
      photoSeed: person.displayName,
      chips: [
        if (person.occupation.isNotEmpty) HomiziCardChip(person.occupation),
        if (person.ageRange != null && person.ageRange!.isNotEmpty)
          HomiziCardChip(person.ageRange!),
        if (person.moveInIso != null && person.moveInIso!.isNotEmpty)
          HomiziCardChip(moveInDayLabel(person.moveInIso)),
        for (final tag in person.lifestyle.take(1)) HomiziCardChip(tag),
      ],
      lines: [if (person.about.isNotEmpty) person.about],
      footer: HostFitReasonLines(
        userId: person.userId,
        forListingId: listingId,
      ),
      actions: [
        if (matched)
          HomiziCardAction(
            tooltip: 'Message',
            icon: Icons.chat_bubble_outline,
            label: 'Message',
            actionKey: Key('message-${person.userId}'),
            primary: true,
            onPressed: () => unawaited(
              openProfileChat(
                context,
                ref,
                otherUserId: person.userId,
                name: person.displayName,
                avatarUrl: person.avatarUrl,
              ),
            ),
          )
        else
          HomiziCardAction(
            tooltip: 'Like back',
            icon: Icons.favorite_border,
            label: 'Like back',
            actionKey: Key('like-back-${person.userId}'),
            primary: true,
            onPressed: () {
              unawaited(() async {
                final error = await ref
                    .read(socialGraphProvider.notifier)
                    .likePerson(person.userId);
                if (!context.mounted) {
                  return;
                }
                if (error != null) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(error)));
                  return;
                }
                await openProfileChat(
                  context,
                  ref,
                  otherUserId: person.userId,
                  name: person.displayName,
                );
              }());
            },
          ),
      ],
    );
  }
}

/// Asks before a posted listing is taken down. Returns true on Delete.
/// Demo confirmation title for a listing action, so it says what was done.
String demoListingActionTitle(String action) {
  return switch (action) {
    'pause' => 'Listing paused',
    'resume' => 'Listing live again',
    'mark_rented' => 'Marked rented',
    'renew' => 'Listing renewed',
    'delete_draft' => 'Draft deleted',
    'remove' => 'Listing deleted',
    _ => 'Listing updated',
  };
}

Future<bool> confirmListingDelete(
  BuildContext context,
  String title, {
  bool draft = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('delete-listing-dialog'),
      title: Text(
        homiziText(
          dialogContext,
          draft ? 'Delete this draft?' : 'Delete this listing?',
        ),
      ),
      content: Text(
        homiziText(
          dialogContext,
          draft
              ? '"$title" is removed. A draft was never shown to tenants.'
              : '"$title" stops showing to tenants. Leads you already have stay in your inbox.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(homiziText(dialogContext, 'Keep it')),
        ),
        TextButton(
          key: const Key('delete-listing-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            homiziText(dialogContext, 'Delete'),
            style: const TextStyle(color: HomiziColors.error),
          ),
        ),
      ],
    ),
  );
  return answer ?? false;
}
