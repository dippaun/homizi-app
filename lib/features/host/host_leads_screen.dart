import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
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
    setState(() => _busyId = lead.id);
    try {
      final updated = await ref
          .read(ownerGatewayProvider)
          .setLeadStatus(lead.id, status);
      if (!mounted) {
        return;
      }
      setState(() {
        _rows = [
          for (final row in _rows)
            if (row.lead.id == updated.id)
              HostLeadRow(lead: updated, place: row.place)
            else
              row,
        ];
      });
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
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

  String _tabLabel(String name, int count) {
    if (_loading || count <= 0) {
      return name;
    }
    return '$name · $count';
  }

  @override
  Widget build(BuildContext context) {
    final fresh = _rows.where((row) => row.lead.status == 'new').length;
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
    final visible = _loading ? const <HostLeadRow>[] : _visible();
    return HandoffScaffold(
      scaffoldKey: const Key('host-leads-screen'),
      bar: HandoffBar(
        title: widget.title,
        onBack: widget.tabRoot ? null : () => handoffLeave(context),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                HandoffTabs(
                  labels: [
                    _tabLabel('New', fresh),
                    _tabLabel('Replied', replied),
                    _tabLabel('Visits', visits),
                    _tabLabel('Closed', closed),
                  ],
                  index: _tab,
                  onChanged: (index) => setState(() => _tab = index),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('host-leads-chats'),
                  onPressed: () => context.push(RoutePaths.chats),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(homiziText(context, 'Open chats')),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(homiziText(context, _error!)),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => unawaited(_load()),
                    child: Text(homiziText(context, 'Try again')),
                  ),
                ] else if (visible.isEmpty) ...[
                  const SizedBox(height: 16),
                  Text(homiziText(context, 'No leads yet.')),
                ] else
                  for (final row in visible) ...[
                    const SizedBox(height: 12),
                    _LeadTile(
                      row: row,
                      busy: _busyId == row.lead.id,
                      onStatus: (status) =>
                          unawaited(_setStatus(row.lead, status)),
                      onReply: () => unawaited(_reply(row)),
                    ),
                  ],
              ],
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
  });

  final HostLeadRow row;
  final bool busy;
  final ValueChanged<String> onStatus;

  /// Marks the lead replied and opens the chat with the tenant.
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final lead = row.lead;
    return HandoffSection(
      sectionKey: Key('host-lead-${lead.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconTile(
                icon: Icons.person_outline,
                meaning: IconTileMeaning.people,
                label: 'Lead',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, lead.nameLabel),
                      style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      homiziText(context, 'Wants: ${row.place}'),
                      style: handoffLabel,
                    ),
                  ],
                ),
              ),
              if (lead.status == 'new') const HandoffPulseDot(),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              HandoffPill(
                label: ownerLeadStatusLabel(lead.status),
                tone: lead.status == 'replied' || ownerLeadIsBooked(lead.status)
                    ? HandoffTone.success
                    : HandoffTone.caution,
              ),
              HandoffPill(label: ownerLeadKindLabel(lead.kind)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(context, ownerLeadResponseLabel(lead)),
            style: handoffLabel,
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
                child: HandoffSecondaryCta(
                  label: 'Offer visit times',
                  onPressed: busy
                      ? null
                      : () => context.push(RoutePaths.hostVisits),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: HandoffCta(
                  buttonKey: Key('host-lead-${lead.id}-replied'),
                  label: 'Reply',
                  busy: busy,
                  onPressed: busy ? null : onReply,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                key: Key('host-lead-${lead.id}-new'),
                onPressed: busy ? null : () => onStatus('new'),
                child: Text(homiziText(context, 'New')),
              ),
              TextButton(
                key: Key('host-lead-${lead.id}-closed'),
                onPressed: busy ? null : () => onStatus('closed'),
                child: Text(homiziText(context, 'Closed')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
