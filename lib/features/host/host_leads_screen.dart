import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

class HostLeadRow {
  const HostLeadRow({required this.lead, required this.place});

  final OwnerLead lead;
  final String place;
}

Future<List<HostLeadRow>> loadHostLeadRows(OwnerGateway gateway) async {
  final listings = await gateway.myListings();
  final rows = <HostLeadRow>[];
  for (final listing in listings) {
    final leads = await gateway.leads(listing.id);
    for (final lead in leads) {
      rows.add(HostLeadRow(lead: lead, place: listing.title));
    }
  }
  rows.sort((a, b) => b.lead.createdAt.compareTo(a.lead.createdAt));
  return rows;
}

/// Every interest and visit request across the host's homes.
class HostLeadsScreen extends ConsumerStatefulWidget {
  const HostLeadsScreen({
    super.key,
    this.title = 'Leads and visits',
    this.tabRoot = false,
  });

  final String title;

  /// Opened from the bottom bar (PG Enquiries): no Back arrow.
  final bool tabRoot;

  @override
  ConsumerState<HostLeadsScreen> createState() => _HostLeadsScreenState();
}

class _HostLeadsScreenState extends ConsumerState<HostLeadsScreen> {
  List<HostLeadRow> _rows = const [];
  var _loading = true;
  String? _error;
  String? _busyId;
  var _tab = 0;
  Map<String, HostLeadExtra> _extras = const {};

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
      final rows = await loadHostLeadRows(ref.read(ownerGatewayProvider));
      if (!mounted) {
        return;
      }
      setState(() {
        _rows = rows;
        _loading = false;
      });
      unawaited(_loadExtras(rows));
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

  /// The person's last message, visit time, photo and shown age
  /// (`host_lead_extras`). Missing on the database: the tiles stay as they
  /// were.
  Future<void> _loadExtras(List<HostLeadRow> rows) async {
    final client = supabaseClientOrNull();
    if (client == null || rows.isEmpty || demoModeOn(ref)) {
      return;
    }
    final extras = await loadHostLeadExtras(client, [
      for (final row in rows) row.lead.id,
    ]);
    if (!mounted || extras.isEmpty) {
      return;
    }
    setState(() => _extras = extras);
  }

  void _show(OwnerLead lead) {
    _rows = [
      for (final row in _rows)
        if (row.lead.id == lead.id)
          HostLeadRow(lead: lead, place: row.place)
        else
          row,
    ];
  }

