import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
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

  List<HostLeadRow> _visible() {
    return [
      for (final row in _rows)
        if (_matchesTab(row)) row,
    ];
  }

  bool _matchesTab(HostLeadRow row) {
    final lead = row.lead;
    return switch (_tab) {
      1 => lead.kind != 'visit' && lead.status == 'replied',
      2 => lead.kind == 'visit' || ownerLeadIsBooked(lead.status),
      3 => lead.status == 'closed',
      _ => lead.kind != 'visit' && lead.status == 'new',
    };
  }

  (String, String) get _titleParts => switch (widget.title) {
    'Leads and visits' => ('Leads', '& visits'),
    'Enquiries' => ('Your', 'enquiries'),
    final other => ('', other),
  };

  @override
  Widget build(BuildContext context) {
    final fresh = _rows
        .where((row) => row.lead.kind != 'visit' && row.lead.status == 'new')
        .length;
    final replied = _rows
        .where(
          (row) => row.lead.kind != 'visit' && row.lead.status == 'replied',
        )
        .length;
    final visits = _rows
        .where(
          (row) =>
              row.lead.kind == 'visit' || ownerLeadIsBooked(row.lead.status),
        )
        .length;
    final closed = _rows.where((row) => row.lead.status == 'closed').length;
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final thisWeek = {
      for (final row in _rows)
        if (row.lead.createdAt.isAfter(weekAgo)) row.lead.personUserId,
    }.length;
    final visible = _loading ? const <HostLeadRow>[] : _visible();
    final (plain, italic) = _titleParts;
    return Scaffold(
      key: const Key('host-leads-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: plain,
              italic: italic,
              subtitle: 'Every interest and visit across your homes',
              onBack: widget.tabRoot ? null : () => handoffLeave(context),
              trailing: HzIconButton(
                buttonKey: const Key('host-leads-chats'),
                icon: Icons.chat_bubble_outline,
                label: 'Open chats',
                onPressed: () => context.push(RoutePaths.chats),
              ),
            ),
            Expanded(
              child: _loading
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : HomiziReveal(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                        children: [
                          if (_rows.isNotEmpty) _LeadsSummary(count: thisWeek),
                          HzSegments(
                            keyPrefix: 'host-leads-tab',
                            labels: const [
                              'New',
                              'Replied',
                              'Visits',
                              'Closed',
                            ],
                            counts: [fresh, replied, visits, closed],
                            selected: _tab,
                            onSelected: (index) => setState(() => _tab = index),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 24),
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
                          ] else if (_rows.isEmpty) ...[
                            const SizedBox(height: 18),
                            HzEmptyPage(
                              art: 'visit_common',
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
                              onCta: () => context.push(RoutePaths.hostSeekers),
                            ),
                          ] else if (visible.isEmpty) ...[
                            const SizedBox(height: 24),
                            const HzEmptyLine(
                              'Nothing here right now.',
                              art: 'visit_common',
                            ),
                          ] else
                            for (final row in visible) ...[
                              const SizedBox(height: 14),
                              _LeadTile(
                                row: row,
                                extra: _extras[row.lead.id],
                                busy: _busyId == row.lead.id,
                                onStatus: (status) =>
                                    unawaited(_setStatus(row.lead, status)),
                                onReply: () => unawaited(_reply(row)),
                              ),
                            ],
                          if (_rows.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            _OfferVisits(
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

class _LeadsSummary extends StatelessWidget {
  const _LeadsSummary({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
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
                  style: const TextStyle(fontSize: 13, color: Hz.muted),
                ),
              ],
            ),
          ),
          const HzArt('visit_common', size: 96),
        ],
      ),
    );
  }
}

class _OfferVisits extends StatelessWidget {
  const _OfferVisits({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('host-leads-offer-visits'),
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: Hz.wash,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF6C9B5)),
        ),
        child: Row(
          children: [
            const HzArt('visit_yes', size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, 'Offer visit times'),
                    style: Hz.display.copyWith(
                      fontSize: 14.5,
                      letterSpacing: 0,
                    ),
                  ),
                  Text(
                    homiziText(context, 'Pick slots once, every lead can book'),
                    style: const TextStyle(fontSize: 12, color: Hz.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Hz.accent),
          ],
        ),
      ),
    );
  }
}

class _LeadTile extends StatelessWidget {
  const _LeadTile({
    required this.row,
    required this.busy,
    required this.onStatus,
    required this.onReply,
    this.extra,
  });

  final HostLeadRow row;

  /// Last message, visit time, photo and age. Null before they load.
  final HostLeadExtra? extra;
  final bool busy;
  final ValueChanged<String> onStatus;

  /// Marks the lead replied and opens the chat with the tenant.
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final lead = row.lead;
    final good = lead.status == 'replied' || ownerLeadIsBooked(lead.status);
    return Container(
      key: Key('host-lead-${lead.id}'),
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if ((extra?.photoUrl ?? '').isNotEmpty)
                HzRing(photo: extra!.photoUrl, name: lead.nameLabel, size: 56)
              else
                HzArt(
                  lead.kind == 'visit' ? 'visit_yes' : 'live_any',
                  size: 56,
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      extra?.age == null
                          ? homiziText(context, lead.nameLabel)
                          : '${homiziText(context, lead.nameLabel)}, ${extra!.age}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 15.5,
                        letterSpacing: 0,
                      ),
                    ),
                    Text(
                      homiziText(context, 'Wants: ${row.place}'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                    if ((extra?.message ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '“${extra!.message}”',
                          key: Key('host-lead-${lead.id}-message'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: Hz.ink,
                          ),
                        ),
                      ),
                    if (extra?.visitAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          homiziText(
                            context,
                            'Visit · ${leadVisitTimeLabel(extra!.visitAt!)}',
                          ),
                          key: Key('host-lead-${lead.id}-visit-time'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Hz.accent,
                          ),
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(context, ownerLeadResponseLabel(lead)),
                      style: const TextStyle(fontSize: 11.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _Tag(
                    ownerLeadStatusLabel(lead.status),
                    color: good ? const Color(0xFF1E7A43) : Hz.accent,
                    background: good
                        ? const Color(0xFFE6F6EC)
                        : const Color(0xFFFFE9DE),
                  ),
                  const SizedBox(height: 4),
                  _Tag(
                    ownerLeadKindLabel(lead.kind),
                    color: const Color(0xFF3B4A8C),
                    background: const Color(0xFFE9EDFB),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          HostFitReasonLines(
            userId: lead.personUserId,
            forListingId: lead.propertyId,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: HzCardButton(
                  label: 'Visit times',
                  onPressed: busy
                      ? null
                      : () => context.push(RoutePaths.hostVisits),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: HzCardButton(
                  buttonKey: Key('host-lead-${lead.id}-replied'),
                  primary: true,
                  label: 'Reply',
                  onPressed: busy ? null : onReply,
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: Key('host-lead-${lead.id}-new'),
                onPressed: busy ? null : () => onStatus('new'),
                child: Text(
                  homiziText(context, 'Mark new'),
                  style: const TextStyle(color: Hz.muted, fontSize: 12.5),
                ),
              ),
              TextButton(
                key: Key('host-lead-${lead.id}-closed'),
                onPressed: busy ? null : () => onStatus('closed'),
                child: Text(
                  homiziText(context, 'Close'),
                  style: const TextStyle(color: Hz.muted, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, {required this.color, required this.background});

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        homiziText(context, label),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
