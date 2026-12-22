import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';

class _LeadRow {
  const _LeadRow({required this.lead, required this.listingTitle});

  final OwnerLead lead;
  final String listingTitle;
}

class BrokerLeadsScreen extends ConsumerStatefulWidget {
  const BrokerLeadsScreen({super.key});

  @override
  ConsumerState<BrokerLeadsScreen> createState() => _BrokerLeadsScreenState();
}

class _BrokerLeadsScreenState extends ConsumerState<BrokerLeadsScreen> {
  List<_LeadRow> _rows = const [];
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
      final rows = <_LeadRow>[];
      for (final listing in listings) {
        final leads = await gateway.leads(listing.id);
        for (final lead in leads) {
          rows.add(_LeadRow(lead: lead, listingTitle: listing.title));
        }
      }
      rows.sort((a, b) => b.lead.createdAt.compareTo(a.lead.createdAt));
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
        _error = error.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('broker-leads-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The broker's Leads tab: no Back arrow.
            const HzTitleBar(
              plain: 'Your',
              italic: 'leads',
              subtitle: 'Interests and visit requests on homes you manage',
              onBack: null,
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                      children: [
                        if (_error != null)
                          HzEmptyLine(
                            _error!,
                            key: const Key('broker-leads-error'),
                            art: 'scene_chat',
                            title: 'Leads did not load',
                          )
                        else if (_rows.isEmpty)
                          HzEmptyPage(
                            key: const Key('broker-leads-empty'),
                            art: 'visit_common',
                            badge: 'Verified seekers only',
                            title: 'No leads',
                            italic: 'yet',
                            body:
                                'When someone likes a home you manage or asks for a visit, it shows up here. No phone number is shown.',
                            steps: const [
                              ('step_photo', 'Add photos', 'Get seen more'),
                              ('live_any', 'Answer briefs', 'Send a home'),
                              ('scene_chat', 'Reply fast', 'Win the tenant'),
                            ],
                            cta: 'Manage listings',
                            ctaKey: const Key('broker-leads-listings'),
                            onCta: () =>
                                context.go(RoutePaths.brokerListings),
                          ),
                        for (final row in _rows)
                          BrokerTapCard(
                            cardKey: Key('broker-lead-card-${row.lead.id}'),
                            onTap: () => context.push(
                              RoutePaths.brokerLead(row.lead.id),
                            ),
                            child: _LeadSummary(row: row),
                          ),
                        if (_rows.isNotEmpty)
                          HzCardButton(
                            buttonKey: const Key('broker-leads-listings'),
                            label: 'Manage listings',
                            onPressed: () =>
                                context.go(RoutePaths.brokerListings),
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

class BrokerLeadScreen extends ConsumerStatefulWidget {
  const BrokerLeadScreen({required this.leadId, super.key});

  final String leadId;

  @override
  ConsumerState<BrokerLeadScreen> createState() => _BrokerLeadScreenState();
}

class _BrokerLeadScreenState extends ConsumerState<BrokerLeadScreen> {
  _LeadRow? _row;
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
      _LeadRow? found;
      for (final listing in listings) {
        final leads = await gateway.leads(listing.id);
        for (final lead in leads) {
          if (lead.id == widget.leadId) {
            found = _LeadRow(lead: lead, listingTitle: listing.title);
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
        _error = found == null ? 'This lead is not on your listing.' : null;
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

  Future<void> _status(String status) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: status == 'closed' ? 'Lead closed' : 'Marked replied',
        detail: 'The lead update is saved for this demo.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final updated = await ref
          .read(ownerGatewayProvider)
          .setLeadStatus(widget.leadId, status);
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        final current = _row;
        _row = current == null
            ? null
            : _LeadRow(lead: updated, listingTitle: current.listingTitle);
      });
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        key: Key('broker-lead-screen'),
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final row = _row;
    if (row == null) {
      return BrokerPage(
        screenKey: const Key('broker-lead-screen'),
        title: 'Lead',
        children: [
          Text(
            homiziText(context, _error ?? 'This lead is not on your listing.'),
          ),
        ],
      );
    }
    final lead = row.lead;
    return BrokerPage(
      screenKey: const Key('broker-lead-screen'),
      title: 'Lead',
      children: [
        _LeadSummary(row: row),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(homiziText(context, _error!)),
        ],
        const SizedBox(height: 20),
        HzCta(
          buttonKey: const Key('broker-lead-reply'),
          label: 'Mark replied',
          onPressed: () {
            if (!_busy) {
              unawaited(_status('replied'));
            }
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: HzCardButton(
                buttonKey: const Key('broker-lead-close'),
                label: 'Close lead',
                onPressed: _busy ? null : () => unawaited(_status('closed')),
              ),
            ),
            if (lead.personUserId.trim().isNotEmpty) ...[
              const SizedBox(width: 10),
              Expanded(
                child: HzCardButton(
                  buttonKey: const Key('broker-lead-chat'),
                  label: 'Open chat',
                  onPressed: () => unawaited(
                    openProfileChat(
                      context,
                      ref,
                      otherUserId: lead.personUserId,
                      name: lead.nameLabel,
                      listingId: lead.propertyId,
                      listingTitle: row.listingTitle,
                      offerVisits: true,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _LeadSummary extends StatelessWidget {
  const _LeadSummary({required this.row});

  final _LeadRow row;

  @override
  Widget build(BuildContext context) {
    final lead = row.lead;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HzRing(photo: '', name: lead.nameLabel, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                homiziText(context, lead.nameLabel),
                style: Hz.display.copyWith(fontSize: 16, letterSpacing: 0),
              ),
              Text(
                homiziText(context, row.listingTitle),
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
              const SizedBox(height: 6),
              HzFitPill(
                key: Key('broker-lead-status-${lead.id}'),
                label: homiziText(
                  context,
                  '${ownerLeadKindLabel(lead.kind)} · ${ownerLeadStatusLabel(lead.status)}',
                ),
                art: lead.kind == 'visit' ? 'visit_yes' : 'live_any',
              ),
              const SizedBox(height: 6),
              HostFitReasonLines(
                userId: lead.personUserId,
                forListingId: lead.propertyId,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
