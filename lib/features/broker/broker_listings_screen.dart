import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_broker.dart';
import 'package:homizi/ui/design/hz_batch10.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

class BrokerListingsScreen extends ConsumerWidget {
  const BrokerListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final empty = listings.asData?.value.isEmpty ?? false;
    void add() => context.push('${RoutePaths.postOwner}?broker=1');
    return Scaffold(
      key: const Key('broker-listings-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzBkTop(
              plain: empty ? 'Listings you manage' : 'Listings you',
              italic: empty ? '' : 'manage',
              sub: empty ? '' : 'Homes you post for owners',
              onBack: () => HomiziBackButton.leave(context),
              trailing: empty
                  ? null
                  : HzBkRoundButton(
                      buttonKey: const Key('broker-new-listing'),
                      icon: Icons.add,
                      label: 'Add a listing',
                      onPressed: add,
                    ),
            ),
            Expanded(
              child: listings.when(
                loading: () => const ListingListSkeleton(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                ),
                error: (error, stack) => _Message(
                  text: error is OwnerFailure
                      ? error.message
                      : 'Listings did not load.',
                  action: 'Try again',
                  onAction: () => ref.invalidate(ownerListingsProvider),
                ),
                data: (rows) {
                  if (rows.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                      children: [
                        HzEmptyPage(
                          key: const Key('broker-listings-empty'),
                          art: 'broker_individual',
                          badge: 'Free to list',
                          title: 'No listings',
                          italic: 'yet',
                          body:
                              'Homes you list for owners show up here with views and leads for each one.',
                          steps: const [
                            ('step_rules', 'Add details', 'Rent and rules'),
                            ('step_photo', 'Add photos', 'Every room'),
                            ('scene_verified', 'Go live', 'Meet tenants'),
                          ],
                          cta: 'Add a listing',
                          ctaKey: const Key('broker-listings-add'),
                          onCta: add,
                          footnote: 'Your fee is shown upfront to tenants',
                        ),
                      ],
                    );
                  }
                  return _BrokerListingTabs(rows: rows, onAdd: add);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Leads on a home: interests and visit requests.
int _leadCount(OwnerListing listing) =>
    listing.interests + listing.visitRequests;

/// Leads on one of the broker's homes, newest first as the gateway sends.
final _listingLeadsProvider = FutureProvider.autoDispose
    .family<List<OwnerLead>, String>(
      (ref, id) => ref.watch(ownerGatewayProvider).leads(id),
    );

class BrokerListingScreen extends ConsumerWidget {
  const BrokerListingScreen({required this.listingId, super.key});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final top = HzBrokerTop(
      plain: '',
      italic: 'Listing',
      onBack: () => HomiziBackButton.leave(context),
    );
    return listings.when(
      loading: () => const Scaffold(
        key: Key('broker-listing-screen'),
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => HzBrokerDetail(
        screenKey: const Key('broker-listing-screen'),
        header: top,
        bottom: HzBrokerButton(
          label: 'Try again',
          onPressed: () => ref.invalidate(ownerListingsProvider),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: HzEmptyLine(
              error is OwnerFailure ? error.message : 'Listings did not load.',
              art: 'home_flat',
            ),
          ),
        ],
      ),
      data: (rows) {
        OwnerListing? listing;
        for (final row in rows) {
          if (row.id == listingId) {
            listing = row;
            break;
          }
        }
        if (listing == null) {
          return HzBrokerDetail(
            screenKey: const Key('broker-listing-screen'),
            header: top,
            children: const [
              Padding(
                padding: EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: HzEmptyLine(
                  'This listing is not on your account.',
                  art: 'home_flat',
                ),
              ),
            ],
          );
        }
        final current = listing;
        final draft = canDeleteDraft(current.status);
        final edit = HzBrokerButton(
          buttonKey: const Key('broker-listing-edit'),
          label: draft ? 'Edit listing' : 'Edit',
          primary: draft,
          onPressed: () =>
              context.push('${RoutePaths.listingEditor}?id=${current.id}'),
        );
        return HzBrokerDetail(
          screenKey: const Key('broker-listing-screen'),
          bottom: Row(
            children: draft
                ? [
                    Expanded(child: _DeleteDraftButton(listing: current)),
                    const SizedBox(width: 10),
                    Expanded(child: edit),
                  ]
                : [
                    Expanded(child: edit),
                    const SizedBox(width: 10),
                    Expanded(
                      child: HzBrokerButton(
                        label: 'Matching seekers',
                        onPressed: () => context.push(RoutePaths.brokerBriefs),
                      ),
                    ),
                  ],
          ),
          children: [
            _ListingSummary(listing: current),
            HzBrokerHead('So far', note: ownerChipLabel(current.chip)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      tapKey: const Key('broker-listing-stats'),
                      value: current.views,
                      label: 'views',
                      art: 'step_photo',
                      onTap: () =>
                          context.push(RoutePaths.listingStats(current.id)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      tapKey: const Key('broker-listing-leads'),
                      value: _leadCount(current),
                      label: 'leads',
                      art: 'scene_chat',
                      onTap: () => context.push(RoutePaths.brokerLeads),
                    ),
                  ),
                ],
              ),
            ),
            _ListingLeads(listingId: current.id),
          ],
        );
      },
    );
  }
}

