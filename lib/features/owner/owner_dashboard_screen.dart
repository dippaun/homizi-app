import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/ordered_range.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/range_field.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_leads_sheet.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/trust/trust_badge_section.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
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
    return HandoffScaffold(
      scaffoldKey: const Key('owner-dashboard'),
      bar: HandoffBar(
        title: 'Dashboard',
        onBack: () => handoffLeave(context),
        trailing: HandoffPill(
          pillKey: const Key('owner-new-listing'),
          label: 'New listing',
          icon: Icons.add,
          tone: HandoffTone.accent,
          onTap: () => context.push('${RoutePaths.listingEditor}?fresh=1'),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Text('My listings', style: handoffSectionTitle),
          ),
          Expanded(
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
              data: (rows) {
                final views = rows.fold<int>(0, (sum, row) => sum + row.views);
                final interested = rows.fold<int>(
                  0,
                  (sum, row) => sum + row.interests,
                );
                final visits = rows.fold<int>(
                  0,
                  (sum, row) => sum + row.visitRequests,
                );
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    if (rows.isNotEmpty) ...[
                      Row(
                        children: [
                          Expanded(
                            child: HandoffStat(
                              value: '$views',
                              label: 'Views',
                              meaning: IconTileMeaning.chat,
                              icon: Icons.visibility_outlined,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: HandoffStat(
                              value: '$interested',
                              label: 'Interested',
                              meaning: IconTileMeaning.likes,
                              icon: Icons.favorite_border,
                              tone: HandoffTone.roommate,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: HandoffStat(
                              value: '$visits',
                              label: 'Visits',
                              meaning: IconTileMeaning.safety,
                              icon: Icons.calendar_today_outlined,
                              tone: HandoffTone.success,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    const TrustBadgeSection(),
                    const SizedBox(height: 12),
                    if (rows.isEmpty)
                      _DashboardMessage(
                        title: 'No listings yet',
                        body:
                            'List your home free. A draft stays private until you publish.',
                        action: 'Start a listing',
                        onAction: () =>
                            context.push('${RoutePaths.listingEditor}?fresh=1'),
                      )
                    else
                      for (final listing in rows) ...[
                        OwnerListingCard(listing: listing),
                        const SizedBox(height: 12),
                      ],
                    Row(
                      children: [
                        Expanded(
                          child: HandoffSecondaryCta(
                            label: 'Leads',
                            onPressed: () => context.push(RoutePaths.hostLeads),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: HandoffSecondaryCta(
                            label: 'Matching tenants',
                            onPressed: () =>
                                context.push(RoutePaths.hostSeekers),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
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
            Text(
              homiziText(context, title),
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(homiziText(context, body), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAction,
              child: Text(homiziText(context, action)),
            ),
          ],
        ),
      ),
    );
  }
}

/// One listing with its Edit, Pause, Delete and lead actions. Reused by the
/// partner workspace so brokers manage listings the same way.
class OwnerListingCard extends ConsumerStatefulWidget {
  const OwnerListingCard({required this.listing, super.key});

  final OwnerListing listing;

  @override
  ConsumerState<OwnerListingCard> createState() => OwnerListingCardState();
}

class OwnerListingCardState extends ConsumerState<OwnerListingCard> {
  var _busy = false;

  Future<void> _act(String action) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Listing posted',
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

  Future<void> _showViewers() async {
    setState(() => _busy = true);
    try {
      final people = await ref
          .read(ownerGatewayProvider)
          .listingViewers(widget.listing.id);
      if (!mounted) {
        return;
      }
      await showModalBottomSheet<void>(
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

  Future<void> _showTenants() async {
    setState(() => _busy = true);
    try {
      final people = await ref
          .read(ownerGatewayProvider)
          .interestedTenants(widget.listing.id);
      if (!mounted) {
        return;
      }
      await showModalBottomSheet<void>(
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

  Future<void> _showLeads() async {
    setState(() => _busy = true);
    try {
      final leads = await ref
          .read(ownerGatewayProvider)
          .leads(widget.listing.id);
      if (!mounted) {
        return;
      }
      await showModalBottomSheet<void>(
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
              return OwnerLeadsSheet(leads: leads, controller: controller);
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

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final scheme = Theme.of(context).colorScheme;
    final detail = [
      if (listing.place.trim().isNotEmpty && listing.place.trim() != ',')
        listing.place.trim(),
      '${listing.views} views · ${listing.interests} interested',
    ].join(' · ');
    return HandoffSection(
      sectionKey: Key('owner-listing-${listing.id}'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HandoffRow(
            title: listing.title,
            subtitle: detail,
            trailing: HandoffPill(
              pillKey: Key('status-${listing.chip}'),
              label: ownerChipLabel(listing.chip),
              tone: listing.chip == 'live'
                  ? HandoffTone.success
                  : listing.chip == 'draft'
                  ? HandoffTone.caution
                  : HandoffTone.neutral,
            ),
            onTap: () => context.push(RoutePaths.listingStats(listing.id)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canEditListing(listing.status))
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => context.push(
                            '${RoutePaths.listingEditor}?id=${listing.id}',
                          ),
                    child: Text(homiziText(context, 'Edit')),
                  ),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => context.push(RoutePaths.listingStats(listing.id)),
                  child: Text(homiziText(context, 'Stats')),
                ),
                OutlinedButton(
                  key: Key('viewers-${listing.id}'),
                  onPressed: _busy ? null : () => unawaited(_showViewers()),
                  child: Text(homiziText(context, 'Viewers')),
                ),
                OutlinedButton(
                  key: Key('interested-${listing.id}'),
                  onPressed: _busy ? null : () => unawaited(_showTenants()),
                  child: Text(homiziText(context, 'Interested tenants')),
                ),
                OutlinedButton(
                  key: Key('leads-${listing.id}'),
                  onPressed: _busy ? null : () => unawaited(_showLeads()),
                  child: Text(homiziText(context, 'Leads')),
                ),
                OutlinedButton(
                  key: Key('photos-${listing.id}'),
                  onPressed: _busy
                      ? null
                      : () => context.push(RoutePaths.photoManager),
                  child: Text(homiziText(context, 'Photos')),
                ),
                OutlinedButton(
                  key: Key('visits-${listing.id}'),
                  onPressed: _busy
                      ? null
                      : () => context.push(RoutePaths.hostVisits),
                  child: Text(homiziText(context, 'Visits')),
                ),
                if (canPauseListing(listing.status))
                  OutlinedButton(
                    key: Key('pause-${listing.id}'),
                    onPressed: _busy ? null : () => unawaited(_act('pause')),
                    child: Text(homiziText(context, 'Pause')),
                  ),
                if (canResumeListing(listing.status))
                  OutlinedButton(
                    key: Key('resume-${listing.id}'),
                    onPressed: _busy ? null : () => unawaited(_act('resume')),
                    child: Text(homiziText(context, 'Resume')),
                  ),
                if (canMarkRented(listing.status))
                  OutlinedButton(
                    key: Key('rented-${listing.id}'),
                    onPressed: _busy
                        ? null
                        : () => unawaited(_act('mark_rented')),
                    child: Text(homiziText(context, 'Mark rented')),
                  ),
                if (canRenewListing(listing.status))
                  OutlinedButton(
                    key: Key('renew-${listing.id}'),
                    onPressed: _busy ? null : () => unawaited(_act('renew')),
                    child: Text(homiziText(context, 'Renew')),
                  ),
                if (canDeleteDraft(listing.status))
                  TextButton(
                    key: Key('delete-draft-${listing.id}'),
                    onPressed: _busy
                        ? null
                        : () => unawaited(_act('delete_draft')),
                    child: Text(
                      homiziText(context, 'Delete draft'),
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                if (canRemoveListing(listing.status))
                  TextButton(
                    key: Key('delete-listing-${listing.id}'),
                    onPressed: _busy ? null : () => unawaited(_confirmRemove()),
                    child: Text(
                      homiziText(context, 'Delete'),
                      style: TextStyle(color: scheme.error),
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

class _InterestedTenantsSheet extends StatefulWidget {
  const _InterestedTenantsSheet({
    required this.people,
    required this.controller,
  });

  final List<InterestedTenant> people;
  final ScrollController controller;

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
                  _InterestedTenantTile(person: person),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _InterestedTenantTile extends ConsumerWidget {
  const _InterestedTenantTile({required this.person});

  final InterestedTenant person;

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
          HomiziCardChip('Move-in ${person.moveInIso}'),
        for (final tag in person.lifestyle.take(1)) HomiziCardChip(tag),
      ],
      lines: [if (person.about.isNotEmpty) person.about],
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
Future<bool> confirmListingDelete(BuildContext context, String title) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('delete-listing-dialog'),
      title: Text(homiziText(dialogContext, 'Delete this listing?')),
      content: Text(
        homiziText(
          dialogContext,
          '"$title" stops showing to tenants. Leads you already have stay in your inbox.',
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
