import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/kit/kit.dart';

class BrokerListingsScreen extends ConsumerWidget {
  const BrokerListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final count = listings.asData?.value.length;
    return HandoffScaffold(
      scaffoldKey: const Key('broker-listings-screen'),
      bar: HandoffBar(
        // The broker's Listings tab: no Back arrow.
        title: count == null ? 'My listings' : 'My listings · $count',
        trailing: TextButton(
          key: const Key('broker-new-listing'),
          onPressed: () => context.push('${RoutePaths.postOwner}?broker=1'),
          child: const Text(
            '+ Add',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              color: HomiziColors.accent,
            ),
          ),
        ),
      ),
      body: listings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _Message(
          text: error is OwnerFailure
              ? error.message
              : 'Listings did not load.',
          action: 'Try again',
          onAction: () => ref.invalidate(ownerListingsProvider),
        ),
        data: (rows) {
          if (rows.isEmpty) {
            return _Message(
              text: 'No listings yet. A draft stays private until you publish.',
              action: 'New listing',
              onAction: () => context.push('${RoutePaths.postOwner}?broker=1'),
            );
          }
          return _BrokerListingTabs(rows: rows);
        },
      ),
    );
  }
}

class BrokerListingScreen extends ConsumerWidget {
  const BrokerListingScreen({required this.listingId, super.key});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    return listings.when(
      loading: () => const Scaffold(
        key: Key('broker-listing-screen'),
        backgroundColor: HomiziColors.soft,
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => BrokerPage(
        screenKey: const Key('broker-listing-screen'),
        title: 'Listing',
        children: [
          Text(
            homiziText(
              context,
              error is OwnerFailure ? error.message : 'Listings did not load.',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => ref.invalidate(ownerListingsProvider),
            child: Text(homiziText(context, 'Try again')),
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
          return BrokerPage(
            screenKey: const Key('broker-listing-screen'),
            title: 'Listing',
            children: [
              Text(homiziText(context, 'This listing is not on your account.')),
            ],
          );
        }
        final current = listing;
        return BrokerPage(
          screenKey: const Key('broker-listing-screen'),
          title: 'Listing',
          children: [
            _ListingSummary(listing: current),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('broker-listing-edit'),
              onPressed: () =>
                  context.push('${RoutePaths.listingEditor}?id=${current.id}'),
              child: Text(homiziText(context, 'Edit listing')),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('broker-listing-leads'),
              onPressed: () => context.push(RoutePaths.brokerLeads),
              child: Text(homiziText(context, 'Leads')),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('broker-listing-visits'),
              onPressed: () => context.push(RoutePaths.brokerVisits),
              child: Text(homiziText(context, 'Visits')),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('broker-listing-stats'),
              onPressed: () =>
                  context.push(RoutePaths.listingStats(current.id)),
              child: Text(homiziText(context, 'Listing performance')),
            ),
            if (canDeleteDraft(current.status)) ...[
              const SizedBox(height: 8),
              _DeleteDraftButton(listing: current),
            ],
          ],
        );
      },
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
    return OutlinedButton(
      key: const Key('broker-listing-delete-draft'),
      onPressed: _busy ? null : () => unawaited(_delete()),
      style: OutlinedButton.styleFrom(foregroundColor: HomiziColors.error),
      child: Text(homiziText(context, 'Delete draft')),
    );
  }
}

class _ListingSummary extends StatelessWidget {
  const _ListingSummary({required this.listing});

  final OwnerListing listing;

  @override
  Widget build(BuildContext context) {
    return HomiziMatchCard(
      title: listing.title,
      price: '${formatInr(listing.rentInr)}/mo',
      locality: listing.place,
      photoSeed: listing.id,
      chips: [
        HomiziCardChip(
          ownerChipLabel(listing.chip),
          verified: listing.chip == 'live',
        ),
      ],
      lines: [
        '${listing.interests} interests · ${listing.visitRequests} visit requests',
      ],
    );
  }
}

class _BrokerListingTabs extends StatefulWidget {
  const _BrokerListingTabs({required this.rows});

  final List<OwnerListing> rows;

  @override
  State<_BrokerListingTabs> createState() => _BrokerListingTabsState();
}

class _BrokerListingTabsState extends State<_BrokerListingTabs> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    final live = [
      for (final row in widget.rows)
        if (row.chip != 'draft' && row.chip != 'rented') row,
    ];
    final drafts = [
      for (final row in widget.rows)
        if (row.chip == 'draft') row,
    ];
    final rented = [
      for (final row in widget.rows)
        if (row.chip == 'rented') row,
    ];
    final shown = switch (_tab) {
      1 => drafts,
      2 => rented,
      _ => live,
    };
    String label(String name, int count) => count > 0 ? '$name · $count' : name;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        HandoffTabs(
          labels: [
            label('Live', live.length),
            label('Draft', drafts.length),
            label('Rented', rented.length),
          ],
          index: _tab,
          onChanged: (index) => setState(() => _tab = index),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Text(
            homiziText(context, 'Nothing in this tab yet.'),
            style: handoffLabel,
          )
        else
          HandoffRowGroup(
            children: [
              for (var i = 0; i < shown.length; i++)
                HandoffRow(
                  rowKey: Key('broker-listing-card-${shown[i].id}'),
                  title: shown[i].title,
                  subtitle: [
                    if (shown[i].place.trim().isNotEmpty &&
                        shown[i].place.trim() != ',')
                      shown[i].place.trim(),
                    '${shown[i].views} views',
                  ].join(' · '),
                  divider: i != shown.length - 1,
                  trailing: HandoffPill(
                    label: ownerChipLabel(shown[i].chip),
                    tone: shown[i].chip == 'live'
                        ? HandoffTone.success
                        : HandoffTone.caution,
                  ),
                  onTap: () =>
                      context.push(RoutePaths.brokerListing(shown[i].id)),
                ),
            ],
          ),
        const SizedBox(height: 12),
        const HandoffBanner(
          text:
              'List only homes whose owner has allowed you to. Keep their written permission; HOMIZI may ask to see it.',
          tone: HandoffTone.success,
          icon: Icons.verified_user_outlined,
        ),
      ],
    );
  }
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
            Text(homiziText(context, text), textAlign: TextAlign.center),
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
