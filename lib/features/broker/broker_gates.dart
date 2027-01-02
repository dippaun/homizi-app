import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/broker/broker_listings_screen.dart';
import 'package:homizi/features/owner/owner_listings_screen.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/seeker_matches_screen.dart';

/// Seekers tab: the canvas Top matches list (OwnerMatches.dc.html). Same-city
/// seekers only, each score from the database in a HomiziWaterScore.
class BrokerSeekersGate extends ConsumerWidget {
  const BrokerSeekersGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const SeekerMatchesScreen(
      key: Key('seekers-screen'),
      title: 'Top match profiles',
      topMatches: true,
    );
  }
}

class BrokerListingsGate extends ConsumerWidget {
  const BrokerListingsGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(currentRoleProvider) == HomiziRole.broker) {
      return const BrokerListingsScreen();
    }
    return const OwnerListingsScreen();
  }
}
