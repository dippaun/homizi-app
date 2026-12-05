import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/browse/viewer_city.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/seekers/domain/host_property.dart';

/// The host's own listings only, in the viewer's city.
///
/// Sample, catalog, and demo-owner homes are never offered as "your property".
/// An empty list means the For your property picker should stay hidden.
final hostPropertiesProvider = Provider<List<HostProperty>>((ref) {
  final rows = ref.watch(ownerListingsProvider).asData?.value ?? const [];
  final city = ref.watch(viewerCityProvider).trim();
  final own = <HostProperty>[
    for (final row in rows)
      if (row.id.isNotEmpty &&
          !row.id.startsWith('demo-own-') &&
          !row.id.startsWith('sample-'))
        hostPropertyFromOwnerListing(row),
  ];
  if (city.isEmpty) {
    return own;
  }
  return [
    for (final home in own)
      if (sameSeekerCity(home.city, city)) home,
  ];
});

/// Sample rows and the demo owner's seeded homes are not the user's own
/// posts, so they are never shown as "your property".
bool isSampleHostHome(HostProperty home) =>
    home.sample ||
    home.id.startsWith('demo-own-') ||
    home.id.startsWith('sample-');
