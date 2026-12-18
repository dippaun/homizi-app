import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';

/// What needs the host today, from their listings and leads in the database.
class HostToday {
  const HostToday({
    required this.waiting,
    required this.visits,
    required this.expiring,
    required this.live,
    required this.followUps,
  });

  /// Leads still 'new': tenants waiting for a first reply.
  final int waiting;

  /// Leads at 'visit_booked': visits to confirm or attend.
  final int visits;

  /// Live listings that expire within five days.
  final int expiring;
  final int live;

  /// Open leads, newest waiting first (brokers see these as follow-ups).
  final List<(OwnerLead, OwnerListing)> followUps;
}

HostToday hostTodayFrom(
  List<OwnerListing> listings,
  Map<String, List<OwnerLead>> leadsByListing,
  DateTime now,
) {
  var waiting = 0;
  var visits = 0;
  final open = <(OwnerLead, OwnerListing)>[];
  for (final listing in listings) {
    for (final lead in leadsByListing[listing.id] ?? const <OwnerLead>[]) {
      if (lead.status == 'new') {
        waiting++;
      }
      if (lead.status == 'visit_booked') {
        visits++;
      }
      if (lead.status != 'closed' && lead.status != 'rented') {
        open.add((lead, listing));
      }
    }
  }
  int rank(String status) => ownerLeadStages.indexOf(status);
  open.sort((a, b) {
    final byStage = rank(a.$1.status).compareTo(rank(b.$1.status));
    return byStage != 0 ? byStage : a.$1.createdAt.compareTo(b.$1.createdAt);
  });
  final live = listings.where((l) => l.status == 'published').toList();
  final soon = now.add(const Duration(days: 5));
  return HostToday(
    waiting: waiting,
    visits: visits,
    expiring: live
        .where(
          (l) => l.publishedUntil != null && l.publishedUntil!.isBefore(soon),
        )
        .length,
    live: live.length,
    followUps: open,
  );
}

final hostTodayProvider = FutureProvider.autoDispose<HostToday>((ref) async {
  final listings = await ref.watch(ownerListingsProvider.future);
  final gateway = ref.watch(ownerGatewayProvider);
  final shown = listings.take(12).toList();
  final leads = await Future.wait([
    for (final listing in shown)
      gateway
          .leads(listing.id)
          .catchError(
            (Object _) => const <OwnerLead>[],
            test: (error) => error is OwnerFailure,
          ),
  ]);
  return hostTodayFrom(shown, {
    for (var i = 0; i < shown.length; i++) shown[i].id: leads[i],
  }, DateTime.now());
});

/// Top of the owner, PG owner and broker home: today's jobs, each a tap
/// away. Brokers also get their follow-up list.
class HostTodayCard extends ConsumerWidget {
  const HostTodayCard({required this.broker, required this.pg, super.key});

  final bool broker;
  final bool pg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(hostTodayProvider).value;
    if (today == null) {
      return const SizedBox.shrink();
    }
    final title = broker
        ? 'Follow-ups today'
        : pg
        ? 'Today at your PG'
        : 'Today';
    final manage = broker
        ? RoutePaths.brokerListings
        : pg
        ? RoutePaths.postPg
        : RoutePaths.ownerDashboard;
    final leadsPath = broker
        ? RoutePaths.brokerLeads
        : pg
        ? RoutePaths.pgEnquiries
        : RoutePaths.hostLeads;
    final visitsPath = broker ? RoutePaths.brokerVisits : RoutePaths.hostVisits;
    // Each job opens the screen where it is done.
    final tasks = <(IconData, String, int, String)>[
      (
        Icons.mark_chat_unread_outlined,
        pg ? 'enquiries waiting for a reply' : 'tenants waiting for a reply',
        today.waiting,
        leadsPath,
      ),
      (
        Icons.event_available_outlined,
        'visits booked',
        today.visits,
        visitsPath,
      ),
      (
        Icons.timer_outlined,
        'listings expire within 5 days',
        today.expiring,
        manage,
      ),
    ];
    final todo = tasks.where((task) => task.$3 > 0).toList();
    return Padding(
      key: const Key('host-today'),
      padding: const EdgeInsets.only(bottom: 14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: HomiziColors.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                homiziText(context, title),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: HomiziColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              if (todo.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    homiziText(
                      context,
                      today.live == 0
                          ? 'Post a listing to start getting tenants.'
                          : 'All caught up. New leads show here.',
                    ),
                    style: const TextStyle(color: HomiziColors.muted),
                  ),
                ),
              for (final task in todo)
                InkWell(
                  key: Key('host-today-${task.$2.split(' ').first}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => context.push(task.$4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Icon(task.$1, color: HomiziColors.primary, size: 22),
                        const SizedBox(width: 12),
                        Text(
                          '${task.$3}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: HomiziColors.ink,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            homiziText(context, task.$2),
                            style: const TextStyle(color: HomiziColors.ink),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: HomiziColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              if (broker && today.followUps.isNotEmpty) ...[
                const Divider(height: 18),
                for (final (lead, listing) in today.followUps.take(5))
                  Padding(
                    key: Key('host-today-lead-${lead.id}'),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                lead.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: HomiziColors.ink,
                                ),
                              ),
                              Text(
                                listing.place,
                                style: const TextStyle(
                                  color: HomiziColors.muted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: HomiziColors.field,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            child: Text(
                              homiziText(
                                context,
                                ownerLeadStatusLabel(lead.status),
                              ),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: HomiziColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