/// `.st3 div`: a big count, a small word and a picture in the corner.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.tapKey,
    required this.value,
    required this.label,
    required this.art,
    required this.onTap,
  });

  final Key tapKey;
  final int value;
  final String label;
  final String art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: tapKey,
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: SizedBox(
        height: 76,
        child: Stack(
          children: [
            Positioned(right: -2, bottom: -2, child: HzArt(art, size: 52)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$value',
                    style: Hz.display.copyWith(fontSize: 30, height: 1),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    homiziText(context, label),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF7A8396),
                    ),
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

/// `.lr2`: the latest leads on this home. Hidden when there are none or
/// they did not load.
class _ListingLeads extends ConsumerWidget {
  const _ListingLeads({required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leads = ref.watch(_listingLeadsProvider(listingId)).asData?.value;
    if (leads == null || leads.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HzBrokerHead(
          'Leads on this home',
          note: 'All',
          onNote: () => context.push(RoutePaths.brokerLeads),
        ),
        for (final lead in leads.take(3))
          InkWell(
            key: Key('broker-listing-lead-${lead.id}'),
            onTap: () => context.push(
              lead.kind == 'visit'
                  ? RoutePaths.brokerVisit(lead.id)
                  : RoutePaths.brokerLead(lead.id),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  HzBkFace(name: lead.nameLabel, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, lead.nameLabel),
                          style: Hz.display.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0,
                          ),
                        ),
                        Text(
                          homiziText(
                            context,
                            lead.kind == 'visit'
                                ? 'Asked for a visit'
                                : 'Interested',
                          ),
                          style: const TextStyle(fontSize: 12, color: Hz.muted),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      HzBkPill(
                        lead.status == 'new'
                            ? 'New'
                            : lead.kind == 'visit' && lead.status != 'closed'
                            ? 'Visit'
                            : ownerLeadStatusLabel(lead.status),
                        tone: lead.status == 'new'
                            ? 'new'
                            : lead.kind == 'visit' && lead.status != 'closed'
                            ? 'visit'
                            : lead.status == 'replied'
                            ? 'ok'
                            : 'grey',
                      ),
                      const SizedBox(height: 5),
                      Text(
                        hzBkAgo(lead.createdAt),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF7A8396),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Deletes a broker's draft the same way an owner does
/// ([confirmListingDelete], then `delete_draft`), then goes back to the
/// broker's listings. Shown only for drafts.
class _DeleteDraftButton extends ConsumerStatefulWidget {
  const _DeleteDraftButton({required this.listing});

  final OwnerListing listing;

  @override
  ConsumerState<_DeleteDraftButton> createState() => _DeleteDraftButtonState();
}

class _DeleteDraftButtonState extends ConsumerState<_DeleteDraftButton> {
  var _busy = false;

  Future<void> _delete() async {
    final yes = await confirmListingDelete(
      context,
      widget.listing.title,
      draft: true,
    );
    if (!yes || !mounted) {
      return;
    }
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: demoListingActionTitle('delete_draft'),
        detail: 'The home status is saved for this demo.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final message = await ref
          .read(ownerGatewayProvider)
          .act(widget.listing.id, 'delete_draft');
      if (!mounted) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      final text = homiziText(context, message);
      final router = GoRouter.maybeOf(context);
      ref.invalidate(ownerListingsProvider);
      if (router != null) {
        router.go(RoutePaths.brokerListings);
      } else {
        unawaited(Navigator.of(context).maybePop());
      }
      messenger.showSnackBar(SnackBar(content: Text(text)));
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return HzBrokerButton(
      buttonKey: const Key('broker-listing-delete-draft'),
      label: 'Delete draft',
      primary: false,
      danger: true,
      onPressed: _busy ? null : () => unawaited(_delete()),
    );
  }
}

/// `.lh` and `.lb2`: a peach picture header with the back button and the
/// status, then the white card with the title, the rent and who manages it.
class _ListingSummary extends StatelessWidget {
  const _ListingSummary({required this.listing});

  final OwnerListing listing;

  @override
  Widget build(BuildContext context) {
    final locality = listing.locality.trim();
    final title = listing.title.trim();
    final showLocality =
        locality.isNotEmpty &&
        !title.toLowerCase().contains(locality.toLowerCase());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 230,
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.4, -0.8),
              radius: 1.1,
              colors: [Color(0xFFFFF4EC), Color(0xFFFBE1D2)],
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: HzArt(_listingArt(listing.propertyType), size: 170),
              ),
              Positioned(
                left: 20,
                top: 10,
                child: HzBackButton(
                  onPressed: () => HomiziBackButton.leave(context),
                ),
              ),
              Positioned(
                right: 20,
                top: 20,
                child: HzBrokerPill(
                  ownerChipLabel(listing.chip),
                  tone: switch (listing.chip) {
                    'live' => 'ok',
                    'draft' => 'amber',
                    _ => 'grey',
                  },
                ),
              ),
            ],
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -22),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A172033),
                  blurRadius: 30,
                  offset: Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: homiziText(context, title)),
                      if (showLocality) ...[
                        const TextSpan(text: ', '),
                        TextSpan(
                          text: homiziText(context, locality),
                          style: Hz.serif,
                        ),
                      ],
                    ],
                  ),
                  style: Hz.display.copyWith(fontSize: 23, height: 1.15),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      formatInr(listing.rentInr),
                      style: Hz.display.copyWith(
                        fontSize: 22,
                        color: Hz.accent,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        homiziText(context, '/month'),
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF7F4),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const HzArt('broker_individual', size: 34),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, 'You manage this home'),
                              style: Hz.display.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0,
                              ),
                            ),
                            Text(
                              homiziText(context, 'Listed by you as a broker'),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF7A8396),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BrokerListingTabs extends StatefulWidget {
  const _BrokerListingTabs({required this.rows, required this.onAdd});

  final List<OwnerListing> rows;
  final VoidCallback onAdd;

  @override
  State<_BrokerListingTabs> createState() => _BrokerListingTabsState();
}

