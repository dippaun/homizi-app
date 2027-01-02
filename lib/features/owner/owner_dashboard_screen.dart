import 'dart:async';
import 'dart:ui' show ImageFilter;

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
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/host/host_leads_screen.dart';
import 'package:homizi/features/interest/tenant_card.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_home_hero.dart';
import 'package:homizi/features/owner/owner_leads_sheet.dart';
import 'package:homizi/features/owner/owner_listings_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/owner/owner_top_seekers.dart';
import 'package:homizi/features/owner/owner_view_weeks.dart';
import 'package:homizi/features/post_property/post_listing_path.dart';
import 'package:homizi/features/quality/quality_card.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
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
          loading: () => const StatsSkeleton(),
          error: (error, stack) => _DashboardMessage(
            title: 'Listings did not load',
            body: error is OwnerFailure
                ? error.message
                : 'Retry to read your listings.',
            action: 'Try again',
            onAction: () => ref.invalidate(ownerListingsProvider),
          ),
          data: (rows) => HomiziRefreshIndicator(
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

/// Every lead on the owner's homes, newest first, for the home sections.
/// Empty when they did not load.
final ownerHomeLeadsProvider = FutureProvider.autoDispose<List<HostLeadRow>>((
  ref,
) async {
  try {
    return await loadHostLeadRows(ref.watch(ownerGatewayProvider));
  } on Object {
    return const [];
  }
});

/// The canvas owner home with at least one listing. The picture row
/// switches the section under it: My listing, Seekers, Visits, Leads,
/// Flatmates.
class _OwnerDeskHome extends ConsumerStatefulWidget {
  const _OwnerDeskHome({required this.rows});

  final List<OwnerListing> rows;

  @override
  ConsumerState<_OwnerDeskHome> createState() => _OwnerDeskHomeState();
}

class _OwnerDeskHomeState extends ConsumerState<_OwnerDeskHome> {
  var _panel = 0;

  static String _size(String title) {
    final match = RegExp(
      r'(\d)\s*(bhk|rk)',
      caseSensitive: false,
    ).firstMatch(title);
    if (match == null) {
      return 'home';
    }
    return '${match.group(1)} ${match.group(2)!.toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final hero = ownerHeroListing(rows)!;
    final seekers =
        ref.watch(ownerTopSeekersProvider).asData?.value ?? const [];
    final leads = ref.watch(ownerHomeLeadsProvider).asData?.value ?? const [];
    final visits = [
      for (final row in leads)
        if ((row.lead.kind == 'visit' || ownerLeadIsBooked(row.lead.status)) &&
            row.lead.status != 'closed')
          row,
    ];
    final fresh = [
      for (final row in leads)
        if (row.lead.kind != 'visit' && row.lead.status == 'new') row,
    ];
    final flatmates = [
      for (final row in seekers)
        if (row.profile.roomType == 'shared') row,
    ];
    final links = [
      'Edit and boost your listing',
      'Best seekers for your ${_size(hero.title)}',
      'Visits this week',
      'New leads waiting',
      'Flatmates who fit your home',
    ];
    final heads = [
      'Your listing',
      'Seekers for you',
      'Upcoming visits',
      'New leads',
      'Flatmates for your room',
    ];
    final counts = [
      null,
      seekers.isEmpty ? null : seekers.first.total,
      visits.length,
      fresh.length,
      flatmates.length,
    ];
    final targets = [
      RoutePaths.ownerDashboard,
      RoutePaths.hostTopMatches,
      RoutePaths.hostVisits,
      RoutePaths.hostLeads,
      RoutePaths.hostTopMatches,
    ];
    final count = counts[_panel];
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
            art: 'live_any',
          ),
          HzDeskStops(
            selected: _panel,
            stops: [
              HzDeskStop(
                art: 'bhk_2',
                label: 'My listing',
                key: const Key('owner-stop-listing'),
                onTap: () => setState(() => _panel = 0),
              ),
              HzDeskStop(
                art: 'live_any',
                label: 'Seekers',
                key: const Key('owner-stop-seekers'),
                onTap: () => setState(() => _panel = 1),
              ),
              HzDeskStop(
                art: 'visit_yes',
                label: 'Visits',
                key: const Key('owner-stop-visits'),
                onTap: () => setState(() => _panel = 2),
              ),
              HzDeskStop(
                art: 'visit_common',
                label: 'Leads',
                key: const Key('owner-stop-leads'),
                onTap: () => setState(() => _panel = 3),
              ),
              HzDeskStop(
                art: 'role_flatmate',
                label: 'Flatmates',
                key: const Key('owner-stop-flatmates'),
                onTap: () => setState(() => _panel = 4),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _BoostLink(title: links[_panel]),
          HzDeskHead(
            heads[_panel],
            link: _panel == 0
                ? 'All listings'
                : count != null && count > 0
                ? 'See all $count'
                : 'See all',
            onLink: () => context.push(targets[_panel]),
          ),
          switch (_panel) {
            0 => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: OwnerListingCard(listing: hero),
            ),
            1 => _SeekerList(
              rows: seekers.take(3).toList(),
              empty: 'Seekers who fit your home show up here.',
              action: 'View',
            ),
            2 => _LeadList(
              rows: visits.take(3).toList(),
              empty: 'Visit requests show up here.',
              target: RoutePaths.hostVisits,
            ),
            3 => _LeadList(
              rows: fresh.take(3).toList(),
              empty: 'New leads show up here.',
              target: RoutePaths.hostLeads,
            ),
            _ => _SeekerList(
              rows: flatmates.take(3).toList(),
              empty: 'People looking for a room in a shared home show up here.',
              action: 'Invite',
            ),
          },
        ],
      ),
    );
  }
}

