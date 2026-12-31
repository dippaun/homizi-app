import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/discovery/contact_gate_panel.dart';
import 'package:homizi/features/discovery/domain/contact_gate.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';

/// The privacy card under the brief: the street address once a visit is
/// agreed, and the contact gate. Message and Book a visit live in the
/// bottom bar, as on the canvas. The canvas has no cost breakdown or fact
/// tiles here, so [cost] and [detailed] are no longer drawn.
class ListingLowerSection extends StatelessWidget {
  const ListingLowerSection({
    required this.listing,
    required this.cost,
    required this.detailed,
    required this.addressShown,
    required this.addressLine,
    required this.landmark,
    required this.gate,
    required this.matchId,
    super.key,
  });

  final Listing listing;
  final RentingCost cost;
  final bool detailed;
  final bool addressShown;
  final String? addressLine;
  final String? landmark;
  final ContactGate gate;
  final String? matchId;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        ListingPrivacyCard(
          addressShown: addressShown,
          addressLine: addressLine,
          landmark: landmark,
          gate: gate,
          matchId: matchId,
        ),
        const SizedBox(height: 28),
      ],
    );
  }
}

class ListingPrivacyCard extends StatelessWidget {
  const ListingPrivacyCard({
    required this.addressShown,
    required this.addressLine,
    required this.landmark,
    required this.gate,
    required this.matchId,
    super.key,
  });

  final bool addressShown;
  final String? addressLine;
  final String? landmark;
  final ContactGate gate;
  final String? matchId;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: gate.showsContact ? null : const Key('contact-gate'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF7F2), Color(0xFFF6F3FF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HomiziColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_outlined, color: HomiziColors.ink),
              SizedBox(width: 8),
              Icon(
                Icons.lock_outline,
                color: HomiziColors.logoOrange,
                size: 18,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Private until you agree',
                  style: TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            key: const Key('listing-address-gate'),
            homiziText(
              context,
              addressShown
                  ? (addressLine ?? '')
                  : 'The street address appears after a visit is agreed.',
            ),
            style: const TextStyle(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (addressShown && landmark != null) ...[
            const SizedBox(height: 4),
            Text(homiziText(context, landmark!)),
          ],
          const SizedBox(height: 6),
          if (gate.showsContact)
            ContactGatePanel(gate: gate, matchId: matchId)
          else
            Text(
              homiziText(
                context,
                'Phone and email appear after you both match and consent.',
              ),
              style: const TextStyle(color: HomiziColors.inkSoft),
            ),
        ],
      ),
    );
  }
}
