import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/ui/kit/kit.dart';

class _VisitRow {
  const _VisitRow({
    required this.id,
    required this.seeker,
    required this.place,
    required this.detail,
    required this.status,
    required this.leadId,
    required this.personUserId,
    required this.propertyId,
  });

  final String id;
  final String seeker;
  final String place;
  final String detail;
  final String status;
  final String leadId;

  /// The seeker's account, for the chat and the visit lookup.
  final String personUserId;
  final String propertyId;

  _VisitRow withStatus(String next) => _VisitRow(
    id: id,
    seeker: seeker,
    place: place,
    detail: detail,
    status: next,
    leadId: leadId,
    personUserId: personUserId,
    propertyId: propertyId,
  );
}

_VisitRow _rowFor(OwnerLead lead, OwnerListing listing) => _VisitRow(
  id: lead.id,
  seeker: lead.nameLabel,
  place: listing.place,
  detail: listing.title,
  status: ownerLeadStatusLabel(lead.status),
  leadId: lead.id,
  personUserId: lead.personUserId,
  propertyId: lead.propertyId.isEmpty ? listing.id : lead.propertyId,
);

/// The seeker's open visit request on this home, from `visit_requests`
/// (readable by match participants). Null when there is none.
Future<({String id, String status})?> _openVisit(_VisitRow row) async {
  final client = supabaseClientOrNull();
  if (client == null || row.personUserId.isEmpty) {
    return null;
  }
  final rows = await client
      .from('visit_requests')
      .select('id, status')
      .eq('property_id', row.propertyId)
      .eq('requester_id', row.personUserId)
      .inFilter('status', const ['requested', 'rescheduled'])
      .order('created_at', ascending: false)
      .limit(1);
  if (rows.isEmpty) {
    return null;
  }
  final first = Map<String, dynamic>.from(rows.first);
  return (id: '${first['id']}', status: '${first['status']}');
}

class BrokerVisitsScreen extends ConsumerStatefulWidget {
  const BrokerVisitsScreen({super.key});

  @override
  ConsumerState<BrokerVisitsScreen> createState() => _BrokerVisitsScreenState();
}

class _BrokerVisitsScreenState extends ConsumerState<BrokerVisitsScreen> {
  List<_VisitRow> _leads = const [];
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final gateway = ref.read(ownerGatewayProvider);
      final listings = await gateway.myListings();
      final rows = <_VisitRow>[];
      for (final listing in listings) {
        final leads = await gateway.leads(listing.id);
        for (final lead in leads) {
          if (lead.kind == 'visit') {
            rows.add(_rowFor(lead, listing));
          }
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _leads = rows;
        _loading = false;
      });
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return HandoffScaffold(
      scaffoldKey: const Key('broker-visits-screen'),
      bar: HandoffBar(title: 'Visits', onBack: () => handoffLeave(context)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          Text(
            homiziText(
              context,
              'Seekers ask for a visit from the chat. Confirm a time here or agree one in the chat; the street address stays hidden until the visit is accepted.',
            ),
            style: handoffLabel.copyWith(fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 20),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) ...[
            Text(
              homiziText(context, _error!),
              key: const Key('broker-visit-note'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => unawaited(_load()),
              child: Text(homiziText(context, 'Try again')),
            ),
          ] else ...[
            for (final row in _leads)
              BrokerTapCard(
                cardKey: Key('broker-visit-card-${row.id}'),
                onTap: () => context.push(RoutePaths.brokerVisit(row.id)),
                child: _VisitSummary(
                  seeker: row.seeker,
                  place: row.place,
                  detail: row.detail,
                  status: row.status,
                ),
              ),
            if (!_loading && _leads.isEmpty)
              Text(
                homiziText(context, 'No visit requested yet.'),
                key: const Key('broker-visits-empty'),
              ),
          ],
        ],
      ),
    );
  }
}

class BrokerVisitScreen extends ConsumerStatefulWidget {
  const BrokerVisitScreen({required this.visitId, super.key});

  final String visitId;

  @override
  ConsumerState<BrokerVisitScreen> createState() => _BrokerVisitScreenState();
}