/// Seekers on the owner home: face, name and age, one line, their fit.
class _SeekerList extends StatelessWidget {
  const _SeekerList({
    required this.rows,
    required this.empty,
    required this.action,
  });

  final List<OwnerTopSeeker> rows;
  final String empty;
  final String action;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: HzEmptyLine(empty, art: 'live_any'),
      );
    }
    return Column(
      key: const Key('owner-home-seekers'),
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: InkWell(
              key: Key('owner-home-seeker-${row.profile.id}'),
              borderRadius: BorderRadius.circular(18),
              onTap: () => context.push(RoutePaths.hostTopMatches),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: Hz.card(radius: 18),
                child: Row(
                  children: [
                    HzPhoto(
                      photo: row.profile.photoAsset,
                      name: row.profile.name,
                      size: 52,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.profile.age == null
                                ? row.profile.name
                                : '${row.profile.name}, ${row.profile.age}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Hz.display.copyWith(
                              fontSize: 15,
                              letterSpacing: 0,
                            ),
                          ),
                          Text(
                            [
                              if (row.profile.occupationLabel.trim().isNotEmpty)
                                row.profile.occupationLabel.trim(),
                              if (row.profile.hasBudget)
                                'budget ${row.profile.budgetText}',
                              if (row.profile.moveInLabel.trim().isNotEmpty)
                                'moves ${row.profile.moveInLabel.trim()}',
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Hz.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      children: [
                        HomiziWaterScore(percent: row.score, size: 42),
                        const SizedBox(height: 4),
                        Text(
                          homiziText(context, action),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Hz.accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Leads or visits on the owner home: who, which home, and a reply pill.
class _LeadList extends StatelessWidget {
  const _LeadList({
    required this.rows,
    required this.empty,
    required this.target,
  });

  final List<HostLeadRow> rows;
  final String empty;
  final String target;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: HzEmptyLine(empty, art: 'visit_yes'),
      );
    }
    return Column(
      key: const Key('owner-home-leads'),
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: InkWell(
              key: Key('owner-home-lead-${row.lead.id}'),
              borderRadius: BorderRadius.circular(18),
              onTap: () => context.push(target),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: Hz.card(radius: 18),
                child: Row(
                  children: [
                    HzArt(
                      row.lead.kind == 'visit' ? 'visit_yes' : 'live_any',
                      size: 46,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(
                              context,
                              row.lead.kind == 'visit'
                                  ? '${row.lead.nameLabel} wants to visit'
                                  : '${row.lead.nameLabel} is interested',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Hz.display.copyWith(
                              fontSize: 14.5,
                              letterSpacing: 0,
                            ),
                          ),
                          Text(
                            row.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Hz.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    HzTintPill(
                      label: row.lead.kind == 'visit'
                          ? ownerLeadStatusLabel(row.lead.status)
                          : 'Reply',
                      tone: row.lead.kind == 'visit' ? 'info' : 'warn',
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Edit and boost your listing": the best seekers' faces and the top
/// server fit (`ownerTopSeekersProvider`). Without a scored seeker the
/// faces and the match pill stay hidden.
class _BoostLink extends ConsumerWidget {
  const _BoostLink({required this.title});

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = ref.watch(ownerTopSeekersProvider).asData?.value ?? const [];
    final faces = [
      for (final row in top.take(3))
        if (row.profile.photoAsset.trim().isNotEmpty) row.profile,
    ];
    return InkWell(
      key: const Key('owner-best-seekers'),
      onTap: () => context.push(RoutePaths.hostTopMatches),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 14, 8),
        child: Row(
          children: [
            if (faces.isEmpty)
              const HzArt('who_single', size: 40)
            else
              SizedBox(
                width: 40.0 + (faces.length - 1) * 14,
                height: 40,
                child: Stack(
                  children: [
                    for (var i = 0; i < faces.length; i++)
                      Positioned(
                        left: i * 14.0,
                        child: HzPhoto(
                          photo: faces[i].photoAsset,
                          name: faces[i].name,
                          size: 40,
                          border: 2,
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Hz.display.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                  Text(
                    homiziText(context, 'Ranked by HOMIZI fit'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
            if (top.isNotEmpty) ...[
              _MatchPill(score: top.first.score),
              const SizedBox(width: 6),
            ],
            const Icon(Icons.chevron_right, color: Hz.ink, size: 22),
          ],
        ),
      ),
    );
  }
}

/// `.apq`: the orange "94% MATCH" pill.
class _MatchPill extends StatelessWidget {
  const _MatchPill({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('owner-best-match'),
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
          stops: [0, 0.45, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x42D63E12),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$score',
                  style: Hz.display.copyWith(
                    fontSize: 16,
                    color: Colors.white,
                    height: 1,
                  ),
                ),
                const TextSpan(
                  text: '%',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Text(
            homiziText(context, 'MATCH'),
            style: const TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: Colors.white,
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
        HzOwnerEmpty(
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
          onCta: () => context.push(postListingPathOf(context)),
          footnote: 'Free to list · verified tenants only',
        ),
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

/// Where an [OwnerListingCard] sits.
enum OwnerCardStyle {
  /// The canvas owner home card: picture, Edit listing / Photos / Stats.
  home,

  /// The canvas My listings card: picture with views, a week chart and
  /// Stats / Photos / Preview.
  myListings,
}

/// One listing with its Edit, Pause, Delete and lead actions. Reused by the
/// partner workspace so brokers manage listings the same way.
class OwnerListingCard extends ConsumerStatefulWidget {
  const OwnerListingCard({
    required this.listing,
    this.compact = false,
    this.style = OwnerCardStyle.home,
    super.key,
  });

  final OwnerListing listing;

  /// A short row for second and later listings.
  final bool compact;

  final OwnerCardStyle style;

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
    final yes = await confirmListingDelete(
      context,
      widget.listing.title,
      photos: widget.listing.photoCount,
    );
    if (yes && mounted) {
      await _act('remove');
    }
  }

  Future<void> _confirmDeleteDraft() async {
    final yes = await confirmListingDelete(
      context,
      widget.listing.title,
      draft: true,
      photos: widget.listing.photoCount,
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
    if (widget.style == OwnerCardStyle.myListings) {
      return _myListingsCard(listing);
    }
    return _homeCard(listing);
  }

  /// "Semi-furnished · Available 1 Jan · 4 photos" from `properties`; the
  /// locality when none of those are known.
  String _facts(OwnerListing listing) {
    final furnishing = switch (listing.furnishing) {
      'furnished' || 'fully_furnished' => 'Furnished',
      'semi_furnished' || 'semi' => 'Semi-furnished',
      'unfurnished' => 'Unfurnished',
      _ => '',
    };
    final available = listing.availableFrom;
    final photos = listing.photoCount;
    final parts = [
      if (furnishing.isNotEmpty) furnishing,
      if (available != null) 'Available ${_dayMonth(available)}',
      if (photos != null) photos == 1 ? '1 photo' : '$photos photos',
    ];
    if (parts.isNotEmpty) {
      return parts.join(' · ');
    }
    final place = listing.place.trim();
    return place.isNotEmpty && place != ',' ? place : '';
  }

  static String _dayMonth(DateTime day) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${day.day} ${months[day.month - 1]}';
  }

  /// "Live · 6 days" once the live date is known, else the status word.
  String _statusLabel(OwnerListing listing) {
    final base = ownerChipLabel(listing.chip);
    final since = listing.publishedAt;
    if (listing.chip != 'live' || since == null) {
      return base;
    }
    final days = DateTime.now().difference(since).inDays;
    if (days < 1) {
      return '$base · today';
    }
    return days == 1 ? '$base · 1 day' : '$base · $days days';
  }

  Widget _homeCard(OwnerListing listing) {
    final facts = _facts(listing);
    final seekers = ref.watch(ownerTopSeekersProvider).asData?.value;
    final seekerCount = seekers == null || seekers.isEmpty
        ? null
        : seekers.first.total;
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
                  Positioned(
                    left: 12,
                    top: 12,
                    child: HzStatusPill(
                      pillKey: Key('status-${listing.chip}'),
                      label: _statusLabel(listing),
                      tone: _tone,
                    ),
                  ),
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
                if (facts.isNotEmpty)
                  Text(
                    homiziText(context, facts),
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
                    if (seekerCount != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: HzStatTile(
                          tileKey: Key('seekers-${listing.id}'),
                          art: 'live_any',
                          value: '$seekerCount',
                          label: 'seekers',
                          onTap: () => context.push(RoutePaths.hostTopMatches),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Expanded(
                      child: HzStatTile(
                        tileKey: Key('interested-${listing.id}'),
                        art: 'visit_common',
                        value: '${listing.interests}',
                        label: 'leads',
                        onTap: _busy ? null : () => unawaited(_showTenants()),
                      ),
                    ),
                  ],
                ),
                _StrengthRow(listing: listing),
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

  Widget _myListingsCard(OwnerListing listing) {
    final weekly = ref.watch(ownerViewWeeksProvider).asData?.value;
    final days = ref.watch(ownerWeekDaysProvider(listing.id)).asData?.value;
    final weekViews =
        weekly?[listing.id]?.thisWeek ??
        (days == null || days.isEmpty
            ? null
            : days.fold<int>(0, (sum, value) => sum + value));
    final seekers = ref.watch(ownerTopSeekersProvider).asData?.value;
    final seekerCount = seekers == null || seekers.isEmpty
        ? null
        : seekers.first.total;
    final line = [
      '${formatInr(listing.rentInr)}/month',
      if (seekerCount != null)
        seekerCount == 1 ? '1 seeker' : '$seekerCount seekers',
      listing.interests == 1 ? '1 lead' : '${listing.interests} leads',
    ].join(' · ');
    final live = listing.chip == 'live';
    return Container(
      key: Key('owner-listing-${listing.id}'),
      clipBehavior: Clip.antiAlias,
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => context.push(RoutePaths.listingStats(listing.id)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 150,
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(-0.4, -0.6),
                      radius: 1.1,
                      colors: [Color(0xFFFFF1E8), Color(0xFFFBE3D4)],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Center(child: HzArt(_art, size: 140)),
                      Positioned(
                        left: 10,
                        top: 10,
                        child: _PhotoTag(
                          key: Key('status-${listing.chip}'),
                          label: _statusLabel(listing),
                          live: live,
                        ),
                      ),
                      Positioned(right: 4, top: 4, child: _more()),
                      if (weekViews != null)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: _PhotoTag(
                            label: '$weekViews views this week',
                            eye: true,
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              listing.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Hz.display.copyWith(
                                fontSize: 16,
                                letterSpacing: 0,
                              ),
                            ),
                            Text(
                              homiziText(context, line),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Hz.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      HzMiniBars(values: days ?? const []),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Row(
              children: [
                HzArtAction(
                  actionKey: Key('stats-card-${listing.id}'),
                  art: 'fee_percent',
                  label: 'Stats',
                  onTap: () =>
                      context.push(RoutePaths.listingStats(listing.id)),
                ),
                HzArtAction(
                  actionKey: Key('photos-card-${listing.id}'),
                  art: 'step_photo',
                  label: 'Photos',
                  divider: true,
                  onTap: () => context.push(
                    '${RoutePaths.listingEditor}?id=${listing.id}&photos=1',
                  ),
                ),
                HzArtAction(
                  actionKey: Key('preview-card-${listing.id}'),
                  art: 'splash_homes',
                  label: 'Preview',
                  divider: true,
                  onTap: () => context.push(
                    live
                        ? RoutePaths.listing(listing.id)
                        : '${RoutePaths.listingEditor}?id=${listing.id}',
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

/// `.ph .tag` / `.ph .vw`: a white pill on the listing picture, with a
/// pulsing green dot for live or an orange eye for views.
class _PhotoTag extends StatelessWidget {
  const _PhotoTag({
    required this.label,
    this.live = false,
    this.eye = false,
    super.key,
  });

  final String label;
  final bool live;
  final bool eye;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xF5FFFFFF),
        borderRadius: BorderRadius.circular(99),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26172033),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (eye)
            const Icon(Icons.visibility_outlined, size: 14, color: Hz.accent)
          else
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: live ? const Color(0xFF1E9E50) : const Color(0xFFB0872F),
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 6),
          Text(
            homiziText(context, label),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: eye ? FontWeight.w600 : FontWeight.w700,
              color: eye
                  ? Hz.ink
                  : (live ? const Color(0xFF1E6B3A) : const Color(0xFF7A5B12)),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Listing strength": the share of the required listing checks
/// (`my_quality_gaps`: name, city, locality, three photos) that are done.
/// Hidden until that report loads.
class _StrengthRow extends ConsumerWidget {
  const _StrengthRow({required this.listing});

  final OwnerListing listing;

  static const _checks = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(myQualityProvider).asData?.value;
    if (report == null) {
      return const SizedBox.shrink();
    }
    var missing = 0;
    for (final gap in report.listings) {
      if (gap.id == listing.id) {
        missing = gap.missing.length.clamp(0, _checks);
      }
    }
    final percent = ((_checks - missing) * 100 / _checks).round();
    return InkWell(
      key: Key('strength-${listing.id}'),
      borderRadius: BorderRadius.circular(14),
      onTap: canEditListing(listing.status)
          ? () => context.push('${RoutePaths.listingEditor}?id=${listing.id}')
          : null,
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          children: [
            HomiziWaterScore(percent: percent, size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, 'Listing strength'),
                    style: Hz.display.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                  Text(
                    homiziText(
                      context,
                      'How complete your listing looks to seekers',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Hz.muted),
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
  int? photos,
}) async {
  final photoWords = photos == null || photos == 0
      ? ''
      : photos == 1
      ? ' and its 1 photo'
      : ' and its $photos photos';
  final answer = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x52172033),
    builder: (dialogContext) => BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
      child: Dialog(
        key: const Key('delete-listing-dialog'),
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 130,
                height: 108,
                child: HzArt('glass_2bhk', size: 108),
              ),
              const SizedBox(height: 14),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: homiziText(dialogContext, 'Delete this')),
                    TextSpan(
                      text:
                          ' ${homiziText(dialogContext, draft ? 'draft' : 'listing')}',
                      style: Hz.serif.copyWith(
                        fontSize: 21,
                        color: HomiziColors.error,
                      ),
                    ),
                    const TextSpan(text: '?'),
                  ],
                ),
                textAlign: TextAlign.center,
                style: Hz.display.copyWith(fontSize: 21),
              ),
              const SizedBox(height: 8),
              Text(
                homiziText(
                  dialogContext,
                  draft
                      ? '“$title”$photoWords will be removed. This can\'t be undone.'
                      : '“$title” stops showing to tenants. Leads you already have stay in your inbox.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.4,
                  color: Hz.muted,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  key: const Key('delete-listing-confirm'),
                  style: FilledButton.styleFrom(
                    backgroundColor: HomiziColors.error,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(
                    homiziText(
                      dialogContext,
                      draft ? 'Delete draft' : 'Delete listing',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: TextButton(
                  key: const Key('delete-listing-keep'),
                  style: TextButton.styleFrom(
                    foregroundColor: Hz.ink,
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(homiziText(dialogContext, 'Keep it')),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return answer ?? false;
}
