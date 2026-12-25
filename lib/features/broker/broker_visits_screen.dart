import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch10.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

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
  Map<String, HostLeadExtra> _extras = const {};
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
      final client = supabaseClientOrNull();
      if (client != null && rows.isNotEmpty && !demoModeOn(ref)) {
        final extras = await loadHostLeadExtras(client, [
          for (final row in rows) row.leadId,
        ]);
        if (mounted && extras.isNotEmpty) {
          setState(() => _extras = extras);
        }
      }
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
                visitAt: _extras[row.leadId]?.visitAt,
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
  HostLeadExtra? _extra;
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
      final client = supabaseClientOrNull();
      final leadId = found?.leadId;
      if (leadId != null && client != null && !demoModeOn(ref)) {
        final extra = (await loadHostLeadExtras(client, [leadId]))[leadId];
        if (mounted && extra != null) {
          setState(() => _extra = extra);
        }
      }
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
        body: SafeArea(child: ProfileSkeleton()),
      );
    }
    final row = _row;
    if (row == null) {
      return HzBrokerDetail(
        screenKey: const Key('broker-visit-screen'),
        header: HzBrokerTop(
          plain: '',
          italic: 'Visit',
          onBack: () => HomiziBackButton.leave(context),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: HzEmptyLine(
              _error ?? 'This visit is not on your desk.',
              art: 'visit_no',
            ),
          ),
        ],
      );
    }
    final first = row.seeker.trim().split(' ').first;
    return HzBrokerDetail(
      screenKey: const Key('broker-visit-screen'),
      header: HzBrokerTop(
        plain: 'Visit with',
        italic: row.seeker,
        sub: row.detail,
        onBack: () => HomiziBackButton.leave(context),
      ),
      children: [
        _VisitSummary(
          seeker: row.seeker,
          place: row.place,
          detail: row.detail,
          status: row.status,
          visitAt: _extra?.visitAt,
        ),
        HzBrokerHead('At the home', note: _locality(row.place)),
        const HzBrokerNote(
          art: 'broker_individual',
          title: 'You show this home',
          line: 'The street address is shared only for this visit.',
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              homiziText(context, _error!),
              style: const TextStyle(fontSize: 13, color: Hz.danger),
            ),
          ),
        const HzBrokerHead('Manage'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            children: [
              HzBrokerAction(
                tapKey: const Key('broker-visit-confirm'),
                art: 'visit_yes',
                title: 'Confirm visit',
                line: 'Accept the visit request',
                onTap: _busy ? null : () => unawaited(_confirm()),
              ),
              if (row.personUserId.isNotEmpty)
                HzBrokerAction(
                  tapKey: const Key('broker-visit-chat'),
                  art: 'scene_chat',
                  title: first.isEmpty ? 'Open chat' : 'Message $first',
                  line: 'Agree a time · chat stays in HOMIZI',
                  onTap: () => unawaited(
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
              if (row.propertyId.isNotEmpty)
                HzBrokerAction(
                  art: 'bhk_2',
                  title: 'See the home',
                  line: row.detail,
                  onTap: () =>
                      context.push(RoutePaths.brokerListing(row.propertyId)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Kharadi, Pune" → "Kharadi".
String _locality(String place) {
  final first = place.split(',').first.trim();
  return first;
}

/// `.tk`: the orange visit ticket with its status, the home, a dashed cut
/// and the seeker.
class _VisitSummary extends StatelessWidget {
  const _VisitSummary({
    required this.seeker,
    required this.place,
    required this.detail,
    required this.status,
    this.visitAt,
  });

  final String seeker;
  final String place;
  final String detail;
  final String status;

  /// The asked-for time (`host_lead_extras`). Null hides it.
  final DateTime? visitAt;

  @override
  Widget build(BuildContext context) {
    final cleanPlace = place.trim() == ',' ? '' : place.trim();
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      decoration: hzBrokerHot(radius: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: const Color(0x2EFFFFFF),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: Color(0xFF8BE0A4),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              homiziText(context, status).toUpperCase(),
                              key: const Key('broker-visit-status'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        homiziText(context, detail),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.display.copyWith(
                          fontSize: 24,
                          height: 1.1,
                          color: Colors.white,
                        ),
                      ),
                      if (cleanPlace.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          homiziText(context, cleanPlace),
                          style: Hz.display.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0,
                            color: const Color(0xF2FFFFFF),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const HzArt('visit_yes', size: 80),
              ],
            ),
          ),
          const _TicketCut(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Row(
              children: [
                HzBrokerFace(name: seeker, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, seeker),
                        style: Hz.display.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        visitAt == null
                            ? homiziText(context, 'Asked to visit on HOMIZI')
                            : homiziText(
                                context,
                                'Asked for ${leadVisitTimeLabel(visitAt!)}',
                              ),
                        key: visitAt == null
                            ? null
                            : const Key('broker-visit-time'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xD9FFFFFF),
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
    );
  }
}

/// The ticket's dashed tear line with a white notch at each side.
class _TicketCut extends StatelessWidget {
  const _TicketCut();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: LayoutBuilder(
              builder: (context, box) {
                final count = (box.maxWidth / 10).floor();
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < count; i++)
                      Container(
                        width: 5,
                        height: 2,
                        color: const Color(0x66FFFFFF),
                      ),
                  ],
                );
              },
            ),
          ),
          const Positioned(left: -11, child: _Notch()),
          const Positioned(right: -11, child: _Notch()),
        ],
      ),
    );
  }
}

class _Notch extends StatelessWidget {
  const _Notch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
    );
  }
}
