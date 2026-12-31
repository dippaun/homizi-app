import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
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
    final empty = !_loading && _error == null && _rows.isEmpty;
    final open = [
      for (final row in _rows)
        if (row.lead.status != 'closed') row,
    ];
    final closed = [
      for (final row in _rows)
        if (row.lead.status == 'closed') row,
    ];
    final now = DateTime.now();
    final today = open
        .where(
          (row) =>
              row.lead.status == 'new' &&
              now.difference(row.lead.createdAt).inHours < 24,
        )
        .length;
    final shown = _tab == 1 ? closed : open;
    return Scaffold(
      key: const Key('broker-leads-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzBkTop(
              plain: empty ? 'Leads' : '',
              italic: empty ? '' : 'Leads',
              sub: empty
                  ? ''
                  : 'Interests and visit requests on homes you manage',
              onBack: () => HomiziBackButton.leave(context),
            ),
            Expanded(
              child: _loading
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : HomiziReveal(
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 110),
                        children: [
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                              child: HzEmptyLine(
                                _error!,
                                key: const Key('broker-leads-error'),
                                art: 'scene_chat',
                                title: 'Leads did not load',
                              ),
                            )
                          else if (empty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                              child: HzEmptyPage(
                                key: const Key('broker-leads-empty'),
                                art: 'scene_chat',
                                badge: 'Verified tenants only',
                                title: 'No leads',
                                italic: 'yet',
                                body:
                                    'Tenants who like or ask about your listings show up here for you to reply.',
                                steps: const [
                                  (
                                    'broker_individual',
                                    'Add homes',
                                    'More listings',
                                  ),
                                  ('step_areas', 'Add areas', 'See briefs'),
                                  (
                                    'scene_chat',
                                    'Reply fast',
                                    'Win the tenant',
                                  ),
                                ],
                                cta: 'See tenant briefs',
                                ctaKey: const Key('broker-leads-briefs'),
                                onCta: () =>
                                    context.push(RoutePaths.brokerBriefs),
                                footnote:
                                    'No spam calls · numbers stay private',
                              ),
                            )
                          else ...[
                            HzBkHero(
                              big: '${open.length}',
                              title: open.length == 1
                                  ? 'open lead'
                                  : 'open leads',
                              line: today > 0
                                  ? '$today new today · reply within 2 hours to stay on top.'
                                  : 'Reply within 2 hours to stay on top.',
                              art: 'scene_chat',
                            ),
                            HzBkSeg(
                              keyPrefix: 'broker-leads-tab',
                              labels: const ['Open', 'Closed'],
                              counts: [open.length, closed.length],
                              selected: _tab,
                              onSelected: (index) =>
                                  setState(() => _tab = index),
                            ),
                            const SizedBox(height: 14),
                            for (final row in shown)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  10,
                                ),
                                child: _LeadListRow(
                                  row: row,
                                  extra: _extras[row.lead.id],
                                  onTap: () => context.push(
                                    row.lead.kind == 'visit'
                                        ? RoutePaths.brokerVisit(row.lead.id)
                                        : RoutePaths.brokerLead(row.lead.id),
                                  ),
                                ),
                              ),
                            const HzBkNote(
                              'No phone number is shown here. Reply in chat.',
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

/// `.ll a`: a lead row with the person, a small home picture on the photo,
/// the home and kind, the status pill and how long ago it came in.
class _LeadListRow extends StatelessWidget {
  const _LeadListRow({required this.row, required this.onTap, this.extra});

  final _LeadRow row;
  final HostLeadExtra? extra;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lead = row.lead;
    final fresh = lead.status == 'new';
    final (label, tone) = switch (lead.status) {
      'new' => ('New', 'new'),
      'closed' => ('Closed', 'grey'),
      'replied' => ('Replied', 'ok'),
      _ when lead.kind == 'visit' => ('Visit', 'visit'),
      final other => (ownerLeadStatusLabel(other), 'grey'),
    };
    final line = [
      if (row.listingTitle.trim().isNotEmpty) row.listingTitle.trim(),
      if (lead.kind == 'visit') 'visit' else 'interest',
    ].join(' · ');
    return InkWell(
      key: Key('broker-lead-card-${lead.id}'),
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: fresh ? null : Colors.white,
          gradient: fresh
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFFFAF7), Color(0xFFFFF3EC)],
                )
              : null,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 54,
              height: 52,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  HzBkFace(name: lead.nameLabel, photo: extra?.photoUrl ?? ''),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 26,
                      height: 24,
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x24172033),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: HzArt(
                        lead.kind == 'visit' ? 'visit_yes' : 'bhk_2',
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, lead.nameLabel),
                    style: Hz.display.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                  Text(
                    homiziText(context, line),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Hz.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                HzBkPill(
                  label,
                  key: Key('broker-lead-status-${lead.id}'),
                  tone: tone,
                ),
                const SizedBox(height: 5),
                Text(
                  hzBkAgo(lead.createdAt),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF7A8396),
                  ),
                ),
              ],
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
          ? HzBrokerButton(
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
          Container(
            key: const Key('broker-lead-message'),
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0xFFF4EEE9),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(20),
                bottomLeft: Radius.circular(6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '"${_extra!.message}"',
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.5,
                    color: Hz.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, 'Sent through HOMIZI chat'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF7A8396),
                  ),
                ),
              ],
            ),
          ),
        ],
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
              line: 'Share 2 time slots',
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
                HzBkFace(
                  name: lead.nameLabel,
                  photo: extra?.photoUrl ?? '',
                  size: 84,
                  border: 3,
                ),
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
                      HomiziWaterScore(
                        percent: score,
                        size: 52,
                        caption: 'fit',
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