class _BrokerVisitScreenState extends ConsumerState<BrokerVisitScreen> {
  _VisitRow? _row;
  var _loading = true;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final gateway = ref.read(ownerGatewayProvider);
      final listings = await gateway.myListings();
      _VisitRow? found;
      for (final listing in listings) {
        final leads = await gateway.leads(listing.id);
        for (final lead in leads) {
          if (lead.id == widget.visitId && lead.kind == 'visit') {
            found = _rowFor(lead, listing);
            break;
          }
        }
        if (found != null) {
          break;
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _row = found;
        _loading = false;
        _error = found == null ? 'This visit is not on your desk.' : null;
      });
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  /// Accepts the seeker's visit request with the same call the chat uses
  /// (`respond_visit`), then shows the confirmation.
  Future<void> _confirm() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Visit booked',
        detail: 'A time is saved. The street address stays hidden.',
      );
      return;
    }
    final row = _row;
    if (row == null) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (supabaseClientOrNull() == null) {
        // On-device demo desk: no visit table, so the lead moves on.
        final updated = await ref
            .read(ownerGatewayProvider)
            .setLeadStatus(row.leadId, 'visit_booked');
        if (!mounted) {
          return;
        }
        setState(() {
          _busy = false;
          _row = row.withStatus(ownerLeadStatusLabel(updated.status));
        });
      } else {
        final visit = await _openVisit(row);
        if (!mounted) {
          return;
        }
        if (visit == null) {
          setState(() {
            _busy = false;
            _error =
                'There is no open visit request from ${row.seeker}. Open the chat to agree a time.';
          });
          return;
        }
        if (visit.status == 'rescheduled') {
          setState(() {
            _busy = false;
            _error =
                'You offered new times. ${row.seeker} picks one in the chat.';
          });
          return;
        }
        await ref
            .read(threadGatewayProvider)
            .respondVisit(visit.id, 'accepted');
        if (!mounted) {
          return;
        }
        setState(() {
          _busy = false;
          _row = row.withStatus(ownerLeadStatusLabel('visit_booked'));
        });
      }
    } on OwnerFailure catch (error) {
      _fail(error.message);
      return;
    } on ThreadFailure catch (error) {
      _fail(error.message);
      return;
    } on Object {
      _fail('The visit was not confirmed. Check the connection and try again.');
      return;
    }
    if (!mounted) {
      return;
    }
    openDemoSuccess(
      context,
      title: 'Visit confirmed',
      detail:
          '${row.seeker} can see the visit in the chat. The street address is shared only for this visit.',
    );
  }

  void _fail(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        key: Key('broker-visit-screen'),
        backgroundColor: HomiziColors.soft,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final row = _row;
    if (row == null) {
      return BrokerPage(
        screenKey: const Key('broker-visit-screen'),
        title: 'Visit',
        children: [
          Text(
            homiziText(context, _error ?? 'This visit is not on your desk.'),
          ),
        ],
      );
    }
    return BrokerPage(
      screenKey: const Key('broker-visit-screen'),
      title: 'Visit',
      children: [
        _VisitSummary(
          seeker: row.seeker,
          place: row.place,
          detail: row.detail,
          status: row.status,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(homiziText(context, _error!)),
        ],
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('broker-visit-confirm'),
          onPressed: _busy ? null : () => unawaited(_confirm()),
          child: Text(homiziText(context, 'Confirm visit')),
        ),
        const SizedBox(height: 8),
        if (row.personUserId.isNotEmpty)
          OutlinedButton(
            key: const Key('broker-visit-chat'),
            onPressed: () => unawaited(
              openProfileChat(
                context,
                ref,
                otherUserId: row.personUserId,
                name: row.seeker,
                listingId: row.propertyId,
                listingTitle: row.detail,
                offerVisits: true,
              ),
            ),
            child: Text(homiziText(context, 'Open chat')),
          ),
      ],
    );
  }
}

class _VisitSummary extends StatelessWidget {
  const _VisitSummary({
    required this.seeker,
    required this.place,
    required this.detail,
    required this.status,
  });

  final String seeker;
  final String place;
  final String detail;
  final String status;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, seeker),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(homiziText(context, place)),
        const SizedBox(height: 4),
        Text(homiziText(context, detail)),
        const SizedBox(height: 4),
        Text(
          homiziText(context, status),
          key: const Key('broker-visit-status'),
        ),
      ],
    );
  }
}
