import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/broker/broker_brief_count.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/seekers/host_seeker_demand_provider.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Seeker demand, listings, and leads on the canvas partner desk.
class PartnerDashboardScreen extends ConsumerWidget {
  const PartnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(personalizationProvider).city.trim();
    final place = city.isEmpty ? 'the cities you serve' : city;
    final listings = ref.watch(ownerListingsProvider).asData?.value;
    final live = listings?.where((row) => row.chip == 'live').length;
    // Real counts (host_seeker_demand); null hides the number.
    final demand = ref.watch(hostSeekerDemandProvider).asData?.value;
    // The briefs tile counts the same page the Tenant briefs list shows.
    final briefs = ref.watch(brokerBriefCountProvider).asData?.value;
    void listProperty() => context.push('${RoutePaths.postOwner}?broker=1');
    // A new partner with nothing posted yet sees only the canvas empty desk
    // (PartnerHomeEmpty): the title, then the empty page.
    final fresh = listings != null && listings.isEmpty;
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
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
              children: [
                Row(
                  children: [
                    const HzArt('broker_agency', size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${homiziText(context, 'Your')} ',
                              style: Hz.display.copyWith(fontSize: 24),
                            ),
                            TextSpan(
                              text: homiziText(context, 'desk'),
                              style: Hz.serif.copyWith(fontSize: 26),
                            ),
                          ],
                        ),
                      ),
                    ),
                    HzIconButton(
                      icon: Icons.notifications_none,
                      label: 'Notifications',
                      onPressed: () => context.push(RoutePaths.notifications),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (fresh)
                  HzEmptyPage(
                    key: const Key('partner-empty'),
                    art: 'am_maid',
                    badge: 'Seekers in $place',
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
                    onCta: () => context.push(
                      '${RoutePaths.registerPlan}?role=broker&after=profile',
                    ),
                    footnote: 'Approval usually takes a day',
                  )
                else
                  _DemandBanner(
                    place: place,
                    count: demand?.seekers,
                    onTap: () => context.go(RoutePaths.seekers),
                  ),
                if (!fresh) ...[
                  const SizedBox(height: 22),
                  Text(
                    homiziText(context, 'Your work'),
                    style: Hz.display.copyWith(fontSize: 19),
                  ),
                  const SizedBox(height: 10),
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
                          // Real rows with Edit, Pause and Delete.
                          onTap: () => context.push(RoutePaths.brokerListings),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _WorkTile(
                          tileKey: const Key('broker-tile-leads'),
                          title: 'Leads',
                          detail: 'People who ask about a home',
                          art: 'visit_common',
                          onTap: () => context.push(RoutePaths.brokerLeads),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _WorkTile(
                          tileKey: const Key('broker-tile-seeker-briefs'),
                          value: briefs == null ? null : '$briefs',
                          unit: 'open',
                          title: 'Seeker briefs',
                          detail: 'Answer to win a deal',
                          art: 'step_areas',
                          onTap: () => context.push(RoutePaths.brokerBriefs),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _WorkTile(
                          tileKey: const Key('partner-list-property'),
                          value: '+',
                          title: 'List a property',
                          detail: 'Add a home you manage',
                          art: 'step_photo',
                          onTap: listProperty,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _WorkTile(
                    title: 'Visits',
                    detail: 'Visits seekers asked for',
                    art: 'visit_yes',
                    onTap: () => context.push(RoutePaths.brokerVisits),
                  ),
                  const SizedBox(height: 18),
                  Material(
                    color: const Color(0xFFF8F3EF),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      key: const Key('broker-home-create-profile'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => context.push(
                        '${RoutePaths.registerPlan}?role=broker&after=profile',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const HzArt('broker_individual', size: 48),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    homiziText(context, 'Edit partner details'),
                                    style: Hz.display.copyWith(
                                      fontSize: 15,
                                      letterSpacing: 0,
                                    ),
                                  ),
                                  Text(
                                    homiziText(
                                      context,
                                      'Firm, areas and documents',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Hz.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: Hz.muted),
                          ],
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

class _DemandBanner extends StatelessWidget {
  const _DemandBanner({required this.place, required this.onTap, this.count});

  final String place;
  final VoidCallback onTap;

  /// Seekers the partner can answer, from the server. Null hides it.
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('broker-tile-briefs'),
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE85A26), Color(0xFFD63E12), Color(0xFFB8350D)],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33D63E12),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'Seeker demand'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (count != null && count! > 0)
                        Text(
                          '$count',
                          key: const Key('partner-demand-count'),
                          style: Hz.display.copyWith(
                            fontSize: 34,
                            color: Colors.white,
                          ),
                        ),
                      Text(
                        homiziText(
                          context,
                          count != null && count! > 0
                              ? (count == 1
                                    ? 'seeker looking for a home in $place.'
                                    : 'seekers looking for a home in $place.')
                              : 'Tenant and flatmate briefs you can answer in $place.',
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.3,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const HzArt('live_any', size: 110),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
    return Container(
      decoration: Hz.card(radius: 18),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: tileKey,
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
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
                                  fontSize: 22,
                                  color: value == '+' ? Hz.accent : Hz.ink,
                                ),
                              ),
                              if (unit != null)
                                TextSpan(
                                  text: ' ${homiziText(context, unit!)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Hz.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Text(
                        homiziText(context, title),
                        style: Hz.display.copyWith(
                          fontSize: 15,
                          letterSpacing: 0,
                        ),
                      ),
                      Text(
                        homiziText(context, detail),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Hz.muted,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                HzArt(art, size: 56),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
