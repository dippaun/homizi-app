import 'package:flutter/material.dart';
import 'package:homizi/features/host_flow/listing_flow.dart';

/// List a property. The old host-onboarding wizard is not part of this path.
class HostFlowScreen extends StatelessWidget {
  const HostFlowScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ListingFlow(key: Key('host-flow-screen'));
  }
}
