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
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';

class BrokerListingsScreen extends ConsumerWidget {
  const BrokerListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final count = listings.asData?.value.length;
    return Scaffold(
      key: const Key('broker-listings-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The broker's Listings tab: no Back arrow.
            HzTitleBar(
              plain: 'My',
              italic: 'listings',
              subtitle: count == null
                  ? ''
                  : count == 1
                  ? '1 home'
                  : '$count homes',
              onBack: null,
              trailing: HzIconButton(
                buttonKey: const Key('broker-new-listing'),
                icon: Icons.add,
                label: 'Add a listing',
                onPressed: () =>
                    context.push('${RoutePaths.postOwner}?broker=1'),
              ),
            ),
            Expanded(
              child: listings.when(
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
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                      children: [
                        HzEmptyPage(
                          key: const Key('broker-listings-empty'),
                          art: 'home_flat',
                          badge: 'Seekers searching now',
                          title: 'No listings',
                          italic: 'yet',
                          body:
                              'Homes you list for owners show up here. A draft stays private until you publish.',
                          steps: const [
                            ('step_rules', 'Add details', 'Rent, rooms, rules'),
                            ('step_photo', 'Add photos', 'At least 5'),
                            ('scene_verified', 'Go live', 'Meet tenants'),
                          ],
                          cta: 'New listing',
                          onCta: () =>
                              context.push('${RoutePaths.postOwner}?broker=1'),
                          footnote: 'Only homes whose owner allowed you',
                        ),
                      ],
                    );
                  }
                  return _BrokerListingTabs(rows: rows);
                },
              ),
            ),
          ],
        ),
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
            HzCta(
              buttonKey: const Key('broker-listing-edit'),
              label: 'Edit listing',
              onPressed: () =>
                  context.push('${RoutePaths.listingEditor}?id=${current.id}'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: HzCardButton(
                    buttonKey: const Key('broker-listing-leads'),
                    label: 'Leads',
                    onPressed: () => context.push(RoutePaths.brokerLeads),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: HzCardButton(
                    buttonKey: const Key('broker-listing-visits'),
                    label: 'Visits',
                    onPressed: () => context.push(RoutePaths.brokerVisits),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: HzCardButton(
                    buttonKey: const Key('broker-listing-stats'),
                    label: 'Stats',
                    onPressed: () =>
                        context.push(RoutePaths.listingStats(current.id)),
                  ),
                ),
              ],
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      children: [
        HzSegments(
          keyPrefix: 'broker-listings-tab',
          labels: const ['Live', 'Draft', 'Rented'],
          counts: [live.length, drafts.length, rented.length],
          selected: _tab,
          onSelected: (index) => setState(() => _tab = index),
        ),
        const SizedBox(height: 14),
        if (shown.isEmpty)
          const HzEmptyLine('Nothing in this tab yet.', art: 'home_flat')
        else
          for (final row in shown)
            BrokerTapCard(
              cardKey: Key('broker-listing-card-${row.id}'),
              onTap: () => context.push(RoutePaths.brokerListing(row.id)),
              child: Row(
                children: [
                  const HzArt('home_flat', size: 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Hz.display.copyWith(
                            fontSize: 15,
                            letterSpacing: 0,
                          ),
                        ),
                        Text(
                          [
                            formatInr(row.rentInr),
                            if (row.place.trim().isNotEmpty &&
                                row.place.trim() != ',')
                              row.place.trim(),
                            '${row.views} views',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Hz.muted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        HzStatusPill(
                          label: ownerChipLabel(row.chip),
                          tone: row.chip == 'live'
                              ? 'live'
                              : row.chip == 'draft'
                              ? 'wait'
                              : 'off',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 4),
        const HzNote(
          'List only homes whose owner has allowed you to. Keep their written permission; HOMIZI may ask to see it.',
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
            HzEmptyLine(text, art: 'home_flat'),
            const SizedBox(height: 16),
            HzCta(label: action, onPressed: onAction),
          ],
        ),
      ),
    );
  }
}