  /// The new status shows at once. A save that fails puts the old one back.
  Future<void> _setStatus(OwnerLead lead, String status) async {
    if (_busyId != null || lead.status == status) {
      return;
    }
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Request sent',
        detail: 'The lead update is saved for this demo.',
      );
      return;
    }
    setState(() {
      _busyId = lead.id;
      _show(lead.copyWith(status: status));
    });
    try {
      final updated = await ref
          .read(ownerGatewayProvider)
          .setLeadStatus(lead.id, status);
      if (!mounted) {
        return;
      }
      setState(() => _show(updated));
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _show(lead));
      showHomiziToast(
        context,
        homiziText(context, error.message),
        kind: HomiziToastKind.error,
      );
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
      }
    }
  }

  /// Reply marks the lead replied and opens the chat with the tenant, so the
  /// owner can actually write back. A failed status save keeps the owner here.
  Future<void> _reply(HostLeadRow row) async {
    final lead = row.lead;
    if (demoModeOn(ref)) {
      await _setStatus(lead, 'replied');
      return;
    }
    if (lead.status != 'replied') {
      await _setStatus(lead, 'replied');
      if (!mounted) {
        return;
      }
      final saved = _rows.any(
        (r) => r.lead.id == lead.id && r.lead.status == 'replied',
      );
      if (!saved) {
        return;
      }
    }
    if (!mounted || lead.personUserId.trim().isEmpty) {
      return;
    }
    await openProfileChat(
      context,
      ref,
      otherUserId: lead.personUserId,
      name: lead.nameLabel,
      listingId: lead.propertyId,
      listingTitle: row.place,
      suggestGreeting: true,
      offerVisits: true,
    );
  }

  /// Opens the chat with the tenant without changing the lead's status.
  Future<void> _chat(HostLeadRow row) async {
    final lead = row.lead;
    if (lead.personUserId.trim().isEmpty) {
      return;
    }
    await openProfileChat(
      context,
      ref,
      otherUserId: lead.personUserId,
      name: lead.nameLabel,
      listingId: lead.propertyId,
      listingTitle: row.place,
      suggestGreeting: true,
      offerVisits: true,
    );
  }

  /// Long press on a lead: mark it new again or close it.
  Future<void> _moreLead(HostLeadRow row) async {
    final lead = row.lead;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: Key('host-lead-${lead.id}-new'),
              leading: const Icon(Icons.mark_email_unread_outlined),
              title: Text(homiziText(sheet, 'Mark new')),
              onTap: () {
                Navigator.of(sheet).pop();
                unawaited(_setStatus(lead, 'new'));
              },
            ),
            ListTile(
              key: Key('host-lead-${lead.id}-closed'),
              leading: const Icon(Icons.close_rounded),
              title: Text(homiziText(sheet, 'Close')),
              onTap: () {
                Navigator.of(sheet).pop();
                unawaited(_setStatus(lead, 'closed'));
              },
            ),
          ],
        ),
      ),
    );
  }

  static bool _isVisit(OwnerLead lead) =>
      lead.kind == 'visit' || ownerLeadIsBooked(lead.status);

  List<HostLeadRow> _visible() {
    return [
      for (final row in _rows)
        if (row.lead.status != 'closed' &&
            (_tab == 1 ? _isVisit(row.lead) : !_isVisit(row.lead)))
          row,
    ];
  }

  (String, String) get _titleParts => switch (widget.title) {
    'Leads and visits' => ('Leads', '& visits'),
    'Enquiries' => ('Your', 'enquiries'),
    final other => (other, ''),
  };

  @override
  Widget build(BuildContext context) {
    final open = [
      for (final row in _rows)
        if (row.lead.status != 'closed') row,
    ];
    final interested = open.where((row) => !_isVisit(row.lead)).length;
    final visits = open.where((row) => _isVisit(row.lead)).length;
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final weekRows = [
      for (final row in _rows)
        if (row.lead.createdAt.isAfter(weekAgo)) row,
    ];
    final thisWeek = {for (final row in weekRows) row.lead.personUserId}.length;
    final faces = <String>[];
    for (final row in weekRows) {
      final photo = _extras[row.lead.id]?.photoUrl ?? '';
      if (photo.isNotEmpty && !faces.contains(photo) && faces.length < 4) {
        faces.add(photo);
      }
    }
    final places = {for (final row in _rows) row.place.trim()}
      ..removeWhere((place) => place.isEmpty);
    final visible = _loading ? const <HostLeadRow>[] : _visible();
    final (plain, italic) = _titleParts;
    final empty = !_loading && _error == null && _rows.isEmpty;
    return Scaffold(
      key: const Key('host-leads-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzOwnerTitle(
              plain: empty ? widget.title : plain,
              italic: empty ? '' : italic,
              eyebrow: places.length == 1 && !empty
                  ? 'For your ${places.first}'
                  : '',
              onBack: widget.tabRoot ? null : () => handoffLeave(context),
            ),
            Expanded(
              child: _loading
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : HomiziReveal(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                        children: [
                          if (_error != null) ...[
                            const SizedBox(height: 8),
                            HzEmptyLine(
                              _error!,
                              art: 'scene_chat',
                              title: 'Leads did not load',
                            ),
                            const SizedBox(height: 12),
                            HzCta(
                              label: 'Try again',
                              onPressed: () => unawaited(_load()),
                            ),
                          ] else if (empty) ...[
                            HzOwnerEmpty(
                              art: 'scene_verified',
                              badge: 'Verified tenants only',
                              title: 'No leads',
                              italic: 'yet',
                              body:
                                  'When a tenant likes your home or asks a question, it shows up here for you to reply.',
                              steps: const [
                                ('step_photo', 'Add photos', 'Get seen more'),
                                ('live_any', 'See matches', 'Invite tenants'),
                                ('scene_chat', 'Reply fast', 'Win the tenant'),
                              ],
                              cta: 'See matched tenants',
                              footnote:
                                  'No spam calls · your number stays private',
                              onCta: () =>
                                  context.push(RoutePaths.hostTopMatches),
                            ),
                          ] else ...[
                            _LeadsSummary(count: thisWeek, faces: faces),
                            const SizedBox(height: 14),
                            HzOrangeSegments(
                              keyPrefix: 'host-leads-tab',
                              white: true,
                              labels: [
                                'Interested · $interested',
                                'Visits · $visits',
                              ],
                              selected: _tab,
                              onSelected: (index) =>
                                  setState(() => _tab = index),
                            ),
                            if (visible.isEmpty) ...[
                              const SizedBox(height: 24),
                              const HzEmptyLine(
                                'Nothing here right now.',
                                art: 'visit_common',
                              ),
                            ] else
                              for (final row in visible) ...[
                                const SizedBox(height: 12),
                                _LeadTile(
                                  row: row,
                                  extra: _extras[row.lead.id],
                                  busy: _busyId == row.lead.id,
                                  onChat: () => unawaited(_chat(row)),
                                  onReply: _isVisit(row.lead)
                                      ? () =>
                                            context.push(RoutePaths.hostVisits)
                                      : () => unawaited(_reply(row)),
                                  onMore: () => unawaited(_moreLead(row)),
                                ),
                              ],
                            const SizedBox(height: 16),
                            HzDashedLink(
                              linkKey: const Key('host-leads-offer-visits'),
                              art: 'visit_common',
                              title: 'Offer visit times',
                              subtitle: 'Pick slots once, every lead can book',
                              onTap: () => context.push(RoutePaths.hostVisits),
                            ),
                          ],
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

/// "4 people want your home this week", their faces and the door.
class _LeadsSummary extends StatelessWidget {
  const _LeadsSummary({required this.count, required this.faces});

  final int count;
  final List<String> faces;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$count',
                style: Hz.display.copyWith(fontSize: 30, color: Hz.accent),
              ),
              Text(
                homiziText(
                  context,
                  count == 1
                      ? 'person wants your home this week'
                      : 'people want your home this week',
                ),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Hz.muted,
                ),
              ),
              if (faces.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 32,
                  width: 32.0 + (faces.length - 1) * 22,
                  child: Stack(
                    children: [
                      for (var i = 0; i < faces.length; i++)
                        Positioned(
                          left: i * 22.0,
                          child: HzPhoto(
                            photo: faces[i],
                            name: '',
                            size: 32,
                            border: 2,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const HzArt('visit_yes', size: 110),
      ],
    );
  }
}

/// "20 min", "2h", "3d" since [at].
String _ago(DateTime at) {
  final gap = DateTime.now().difference(at);
  if (gap.inMinutes < 60) {
    return '${gap.inMinutes.clamp(1, 59)} min';
  }
  if (gap.inHours < 24) {
    return '${gap.inHours}h';
  }
  return '${gap.inDays}d';
}

class _LeadTile extends StatelessWidget {
  const _LeadTile({
    required this.row,
    required this.busy,
    required this.onChat,
    required this.onReply,
    required this.onMore,
    this.extra,
  });

  final HostLeadRow row;

  /// Last message, visit time, photo and age. Null before they load.
  final HostLeadExtra? extra;
  final bool busy;
  final VoidCallback onChat;

  /// Marks the lead replied and opens the chat; on a visit, opens Visits.
  final VoidCallback onReply;

  /// Mark new or close.
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final lead = row.lead;
    final visit = lead.kind == 'visit' || ownerLeadIsBooked(lead.status);
    final good = lead.status == 'replied' || ownerLeadIsBooked(lead.status);
    final message = extra?.message ?? '';
    final line = message.isNotEmpty
        ? '“$message”'
        : extra?.visitAt != null
        ? 'Visit · ${leadVisitTimeLabel(extra!.visitAt!)}'
        : 'Wants: ${row.place}';
    final photo = extra?.photoUrl ?? '';
    return GestureDetector(
      onLongPress: busy ? null : onMore,
      child: Container(
        key: Key('host-lead-${lead.id}'),
        padding: const EdgeInsets.all(14),
        decoration: Hz.card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (photo.isNotEmpty)
                  HzPhoto(
                    photo: photo,
                    name: lead.nameLabel,
                    size: 56,
                    radius: 16,
                  )
                else
                  HzArt(visit ? 'visit_yes' : 'live_any', size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: extra?.age == null
                                  ? homiziText(context, lead.nameLabel)
                                  : '${homiziText(context, lead.nameLabel)}, ${extra!.age}',
                              style: Hz.display.copyWith(
                                fontSize: 15.5,
                                letterSpacing: 0,
                              ),
                            ),
                            TextSpan(
                              text: '  ${_ago(lead.createdAt)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Hz.muted,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        homiziText(context, line),
                        key: message.isNotEmpty
                            ? Key('host-lead-${lead.id}-message')
                            : null,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: Hz.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                HzTintPill(
                  label: ownerLeadStatusLabel(lead.status),
                  tone: good ? 'ok' : (visit ? 'info' : 'warn'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 68),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: HzLineButton(
                      buttonKey: Key('host-lead-${lead.id}-chat'),
                      label: 'Chat',
                      soft: true,
                      height: 34,
                      fontSize: 13,
                      onPressed: busy ? null : onChat,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: HzPlainCta(
                      buttonKey: Key('host-lead-${lead.id}-replied'),
                      label: visit ? 'Respond' : 'Reply',
                      height: 34,
                      fontSize: 13,
                      onPressed: busy ? null : onReply,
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
