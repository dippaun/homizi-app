import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch10.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_reveal.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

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
      final client = supabaseClientOrNull();
      if (client != null && rows.isNotEmpty && !demoModeOn(ref)) {
        final extras = await loadHostLeadExtras(client, [
          for (final row in rows) row.lead.id,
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
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : HomiziReveal(
                      child: ListView(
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
                              child: _LeadSummary(
                                row: row,
                                extra: _extras[row.lead.id],
                              ),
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
      final client = supabaseClientOrNull();
      final leadId = found?.lead.id;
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
        body: SafeArea(child: ProfileSkeleton()),
      );
    }
    final row = _row;
    if (row == null) {
      return HzBrokerDetail(
        screenKey: const Key('broker-lead-screen'),
        header: HzBrokerTop(
          plain: '',
          italic: 'Lead',
          onBack: () => HomiziBackButton.leave(context),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: HzEmptyLine(
              _error ?? 'This lead is not on your listing.',
              art: 'step_rules',
            ),
          ),
        ],
      );
    }
    final lead = row.lead;
    final canChat = lead.personUserId.trim().isNotEmpty;
    void chat() => unawaited(
      openProfileChat(
        context,
        ref,
        otherUserId: lead.personUserId,
        name: lead.nameLabel,
        listingId: lead.propertyId,
        listingTitle: row.listingTitle,
        offerVisits: true,
      ),
    );
    final ago = _ago(lead.createdAt);
    return HzBrokerDetail(
      screenKey: const Key('broker-lead-screen'),
      header: HzBrokerTop(
        plain: 'Lead:',
        italic: lead.nameLabel,
        sub: row.listingTitle.trim().isEmpty
            ? ''
            : lead.kind == 'visit'
            ? 'Asked to visit ${row.listingTitle.trim()}'
            : 'Interested in ${row.listingTitle.trim()}',
        onBack: () => HomiziBackButton.leave(context),
      ),
      bottom: canChat
          ? HzCta(
              buttonKey: const Key('broker-lead-chat'),
              label: 'Open chat',
              onPressed: chat,
            )
          : null,
      children: [
        _LeadSummary(row: row, extra: _extra),
        if ((_extra?.message ?? '').isNotEmpty) ...[
          HzBrokerHead(
            'Their message',
            note: _extra!.messageAt == null ? '' : _ago(_extra!.messageAt!),
          ),
          HzBrokerNote(
            key: const Key('broker-lead-message'),
            art: 'scene_chat',
            title: '“${_extra!.message}”',
            line: 'Sent through HOMIZI chat',
          ),
        ],
        if (_extra?.visitAt != null)
          HzBrokerNote(
            key: const Key('broker-lead-visit-time'),
            art: 'visit_yes',
            title: 'Visit · ${leadVisitTimeLabel(_extra!.visitAt!)}',
            line: 'The time they asked for',
          ),
        HzBrokerHead('About this lead', note: ago),
        HzBrokerNote(
          art: lead.kind == 'visit' ? 'visit_yes' : 'scene_chat',
          title: lead.kind == 'visit' ? 'Asked for a visit' : 'Showed interest',
          line: 'Sent through HOMIZI',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: HostFitReasonLines(
            userId: lead.personUserId,
            forListingId: lead.propertyId,
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              homiziText(context, _error!),
              style: const TextStyle(fontSize: 13, color: Hz.danger),
            ),
          ),
        const HzBrokerHead('Next step', note: 'Pick one'),
        HzBrokerStepGrid(
          children: [
            HzBrokerStep(
              art: 'visit_yes',
              title: 'Offer a visit',
              line: 'Share time slots in the chat',
              onTap: canChat ? chat : null,
            ),
            HzBrokerStep(
              art: 'bhk_2',
              title: 'See the home',
              line: row.listingTitle,
              onTap: lead.propertyId.trim().isEmpty
                  ? null
                  : () =>
                        context.push(RoutePaths.brokerListing(lead.propertyId)),
            ),
            HzBrokerStep(
              tapKey: const Key('broker-lead-reply'),
              art: 'scene_verified',
              title: 'Mark replied',
              line: 'Moves to Replied',
              onTap: _busy ? null : () => unawaited(_status('replied')),
            ),
            HzBrokerStep(
              tapKey: const Key('broker-lead-close'),
              art: 'step_rules',
              title: 'Close lead',
              line: 'Not a fit',
              onTap: _busy ? null : () => unawaited(_status('closed')),
            ),
          ],
        ),
      ],
    );
  }
}

/// `.lp`: the orange lead card with two pictures, the person, their fit
/// and the lead's kind and status.
class _LeadSummary extends ConsumerWidget {
  const _LeadSummary({required this.row, this.extra});

  final _LeadRow row;

  /// Photo and shown age (`host_lead_extras`). Null before they load.
  final HostLeadExtra? extra;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = row.lead;
    final fit = lead.personUserId.trim().isEmpty
        ? null
        : ref.watch(seekerHostFitProvider(lead.personUserId)).asData?.value;
    final score = fit?.result.score;
    final statusTone = switch (lead.status) {
      'new' => 'new',
      'closed' => 'grey',
      _ => 'ok',
    };
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      padding: const EdgeInsets.all(18),
      decoration: hzBrokerHot(),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(left: -4, top: 0, child: HzArt('bhk_2', size: 60)),
          const Positioned(
            right: -4,
            top: 12,
            child: HzArt('work_hybrid', size: 60),
          ),
          SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                if ((extra?.photoUrl ?? '').isNotEmpty)
                  HzRing(photo: extra!.photoUrl, name: lead.nameLabel, size: 84)
                else
                  HzBrokerFace(name: lead.nameLabel),
                const SizedBox(height: 10),
                Text(
                  extra?.age == null
                      ? homiziText(context, lead.nameLabel)
                      : '${homiziText(context, lead.nameLabel)}, ${extra!.age}',
                  textAlign: TextAlign.center,
                  style: Hz.display.copyWith(
                    fontSize: 20,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (score != null)
                      HomiziWaterScore(percent: score, size: 48),
                    HzBrokerPill(
                      ownerLeadKindLabel(lead.kind),
                      tone: lead.kind == 'visit' ? 'visit' : 'grey',
                    ),
                    HzBrokerPill(
                      ownerLeadStatusLabel(lead.status),
                      key: Key('broker-lead-status-${lead.id}'),
                      tone: statusTone,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "2h ago" from when the lead came in.
String _ago(DateTime at) {
  final minutes = DateTime.now().difference(at).inMinutes;
  if (minutes < 60) {
    return '${minutes < 1 ? 1 : minutes}m ago';
  }
  if (minutes < 60 * 24) {
    return '${minutes ~/ 60}h ago';
  }
  return '${minutes ~/ (60 * 24)}d ago';
}
