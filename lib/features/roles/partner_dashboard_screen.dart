import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Seeker demand, listings, and leads on the canvas broker home.
class PartnerDashboardScreen extends ConsumerWidget {
  const PartnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(personalizationProvider).city.trim();
    final place = city.isEmpty ? 'the cities you serve' : city;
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
                    const CurrentUserAvatar(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(
                              context,
                              city.isEmpty ? 'Broker' : 'Broker · $city',
                            ),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Hz.muted,
                            ),
                          ),
                          Text(
                            homiziText(context, 'Your partner desk'),
                            style: Hz.display.copyWith(fontSize: 18),
                          ),
                        ],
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
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  decoration: Hz.card(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        homiziText(context, 'Your pipeline'),
                        style: Hz.display.copyWith(
                          fontSize: 17,
                          letterSpacing: 0,
                        ),
                      ),
                      HzDeskStops(
                        selected: -1,
                        stops: [
                          HzDeskStop(
                            art: 'visit_common',
                            label: 'Leads',
                            key: const Key('broker-tile-leads'),
                            onTap: () => context.push(RoutePaths.brokerLeads),
                          ),
                          HzDeskStop(
                            art: 'scene_chat',
                            label: 'Chats',
                            onTap: () => context.go(RoutePaths.chats),
                          ),
                          HzDeskStop(
                            art: 'visit_yes',
                            label: 'Visits',
                            onTap: () => context.push(RoutePaths.brokerVisits),
                          ),
                          HzDeskStop(
                            art: 'home_flat',
                            label: 'Listings',
                            key: const Key('broker-tile-listings'),
                            // Real rows with Edit, Pause and Delete.
                            onTap: () =>
                                context.push(RoutePaths.brokerListings),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                HzDeskStops(
                  selected: -1,
                  stops: [
                    HzDeskStop(
                      art: 'home_flat',
                      label: 'Add listing',
                      key: const Key('partner-list-property'),
                      onTap: () =>
                          context.push('${RoutePaths.postOwner}?broker=1'),
                    ),
                    HzDeskStop(
                      art: 'who_couple',
                      label: 'Seekers',
                      onTap: () => context.go(RoutePaths.seekers),
                    ),
                    HzDeskStop(
                      art: 'step_areas',
                      label: 'Briefs',
                      onTap: () => context.push(RoutePaths.brokerBriefs),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  decoration: Hz.card(),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('broker-tile-briefs'),
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => context.go(RoutePaths.seekers),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const HzArt('live_any', size: 64),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    homiziText(context, 'Seeker demand'),
                                    style: Hz.display.copyWith(
                                      fontSize: 17,
                                      letterSpacing: 0,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    homiziText(
                                      context,
                                      'Tenant and flatmate briefs you can answer in $place.',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Hz.muted,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: Hz.accent),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                HzCta(
                  label: 'List a property',
                  onPressed: () =>
                      context.push('${RoutePaths.postOwner}?broker=1'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  key: const Key('broker-home-create-profile'),
                  onPressed: () => context.push(
                    '${RoutePaths.registerPlan}?role=broker&after=profile',
                  ),
                  child: Text(
                    homiziText(context, 'Edit partner details'),
                    style: const TextStyle(
                      color: Hz.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