class _BrokerListingTabsState extends State<_BrokerListingTabs> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    // "In review" also holds drafts, which wait for the broker to finish
    // them; every other home (live, paused, rented) is under "Live" with its
    // own status pill.
    bool waiting(OwnerListing row) =>
        row.chip == 'in_review' || row.chip == 'draft' || row.chip.isEmpty;
    final live = [
      for (final row in widget.rows)
        if (!waiting(row)) row,
    ];
    final review = [
      for (final row in widget.rows)
        if (waiting(row)) row,
    ];
    final shown = _tab == 1 ? review : live;
    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        HzBkSeg(
          keyPrefix: 'broker-listings-tab',
          labels: const ['Live', 'In review'],
          counts: [live.length, review.length],
          selected: _tab,
          onSelected: (index) => setState(() => _tab = index),
        ),
        const SizedBox(height: 14),
        for (final row in shown)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: _ListingCard(
              listing: row,
              onTap: () => context.push(RoutePaths.brokerListing(row.id)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
          child: Material(
            color: const Color(0xFFFBF7F4),
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              key: const Key('broker-listings-another'),
              borderRadius: BorderRadius.circular(22),
              onTap: widget.onAdd,
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    const HzArt('step_photo', size: 96),
                    const SizedBox(height: 8),
                    Text(
                      homiziText(context, 'List another home'),
                      style: Hz.display.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(context, 'Takes about 5 minutes'),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// `.lx`: a home with its picture, status and views on top, then the
/// title, the rent and its leads.
class _ListingCard extends StatelessWidget {
  const _ListingCard({required this.listing, required this.onTap});

  final OwnerListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final waiting = listing.chip == 'in_review' || listing.chip == 'draft';
    final leads = _leadCount(listing);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('broker-listing-card-${listing.id}'),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFF0E8E2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 128,
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.4, -0.8),
                    radius: 1.1,
                    colors: [Color(0xFFFFF4EC), Color(0xFFFBE1D2)],
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: HzArt(
                        _listingArt(listing.propertyType),
                        size: 118,
                      ),
                    ),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: HzBkPill(
                        listing.chip == 'live'
                            ? '● ${ownerChipLabel(listing.chip)}'
                            : ownerChipLabel(listing.chip),
                        tone: switch (listing.chip) {
                          'live' => 'ok',
                          'in_review' || 'draft' => 'amber',
                          _ => 'grey',
                        },
                      ),
                    ),
                    if (!waiting)
                      Positioned(
                        right: 12,
                        top: 12,
                        child: Container(
                          height: 22,
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xE6FFFFFF),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            listing.views == 1
                                ? '1 view'
                                : '${listing.views} views',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Hz.ink,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listing.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Hz.display.copyWith(
                              fontSize: 15.5,
                              letterSpacing: 0,
                            ),
                          ),
                          Text(
                            formatInr(listing.rentInr),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Hz.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          waiting ? '–' : '$leads',
                          style: Hz.display.copyWith(fontSize: 18, height: 1),
                        ),
                        Text(
                          homiziText(context, leads == 1 ? 'lead' : 'leads'),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF7A8396),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The canvas picture for a home's type.
String _listingArt(String type) {
  final lower = type.toLowerCase();
  if (lower.contains('villa') || lower.contains('house')) {
    return 'home_villa';
  }
  if (lower.contains('pg')) {
    return 'home_pg';
  }
  if (lower.contains('room')) {
    return 'home_room';
  }
  return 'home_flat';
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.action,
    required this.onAction,
  });

  final String text;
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
            HzEmptyLine(text, art: 'home_flat'),
            const SizedBox(height: 16),
            HzCta(label: action, onPressed: onAction),
          ],
        ),
      ),
    );
  }
}
