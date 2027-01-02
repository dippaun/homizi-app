import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/profile/designed_profile_page.dart';
import 'package:homizi/ui/kit/homizi_error_card.dart';

/// Opens the public profile for the person who posted [listing].
void openHostPublicProfile(BuildContext context, Listing listing) {
  Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (context) => ListingPersonProfile(listing: listing),
    ),
  );
}

/// The public profile of the person who posted a home: the canvas Person
/// page ([DesignedProfilePage] as a visitor), read from the database.
/// People outside the viewer's city see the canvas card instead.
class ListingPersonProfile extends ConsumerWidget {
  const ListingPersonProfile({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(feedCityProvider).trim();
    final same = city.isNotEmpty && samePlaceCity(city, listing.city);
    final hostId = listing.hostUserId.trim();
    if (same && hostId.isNotEmpty) {
      return DesignedProfilePage(
        key: const Key('listing-person-profile'),
        userId: hostId,
      );
    }
    return HomiziErrorPage(
      key: const Key('listing-person-unavailable'),
      back: const HomiziBackButton(),
      card: hostId.isEmpty
          ? const HomiziErrorCard(
              art: 'scene_verified',
              title: 'Profile not available',
              italic: 'available',
              body:
                  'This home has no public profile yet. You can still ask about it from the listing.',
            )
          : const HomiziErrorCard(
              key: Key('listing-person-outside-city'),
              art: 'step_areas',
              title: 'This profile is outside your city',
              italic: 'outside',
              body: 'HOMIZI shows people from your own city only.',
            ),
    );
  }
}
