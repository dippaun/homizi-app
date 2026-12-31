import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/broker/broker_desk_data.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_broker.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// The broker's Home tab on the canvas (BrokerHome, BrokerHomeEmpty): the
/// greeting, the lead pipeline, quick actions, today's visits and the
/// tenant briefs near them. A broker with no homes yet sees the empty page.
class BrokerHomeScreen extends ConsumerStatefulWidget {
  const BrokerHomeScreen({super.key});

  @override
  ConsumerState<BrokerHomeScreen> createState() => _BrokerHomeScreenState();
}

class _BrokerHomeScreenState extends ConsumerState<BrokerHomeScreen> {
  var _stage = 0;

  /// The picked area chip; null is "All".
  String? _area;

  void _addListing() => context.push('${RoutePaths.postOwner}?broker=1');

  @override
  Widget build(BuildContext context) {
    final listings = ref.watch(ownerListingsProvider).asData?.value;
    final fresh = listings != null && listings.isEmpty;
    return Scaffold(
      key: const Key('broker-home-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: fresh ? _empty() : _desk(),
          ),
        ),
      ),
    );
  }

  Widget _empty() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        Text(
          homiziText(context, 'Your desk'),
          style: Hz.display.copyWith(fontSize: 21),
        ),
        const SizedBox(height: 18),
        HzEmptyPage(
          key: const Key('broker-home-empty'),
          art: 'broker_agency',
          badge: 'Tenants searching now',
          title: 'Add your first',
          italic: 'listing',
          body:
              'Your listings, tenant briefs, leads and visits show up here once you add a home.',
          steps: const [
            ('step_rules', 'Add a home', 'Details and rent'),
            ('step_areas', 'Your areas', 'Get briefs'),
            ('scene_chat', 'Get leads', 'Verified tenants'),
          ],
          cta: 'Add a listing',
          ctaKey: const Key('broker-home-empty-add'),
          onCta: _addListing,
          footnote: 'Your fee is shown upfront to tenants',
        ),
      ],
    );
  }

  Widget _desk() {
    final leads = ref.watch(brokerDeskLeadsProvider).asData?.value;
    final seekers = ref.watch(brokerDeskSeekersProvider).asData?.value;
    final profile = ref.watch(brokerDeskProfileProvider).asData?.value;
    final session = ref.watch(sessionProvider);
    final portrait = ref.watch(currentUserPhotoProvider).asData?.value;
    final saved = profile?.fullName.trim() ?? '';
    final name = saved.isNotEmpty
        ? saved
        : currentUserName(ref, session.contact);
    final areas = [...?profile?.localities.where((a) => a.trim().isNotEmpty)];
    final role = areas.isEmpty ? 'Broker' : 'Broker · ${areas.join(', ')}';
    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Row(
            children: [
              PersonPhoto(
                name: name,
                bytes: portrait?.bytes,
                photoRef: displayAvatarRef(portrait?.url),
                diameter: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, role),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                    Text(
                      name.trim().isEmpty
                          ? homiziText(context, 'Hi')
                          : '${homiziText(context, 'Hi')} ${firstNameOf(name)}',
                      key: const Key('broker-home-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
              HzBkRoundButton(
                buttonKey: const Key('broker-home-bell'),
                icon: Icons.notifications_none,
                label: 'Notifications',
                onPressed: () => context.push(RoutePaths.notifications),
              ),
            ],
          ),
        ),
        if (leads != null) _pipeline(leads),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: _QuickAction(
                  actionKey: const Key('broker-home-add'),
                  art: 'home_flat',
                  label: 'Add listing',
                  onTap: _addListing,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAction(
                  actionKey: const Key('broker-home-seekers'),
                  art: 'live_any',
                  label: 'Seekers',
                  onTap: () => context.push(RoutePaths.brokerBriefs),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAction(
                  actionKey: const Key('broker-home-areas'),
                  art: 'step_areas',
                  label: 'My areas',
                  onTap: () => context.push(RoutePaths.brokerRegister),
                ),
              ),
            ],
          ),
        ),
        if (leads != null) ..._visitsToday(leads),
        if (seekers != null && seekers.isNotEmpty) ..._briefs(seekers),
      ],
    );
  }

  Widget _pipeline(List<BrokerDeskLead> leads) {
    final open = leads.where((row) => row.lead.status != 'closed');
    final fresh = open.where((row) => row.lead.status == 'new').length;
    final visits = open
        .where((row) => row.lead.status != 'new' && row.lead.kind == 'visit')
        .length;
    final talking = open
        .where((row) => row.lead.status != 'new' && row.lead.kind != 'visit')
        .length;
    final closed = leads.length - open.length;
    final stages = [
      ('who_friends', fresh, 'New'),
      ('scene_chat', talking, 'Talking'),
      ('visit_yes', visits, 'Visits'),
      ('role_home', closed, 'Closed'),
    ];
    final (line, link, path) = switch (_stage) {
      1 => (
        talking == 1 ? '1 chat in progress' : '$talking chats in progress',
        'Open chats',
        RoutePaths.chats,
      ),
      2 => (
        visits == 1 ? '1 visit' : '$visits visits',
        'See visits',
        RoutePaths.brokerVisits,
      ),
      3 => (
        closed == 1 ? '1 lead closed' : '$closed leads closed',
        'Open leads',
        RoutePaths.brokerLeads,
      ),
      _ => (
        fresh == 1
            ? '1 new lead waiting for a reply'
            : '$fresh new leads waiting for a reply',
        'Open leads',
        RoutePaths.brokerLeads,
      ),
    };
    return Container(
      key: const Key('broker-home-pipeline'),
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'Your pipeline'),
                  style: Hz.display.copyWith(fontSize: 16),
                ),
              ),
              Text(
                homiziText(context, 'Tap a stage'),
                style: const TextStyle(fontSize: 12, color: Hz.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < stages.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: GestureDetector(
                    key: Key('broker-home-stage-$i'),
                    onTap: () => setState(() => _stage = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 4,
                      ),
                      transform: Matrix4.translationValues(
                        0,
                        i == _stage ? -3 : 0,
                        0,
                      ),
                      decoration: BoxDecoration(
                        color: i == _stage
                            ? const Color(0xFFFFF1EB)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          HzArt(stages[i].$1, size: 36),
                          const SizedBox(height: 2),
                          Text(
                            '${stages[i].$2}',
                            style: Hz.display.copyWith(
                              fontSize: 20,
                              color: i == _stage
                                  ? const Color(0xFFCC3015)
                                  : Hz.ink,
                            ),
                          ),
                          Text(
                            homiziText(context, stages[i].$3),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Hz.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF7F4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    homiziText(context, line),
                    style: const TextStyle(fontSize: 13.5, color: Hz.ink),
                  ),
                ),
                GestureDetector(
                  key: const Key('broker-home-stage-link'),
                  onTap: () => context.push(path),
                  child: Text(
                    homiziText(context, link),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _visitsToday(List<BrokerDeskLead> leads) {
    final today = DateUtils.dateOnly(DateTime.now());
    final rows = <(BrokerDeskLead, DateTime)>[];
    for (final row in leads) {
      final at = row.extra?.visitAt;
      if (row.lead.kind == 'visit' &&
          row.lead.status != 'closed' &&
          at != null &&
          DateUtils.isSameDay(at.toLocal(), today)) {
        rows.add((row, at));
      }
    }
    rows.sort((a, b) => a.$2.compareTo(b.$2));
    if (rows.isEmpty) {
      return const [];
    }
    return [
      HzBkHead(
        rows.length == 1 ? '1 visit today' : '${rows.length} visits today',
        size: 18,
        note: 'All visits',
        underline: true,
        noteKey: const Key('broker-home-all-visits'),
        onNote: () => context.push(RoutePaths.brokerVisits),
      ),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: Hz.card(),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: Color(0xFFF0EBE6)),
              InkWell(
                key: Key('broker-home-visit-${rows[i].$1.lead.id}'),
                onTap: () =>
                    context.push(RoutePaths.brokerVisit(rows[i].$1.lead.id)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 54,
                        child: Text(
                          hzBkShortTime(rows[i].$2),
                          style: Hz.display.copyWith(fontSize: 15),
                        ),
                      ),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == 0 ? Hz.accent : null,
                          border: i == 0
                              ? null
                              : Border.all(
                                  color: const Color(0xFFD8D1CA),
                                  width: 2,
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, rows[i].$1.listingTitle),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: Hz.ink,
                              ),
                            ),
                            Text(
                              homiziText(
                                context,
                                i == 0 ? 'Next up' : 'Later today',
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Hz.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: i == 0 ? Hz.accent : Hz.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _briefs(List<SeekerMatch> seekers) {
    final counts = <String, int>{};
    for (final seeker in seekers) {
      for (final area in seeker.localities) {
        if (area.trim().isNotEmpty) {
          counts[area.trim()] = (counts[area.trim()] ?? 0) + 1;
        }
      }
    }
    final top =
        (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(2)
            .map((entry) => entry.key)
            .toList();
    final picked = _area != null && top.contains(_area) ? _area : null;
    final shown = [
      for (final seeker in seekers)
        if (picked == null ||
            seeker.localities.any((area) => area.trim() == picked))
          seeker,
    ].take(3).toList();
    return [
      HzBkHead(
        'Tenant briefs near you',
        size: 18,
        note: 'All ${seekers.length}',
        underline: true,
        noteKey: const Key('broker-home-all-briefs'),
        onNote: () => context.push(RoutePaths.brokerBriefs),
      ),
      SizedBox(
        height: 34,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            _AreaChip(
              label: 'All',
              on: picked == null,
              onTap: () => setState(() => _area = null),
            ),
            for (final area in top) ...[
              const SizedBox(width: 8),
              _AreaChip(
                label: area,
                on: picked == area,
                onTap: () => setState(() => _area = area),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (final seeker in shown)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: _BriefCard(
            seeker: seeker,
            onOpen: () =>
                context.push(RoutePaths.brokerBrief(seeker.requirementId)),
          ),
        ),
    ];
  }
}

/// `.qa`: a picture in a soft square and a bold label.
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.actionKey,
    required this.art,
    required this.label,
    required this.onTap,
  });

  final Key actionKey;
  final String art;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: actionKey,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Column(
          children: [
            HzArt(art, size: 56),
            const SizedBox(height: 6),
            Text(
              homiziText(context, label),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Hz.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.fc`: an area filter chip; peach when picked.
class _AreaChip extends StatelessWidget {
  const _AreaChip({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? const Color(0xFFFFF1EB) : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: on ? const Color(0xFFF2B79F) : const Color(0xFFE2DCD6),
          ),
        ),
        child: Text(
          homiziText(context, label),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: on ? const Color(0xFFB3330F) : Hz.ink,
          ),
        ),
      ),
    );
  }
}

/// `.brief`: a tenant brief card with the fit, what they need, their areas
/// and a "Send a home" button.
class _BriefCard extends StatelessWidget {
  const _BriefCard({required this.seeker, required this.onOpen});

  final SeekerMatch seeker;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final kind = seeker.roomType.split(',').first.trim();
    final budget = _budget(seeker);
    final line = [
      if (kind.isNotEmpty) requirementRoomTypeLabel(kind),
      if (budget.isNotEmpty) budget,
    ].join(' · ');
    final areas = seeker.localities.where((a) => a.trim().isNotEmpty).toList();
    final needs = [
      if (budget.isNotEmpty) ('db_bills', budget),
      if (seeker.profession.trim().isNotEmpty)
        (
          _jobArts.contains(seeker.profession.trim().toLowerCase())
              ? 'job_${seeker.profession.trim().toLowerCase()}'
              : 'job_working',
          hzBkLabel(seeker.profession),
        ),
    ];
    return Container(
      key: Key('broker-home-brief-${seeker.requirementId}'),
      decoration: Hz.card(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    HzBkFace(
                      name: seeker.displayName,
                      photo: seeker.photoUrl,
                      size: 44,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            seeker.displayName,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Hz.ink,
                            ),
                          ),
                          if (line.isNotEmpty)
                            Text(
                              homiziText(context, line),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Hz.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (seeker.matchPercent case final percent?)
                      HomiziWaterScore(percent: percent, size: 46),
                  ],
                ),
                if (needs.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final (art, text) in needs)
                        Expanded(
                          child: Column(
                            children: [
                              HzArt(art, size: 34),
                              const SizedBox(height: 4),
                              Text(
                                homiziText(context, text),
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                  color: Hz.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (var i = needs.length; i < 4; i++)
                        const Expanded(child: SizedBox.shrink()),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: areas.isEmpty
                            ? const SizedBox.shrink()
                            : Container(
                                height: 32,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: const Color(0xFFE2DCD6),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.location_on_outlined,
                                      size: 15,
                                      color: Hz.accent,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        homiziText(
                                          context,
                                          areas.take(2).join(', '),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Hz.ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: hzBkHotGradient,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        homiziText(context, 'Send a home'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _jobArts = {
  'working',
  'student',
  'business',
  'freelance',
  'homemaker',
  'retired',
};

/// "₹15k–28k" from the brief's budget; empty when there is none.
String _budget(SeekerMatch seeker) {
  String k(int value) {
    final thousands = value / 1000;
    return thousands == thousands.roundToDouble()
        ? '${thousands.round()}k'
        : '${thousands.toStringAsFixed(1)}k';
  }

  final low = seeker.budgetMinInr;
  final high = seeker.budgetMaxInr;
  if (low > 0 && high > 0 && low != high) {
    return '₹${k(low)}–${k(high)}';
  }
  if (high > 0) {
    return '₹${k(high)}';
  }
  if (low > 0) {
    return '₹${k(low)}';
  }
  return '';
}
