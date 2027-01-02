import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_broker.dart';
import 'package:homizi/ui/design/hz_batch10.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';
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
    this.rawStatus = '',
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

  /// The lead's database status (`new`, `visit_booked`, `closed`, …).
  final String rawStatus;

  bool get closed => rawStatus == 'closed';

  bool get booked => rawStatus == 'visit_booked';

  _VisitRow withStatus(String next, {String? raw}) => _VisitRow(
    id: id,
    seeker: seeker,
    place: place,
    detail: detail,
    status: next,
    leadId: leadId,
    personUserId: personUserId,
    propertyId: propertyId,
    rawStatus: raw ?? rawStatus,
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
  rawStatus: lead.status,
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
  var _tab = 0;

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
    final empty = !_loading && _error == null && _leads.isEmpty;
    final today = DateUtils.dateOnly(DateTime.now());
    bool past(_VisitRow row) {
      final at = _extras[row.leadId]?.visitAt;
      return row.closed ||
          (at != null && DateUtils.dateOnly(at.toLocal()).isBefore(today));
    }

    final upcoming = [
      for (final row in _leads)
        if (!past(row)) row,
    ];
    upcoming.sort((a, b) {
      final left = _extras[a.leadId]?.visitAt;
      final right = _extras[b.leadId]?.visitAt;
      if (left == null || right == null) {
        return left == null ? (right == null ? 0 : 1) : -1;
      }
      return left.compareTo(right);
    });
    final done = [
      for (final row in _leads)
        if (past(row)) row,
    ];
    final shown = _tab == 1 ? done : upcoming;
    _VisitRow? next;
    for (final row in upcoming) {
      if (_extras[row.leadId]?.visitAt != null) {
        next = row;
        break;
      }
    }
    return Scaffold(
      key: const Key('broker-visits-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzBkTop(
              plain: empty ? 'Visits' : '',
              italic: empty ? '' : 'Visits',
              sub: empty ? '' : 'Home tours with seekers',
              onBack: () => HomiziBackButton.leave(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 110),
                children: [
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Center(child: HomiziLoader(size: 28)),
                    ),
                  if (_error != null) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                      child: HzEmptyLine(
                        _error!,
                        key: const Key('broker-visit-note'),
                        art: 'visit_yes',
                        title: 'Visits did not load',
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: HzCta(
                        label: 'Try again',
                        onPressed: () => unawaited(_load()),
                      ),
                    ),
                  ] else if (empty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: HzEmptyPage(
                        key: const Key('broker-visits-empty'),
                        art: 'visit_yes',
                        badge: 'Visits show here',
                        title: 'No visits',
                        italic: 'scheduled',
                        body:
                            'Visits tenants book for your listings show up here with the time and address.',
                        steps: const [
                          ('visit_common', 'Set times', "When you're free"),
                          ('scene_chat', 'Tenant books', 'You confirm'),
                          (
                            'scene_verified',
                            'Show the home',
                            'Verified tenants',
                          ),
                        ],
                        cta: 'Back to desk',
                        ctaKey: const Key('broker-visits-desk'),
                        onCta: () => context.go(RoutePaths.home),
                        footnote: "You'll get a reminder before each visit",
                      ),
                    )
                  else if (!_loading) ...[
                    if (next case final row?)
                      _NextVisitHero(
                        row: row,
                        at: _extras[row.leadId]!.visitAt!,
                      ),
                    HzBkSeg(
                      keyPrefix: 'broker-visits-tab',
                      labels: const ['Upcoming', 'Past'],
                      counts: [upcoming.length, done.length],
                      selected: _tab,
                      onSelected: (index) => setState(() => _tab = index),
                    ),
                    const SizedBox(height: 16),
                    for (final row in shown)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: _VisitTicketRow(
                          row: row,
                          extra: _extras[row.leadId],
                          past: past(row),
                          onTap: () =>
                              context.push(RoutePaths.brokerVisit(row.id)),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The orange card with the next visit's day, time and who comes.
class _NextVisitHero extends StatelessWidget {
  const _NextVisitHero({required this.row, required this.at});

  final _VisitRow row;
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final home = row.detail.trim();
    return HzBkHero(
      heroKey: const Key('broker-visits-next'),
      big: hzBkDay(at),
      title: 'Next visit · ${hzBkTime(at)}',
      line: home.isEmpty ? row.seeker : '${row.seeker} at the $home.',
      art: 'visit_yes',
    );
  }
}

/// `.vc`: a visit ticket with the date block, the home, the time, the
/// seeker and the visit's status.
class _VisitTicketRow extends StatelessWidget {
  const _VisitTicketRow({
    required this.row,
    required this.past,
    required this.onTap,
    this.extra,
  });

  final _VisitRow row;
  final HostLeadExtra? extra;
  final bool past;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final at = extra?.visitAt;
    final (label, tone) = _visitPill(row, extra, past: past);
    final dark = tone == 'ok';
    final line = [
      if (at != null) hzBkTime(at),
      'with ${row.seeker}',
    ].join(' · ');
    final first = row.seeker.trim().split(' ').first;
    return GestureDetector(
      key: Key('broker-visit-card-${row.id}'),
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: dark ? Hz.ink : const Color(0xFFFFF1EB),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(18),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    at == null ? '–' : '${at.toLocal().day}',
                    style: Hz.display.copyWith(
                      fontSize: 22,
                      height: 1,
                      color: dark ? Colors.white : const Color(0xFFB3330F),
                    ),
                  ),
                  if (at != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      hzBkMonth(at).toUpperCase(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: dark ? Colors.white : const Color(0xFFB3330F),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const _DashLine(),
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(20),
                  ),
                  border: Border.all(
                    color: const Color(0xFFF0E2D8),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(context, row.detail),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Hz.display.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            homiziText(context, line),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Hz.muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              HzBkFace(
                                name: row.seeker,
                                photo: extra?.photoUrl ?? '',
                                size: 24,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  homiziText(context, first),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Hz.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              HzBkPill(label, tone: tone),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const HzArt('home_flat', size: 42),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The ticket's dashed tear line between the date and the visit.
class _DashLine extends StatelessWidget {
  const _DashLine();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 2,
      child: CustomPaint(painter: _DashPainter()),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFF2B79F)
      ..strokeWidth = size.width;
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawLine(
        Offset(size.width / 2, y),
        Offset(size.width / 2, y + 4),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => false;
}

/// "Confirmed", "Asked", "Done" or the lead's own status, with its tone.
(String, String) _visitPill(
  _VisitRow row,
  HostLeadExtra? extra, {
  required bool past,
}) {
  final visit = extra?.visitStatus ?? '';
  if (row.closed) {
    return ('Closed', 'grey');
  }
  if (past) {
    return ('Done', 'grey');
  }
  if (visit == 'accepted' || row.booked) {
    return ('Confirmed', 'ok');
  }
  if (visit == 'requested' ||
      visit == 'rescheduled' ||
      row.rawStatus == 'new') {
    return ('Asked', 'amber');
  }
  return (row.status, 'grey');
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
          _row = row.withStatus(
            ownerLeadStatusLabel(updated.status),
            raw: updated.status,
          );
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
          _row = row.withStatus(
            ownerLeadStatusLabel('visit_booked'),
            raw: 'visit_booked',
          );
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
    void chat() => unawaited(
      openProfileChat(
        context,
        ref,
        otherUserId: row.personUserId,
        name: row.seeker,
        listingId: row.propertyId,
        listingTitle: row.detail,
        offerVisits: true,
      ),
    );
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
          status: _visitPill(row, _extra, past: false).$1,
          personUserId: row.personUserId,
          photo: _extra?.photoUrl ?? '',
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
              if (!row.booked)
                HzBrokerAction(
                  tapKey: const Key('broker-visit-confirm'),
                  art: 'visit_yes',
                  title: 'Confirm visit',
                  line: 'Accept the visit request',
                  onTap: _busy ? null : () => unawaited(_confirm()),
                ),
              if (row.personUserId.isNotEmpty) ...[
                HzBrokerAction(
                  tapKey: const Key('broker-visit-reschedule'),
                  art: 'visit_common',
                  title: 'Reschedule',
                  line: 'Offer a new slot',
                  onTap: chat,
                ),
                HzBrokerAction(
                  tapKey: const Key('broker-visit-chat'),
                  art: 'scene_chat',
                  title: first.isEmpty ? 'Open chat' : 'Message $first',
                  line: 'Chat stays in HOMIZI',
                  onTap: chat,
                ),
              ],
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
class _VisitSummary extends ConsumerWidget {
  const _VisitSummary({
    required this.seeker,
    required this.place,
    required this.detail,
    required this.status,
    this.personUserId = '',
    this.photo = '',
    this.visitAt,
  });

  final String seeker;
  final String place;
  final String detail;
  final String status;
  final String personUserId;
  final String photo;

  /// The asked-for time (`host_lead_extras`). Null hides it.
  final DateTime? visitAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = personUserId.trim().isEmpty
        ? null
        : ref.watch(seekerHostFitProvider(personUserId)).asData?.value;
    final score = fit?.result.score;
    final cleanPlace = place.trim() == ',' ? '' : place.trim();
    final at = visitAt;
    final big = at == null ? detail : hzBkDay(at);
    final small = at == null ? cleanPlace : hzBkTime(at);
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
                        homiziText(context, big),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.display.copyWith(
                          fontSize: 24,
                          height: 1.1,
                          color: Colors.white,
                        ),
                      ),
                      if (small.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          homiziText(context, small),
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
                HzBkFace(name: seeker, photo: photo, size: 44, border: 2),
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
                        score == null
                            ? homiziText(context, 'Asked to visit on HOMIZI')
                            : homiziText(context, '$score% fit'),
                        key: score == null
                            ? null
                            : const Key('broker-visit-fit'),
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
