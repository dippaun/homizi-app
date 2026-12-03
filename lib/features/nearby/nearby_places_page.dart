import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/map_mount.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/maps/listing_area_map.dart';
import 'package:homizi/features/nearby/nearby_icons.dart';
import 'package:homizi/features/nearby/nearby_models.dart';
import 'package:homizi/features/nearby/nearby_places_service.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';

/// Full-screen nearby commute list. One back button.
///
/// The map is the approximate area. The pin sits on that circle, not on a
/// building. Rows come from [NearbyPlacesService], so a preview that already
/// loaded this listing does not call Google again.
class NearbyPlacesPage extends ConsumerStatefulWidget {
  const NearbyPlacesPage({
    required this.cacheKey,
    required this.city,
    required this.locality,
    this.latitude,
    this.longitude,
    this.listing,
    super.key,
  });

  final String cacheKey;
  final String city;
  final String locality;
  final double? latitude;
  final double? longitude;
  final Listing? listing;

  @override
  ConsumerState<NearbyPlacesPage> createState() => _NearbyPlacesPageState();
}

class _NearbyPlacesPageState extends ConsumerState<NearbyPlacesPage> {
  List<NearbyCommuteRow>? _rows;

  @override
  void initState() {
    super.initState();
    _rows = ref
        .read(nearbyPlacesServiceProvider)
        .peek(
          cacheKey: widget.cacheKey,
          latitude: widget.latitude,
          longitude: widget.longitude,
        );
    if (_rows == null) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final rows = await ref
        .read(nearbyPlacesServiceProvider)
        .load(
          cacheKey: widget.cacheKey,
          city: widget.city,
          locality: widget.locality,
          latitude: widget.latitude,
          longitude: widget.longitude,
        );
    if (!mounted) {
      return;
    }
    setState(() => _rows = rows);
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final place = [
      widget.locality.trim(),
      widget.city.trim(),
    ].where((part) => part.isNotEmpty).join(', ');
    final loaded = rows;
    final live = loaded != null && loaded.any((row) => row.live);
    return HandoffScaffold(
      scaffoldKey: const Key('nearby-places-page'),
      bar: HandoffBar(
        title: homiziText(context, "What's nearby"),
        leading: const HomiziBackButton(),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.listing != null)
                  ListingAreaMap(
                    listing: widget.listing!,
                    showPin: true,
                    height: 200,
                    showCaption: false,
                  )
                else
                  _NearbyMap(
                    label: place.isEmpty ? 'Approximate area' : place,
                    latitude: widget.latitude,
                    longitude: widget.longitude,
                  ),
                if (place.isNotEmpty)
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: HandoffPill(
                      label: homiziText(context, place),
                      icon: Icons.place,
                    ),
                  ),
              ],
            ),
          ),
          if (loaded == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: CircularProgressIndicator(color: HomiziColors.accent),
              ),
            )
          else if (loaded.isNotEmpty)
            ColoredBox(
              color: HomiziColors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < loaded.length; i++)
                    HandoffRow(
                      rowKey: Key('nearby-row-${loaded[i].kind}'),
                      title: homiziText(context, loaded[i].label),
                      subtitle: _nearbySubtitle(loaded[i]),
                      leading: IconTile(
                        icon: nearbyKindIcon(loaded[i].kind),
                        meaning: _nearbyMeaning(loaded[i].kind),
                        label: loaded[i].label,
                      ),
                      trailing: _nearbyTrailing(context, loaded[i]),
                      divider: i < loaded.length - 1,
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                    child: Text(
                      homiziText(
                        context,
                        live
                            ? 'Places and times from Google Maps.'
                            : 'Approximate distance and time from this area.',
                      ),
                      style: handoffLabel.copyWith(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String? _nearbySubtitle(NearbyCommuteRow row) {
  final name = row.name.trim();
  final km = row.kmLabel;
  if (name.isEmpty && km.isEmpty) {
    return null;
  }
  if (name.isEmpty) {
    return km;
  }
  if (km.isEmpty) {
    return name;
  }
  return '$name, $km';
}

Widget? _nearbyTrailing(BuildContext context, NearbyCommuteRow row) {
  final minutes = row.minutesLabel;
  if (minutes.isEmpty) {
    return null;
  }
  return Text(
    homiziText(context, minutes),
    style: handoffBody.copyWith(fontWeight: FontWeight.w700),
  );
}

IconTileMeaning _nearbyMeaning(String kind) {
  return switch (kind) {
    'hospital' => IconTileMeaning.safety,
    'supermarket' || 'mall' => IconTileMeaning.alerts,
    'gym' => IconTileMeaning.likes,
    'bus' || 'metro' || 'train' || 'airport' => IconTileMeaning.people,
    _ => IconTileMeaning.location,
  };
}

class _NearbyMap extends ConsumerWidget {
  const _NearbyMap({required this.label, this.latitude, this.longitude});

  final String label;
  final double? latitude;
  final double? longitude;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = ref.watch(appConfigProvider).mapsApiKey.trim();
    final canDraw =
        key.isNotEmpty && latitude != null && longitude != null && kIsWeb;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        key: const Key('nearby-places-map'),
        height: 200,
        width: double.infinity,
        child: canDraw
            ? HtmlElementView.fromTagName(
                tagName: 'div',
                onElementCreated: (element) {
                  mountAreaMap(
                    element,
                    key,
                    latitude!,
                    longitude!,
                    approximateAreaRadiusMeters,
                    showPin: true,
                  );
                },
              )
            : _Fallback(label: label),
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const Key('nearby-map-fallback'),
      color: const Color(0xFFF4F1EA),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_on,
              color: HomiziColors.logoOrange,
              size: 36,
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: HomiziColors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
