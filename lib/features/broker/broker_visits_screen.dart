import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';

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
    return BrokerPage(
      screenKey: const Key('broker-visits-screen'),
      title: 'Your visits',
      children: [
        if (_loading) const LinearProgressIndicator(color: Hz.accent),
        if (_error != null) ...[
          HzEmptyLine(
            _error!,
            key: const Key('broker-visit-note'),
            art: 'visit_yes',
            title: 'Visits did not load',
          ),
          const SizedBox(height: 12),
          HzCta(label: 'Try again', onPressed: () => unawaited(_load())),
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
            HzEmptyPage(
              key: const Key('broker-visits-empty'),
              art: 'visit_yes',
              badge: 'Requests show here',
              title: 'No visits',
              italic: 'yet',
              body:
                  'Seekers ask for a visit from the chat. Confirm a time here or agree one in the chat.',
              steps: const [
                ('scene_chat', 'Seeker asks', 'From the chat'),
                ('visit_yes', 'Confirm a time', 'Here or in chat'),
                ('scene_verified', 'Meet them', 'Verified seekers'),
              ],
              cta: 'Open leads',
              onCta: () => context.push(RoutePaths.brokerLeads),
            ),
        ],
        const SizedBox(height: 14),
        const HzNote(
          'The street address stays hidden until the visit is accepted.',
          art: 'visit_yes',
        ),
      ],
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
        backgroundColor: Colors.white,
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
        HzCta(
          buttonKey: const Key('broker-visit-confirm'),
          label: 'Confirm visit',
          onPressed: () {
            if (!_busy) {
              unawaited(_confirm());
            }
          },
        ),
        const SizedBox(height: 10),
        if (row.personUserId.isNotEmpty)
          HzCardButton(
            buttonKey: const Key('broker-visit-chat'),
            label: 'Open chat',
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HzArt('visit_yes', size: 52),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                homiziText(context, seeker),
                style: Hz.display.copyWith(fontSize: 16, letterSpacing: 0),
              ),
              Text(
                homiziText(context, place),
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
              Text(
                homiziText(context, detail),
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(context, status),
                key: const Key('broker-visit-status'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Hz.accent,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
