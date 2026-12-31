import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/broker/broker_desk_data.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_broker.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// The canvas partner desk (PartnerHome, PartnerHomeEmpty): seeker demand,
/// the partner's work, the latest briefs and their details. Until briefs
/// reach the partner it is the title and the empty page.
class PartnerDashboardScreen extends ConsumerWidget {
  const PartnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(personalizationProvider).city.trim();
    final listings = ref.watch(ownerListingsProvider).asData?.value;
    final live = listings?.where((row) => row.chip == 'live').length;
    // The same page the Tenant briefs list shows, so the numbers agree.
    final seekers = ref.watch(brokerDeskSeekersProvider).asData?.value;
    final leads = ref.watch(brokerDeskLeadsProvider).asData?.value;
    final fresh = leads?.where((row) => row.lead.status == 'new').length;
    void listProperty() => context.push('${RoutePaths.postOwner}?broker=1');
    void editDetails() =>
        context.push('${RoutePaths.registerPlan}?role=broker&after=profile');
    final empty = seekers != null && seekers.isEmpty;
    return Scaffold(
      key: const Key('partner-dashboard'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 110),
              children: [
                if (empty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Text(
                      homiziText(context, 'Your desk'),
                      style: Hz.display.copyWith(fontSize: 21),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: HzEmptyPage(
                      key: const Key('partner-empty'),
                      art: 'am_maid',
                      badge: city.isEmpty
                          ? 'Seekers in your city'
                          : 'Seekers in $city',
                      title: 'No briefs',
                      italic: 'yet',
                      body:
                          'Seeker briefs, your listings and leads show up '
                          'here once your documents are checked.',
                      steps: const [
                        ('scene_verified', 'Get verified', 'We check you'),
                        ('step_areas', 'Your areas', 'Where you work'),
                        ('scene_chat', 'Get briefs', 'Reply fast'),
                      ],
                      cta: 'Check my profile',
                      ctaKey: const Key('partner-empty-profile'),
                      onCta: editDetails,
                      footnote: 'Approval usually takes a day',
                    ),
                  ),
                ] else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFF1EB),
                            shape: BoxShape.circle,
                          ),
                          child: const HzArt('role_broker', size: 40),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${homiziText(context, 'Your')} ',
                                ),
                                TextSpan(
                                  text: homiziText(context, 'desk'),
                                  style: Hz.serif,
                                ),
                              ],
                            ),
                            style: Hz.display.copyWith(
                              fontSize: 22,
                              height: 1.15,
                            ),
                          ),
                        ),
                        HzBkRoundButton(
                          icon: Icons.notifications_none,
                          label: 'Notifications',
                          onPressed: () =>
                              context.push(RoutePaths.notifications),
                        ),
                      ],
                    ),
                  ),
                  _DemandCard(
                    city: city,
                    seekers: seekers,
                    onTap: () => context.push(RoutePaths.brokerBriefs),
                  ),
                  HzBkHead(
                    'Your work',
                    note: (live ?? 0) == 0 && (fresh ?? 0) == 0
                        ? 'Starts at zero'
                        : '',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _WorkTile(
                                tileKey: const Key('broker-tile-listings'),
                                value: live == null ? null : '$live',
                                unit: 'live',
                                title: 'My listings',
                                detail: 'Homes you post for owners',
                                art: 'home_flat',
                                onTap: () =>
                                    context.push(RoutePaths.brokerListings),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _WorkTile(
                                tileKey: const Key('broker-tile-leads'),
                                value: fresh == null ? null : '$fresh',
                                unit: 'new',
                                title: 'Leads',
                                detail: 'People who ask about a home',
                                art: 'scene_chat',
                                onTap: () =>
                                    context.push(RoutePaths.brokerLeads),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _WorkTile(
                                tileKey: const Key('broker-tile-seeker-briefs'),
                                value: seekers == null
                                    ? null
                                    : '${seekers.length}',
                                unit: 'open',
                                title: 'Seeker briefs',
                                detail: 'Answer to win a deal',
                                art: 'step_areas',
                                onTap: () =>
                                    context.push(RoutePaths.brokerBriefs),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _WorkTile(
                                tileKey: const Key('partner-list-property'),
                                value: '+',
                                title: 'List a property',
                                detail: listings != null && listings.isEmpty
                                    ? 'Add your first home'
                                    : 'Add a home you manage',
                                art: 'step_photo',
                                onTap: listProperty,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (seekers != null && seekers.isNotEmpty) ...[
                    const HzBkHead('Latest briefs', note: 'Matched to you'),
                    for (final seeker in seekers.take(3))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: _BriefRow(
                          seeker: seeker,
                          onTap: () => context.push(
                            RoutePaths.brokerBrief(seeker.requirementId),
                          ),
                        ),
                      ),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Material(
                      color: const Color(0xFFFBF7F4),
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        key: const Key('broker-home-create-profile'),
                        borderRadius: BorderRadius.circular(20),
                        onTap: editDetails,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              const HzArt('broker_agency', size: 48),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      homiziText(
                                        context,
                                        'Edit partner details',
                                      ),
                                      style: Hz.display.copyWith(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0,
                                      ),
                                    ),
                                    Text(
                                      homiziText(
                                        context,
                                        'Firm, areas and documents',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF7A8396),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: Color(0xFF7A8396),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.dm`: the orange seeker-demand card with the live label, the count of
/// briefs, their areas, the seekers' faces and a picture.
class _DemandCard extends StatelessWidget {
  const _DemandCard({
    required this.city,
    required this.seekers,
    required this.onTap,
  });

  final String city;

  /// Null while loading or on an error: then no number is shown.
  final List<SeekerMatch>? seekers;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rows = seekers;
    final count = rows?.length;
    final areas = <String>[];
    for (final seeker in rows ?? const <SeekerMatch>[]) {
      for (final area in seeker.localities) {
        final clean = area.trim();
        if (clean.isNotEmpty && !areas.contains(clean)) {
          areas.add(clean);
        }
      }
    }
    final label = city.isEmpty
        ? homiziText(context, 'Seeker demand').toUpperCase()
        : '${homiziText(context, 'Seeker demand').toUpperCase()} · '
              '${city.toUpperCase()}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: GestureDetector(
        key: const Key('broker-tile-briefs'),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: hzBkHotGradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x47D63E12),
                blurRadius: 28,
                offset: Offset(0, 14),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              const Positioned(
                right: -6,
                bottom: -4,
                child: SizedBox(
                  width: 150,
                  height: 140,
                  child: HzArt('who_friends', size: 140),
                ),
              ),
              Positioned(
                right: 14,
                top: 14,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0x2EFFFFFF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_outward_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 140, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFF9CF5BD),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (count != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '$count',
                        key: const Key('partner-demand-count'),
                        style: Hz.display.copyWith(
                          fontSize: 40,
                          height: 1,
                          letterSpacing: -1.2,
                          color: Colors.white,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      homiziText(
                        context,
                        count == 1
                            ? 'new brief matches your areas'
                            : 'new briefs match your areas',
                      ),
                      style: Hz.display.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                        color: Colors.white,
                      ),
                    ),
                    if (areas.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        areas.take(3).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xD9FFFFFF),
                        ),
                      ),
                    ],
                    if (rows != null && rows.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 30,
                        child: Stack(
                          children: [
                            for (var i = 0; i < rows.length && i < 5; i++)
                              Positioned(
                                left: i * 22.0,
                                child: HzBkFace(
                                  name: rows[i].displayName,
                                  photo: rows[i].photoUrl,
                                  size: 30,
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
            ],
          ),
        ),
      ),
    );
  }
}

/// `.tl2`: a work tile with a big number, a bold title, a small line and
/// a picture in the corner.
class _WorkTile extends StatelessWidget {
  const _WorkTile({
    required this.title,
    required this.detail,
    required this.art,
    required this.onTap,
    this.value,
    this.unit,
    this.tileKey,
  });

  final String title;
  final String detail;
  final String art;
  final VoidCallback onTap;
  final String? value;
  final String? unit;
  final Key? tileKey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: tileKey,
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: SizedBox(
        height: 160,
        child: Stack(
          children: [
            Positioned(
              right: 8,
              bottom: 8,
              child: SizedBox(
                width: 76,
                height: 68,
                child: HzArt(art, size: 68),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (value != null)
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: value,
                            style: Hz.display.copyWith(
                              fontSize: 24,
                              height: 1,
                              color: value == '+' ? Hz.accent : Hz.ink,
                            ),
                          ),
                          if (unit != null)
                            TextSpan(
                              text: ' ${homiziText(context, unit!)}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF7A8396),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(context, title),
                    style: Hz.display.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    width: 84,
                    child: Text(
                      homiziText(context, detail),
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: Color(0xFF7A8396),
                      ),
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

/// `.bi`: a brief row with the person, what they need, the fit and an
/// Answer button.
class _BriefRow extends StatelessWidget {
  const _BriefRow({required this.seeker, required this.onTap});

  final SeekerMatch seeker;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kinds = [
      for (final kind in seeker.roomType.split(','))
        if (kind.trim().isNotEmpty) requirementRoomTypeLabel(kind.trim()),
    ];
    final areas = seeker.localities.where((a) => a.trim().isNotEmpty);
    final budget = seeker.budgetMinInr > 0 && seeker.budgetMaxInr > 0
        ? '₹${seeker.budgetMinInr ~/ 1000}–${seeker.budgetMaxInr ~/ 1000}k'
        : seeker.budgetMaxInr > 0
        ? '₹${seeker.budgetMaxInr ~/ 1000}k'
        : '';
    final line = [
      if (kinds.isNotEmpty) kinds.join(' or '),
      if (areas.isNotEmpty) areas.first.trim(),
      if (budget.isNotEmpty) budget,
    ].join(' · ');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: Key('partner-brief-${seeker.requirementId}'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFF0E8E2)),
          ),
          child: Row(
            children: [
              HzBkFace(name: seeker.displayName, photo: seeker.photoUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      seeker.age == null
                          ? seeker.displayName
                          : '${seeker.displayName}, ${seeker.age}',
                      style: Hz.display.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                      ),
                    ),
                    if (line.isNotEmpty)
                      Text(
                        homiziText(context, line),
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: Hz.muted,
                        ),
                      ),
                  ],
                ),
              ),
              if (seeker.matchPercent case final percent?) ...[
                const SizedBox(width: 8),
                HomiziWaterScore(percent: percent, size: 44),
              ],
              const SizedBox(width: 10),
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1EB),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  homiziText(context, 'Answer'),
                  style: Hz.display.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    color: Hz.accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
