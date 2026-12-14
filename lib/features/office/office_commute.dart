import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/location/google_maps_provider.dart'
    show jsMatrixMode;
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/maps_js.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/office/office_location.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Commute from the person's saved office or college to one home.
///
/// The estimate comes from the database (commute_to_my_office), from the
/// same formula the Commute factor of the match % uses, so it shows on the
/// very first card without waiting for Google. A Google time measured once
/// and cached in the database replaces it.
class OfficeCommute {
  const OfficeCommute({
    this.km,
    this.estimatedMinutes,
    this.measuredMinutes,
    this.measuredMeters,
    this.transportMode,
    this.withinLimit,
  });

  factory OfficeCommute.fromRow(Map<String, dynamic> row) {
    int? whole(Object? value) => value is num ? value.round() : null;
    return OfficeCommute(
      km: (row['km'] as num?)?.toDouble(),
      estimatedMinutes: whole(row['estimated_minutes']),
      measuredMinutes: whole(row['measured_minutes']),
      measuredMeters: whole(row['measured_meters']),
      transportMode: row['transport_mode']?.toString(),
      withinLimit: row['within_limit'] as bool?,
    );
  }

  final double? km;
  final int? estimatedMinutes;
  final int? measuredMinutes;
  final int? measuredMeters;
  final String? transportMode;
  final bool? withinLimit;

  bool get measured => measuredMinutes != null;

  OfficeCommute withMeasured(int minutes, int meters, int? limit) {
    return OfficeCommute(
      km: km,
      estimatedMinutes: estimatedMinutes,
      measuredMinutes: minutes,
      measuredMeters: meters,
      transportMode: transportMode,
      withinLimit: limit == null ? withinLimit : minutes <= limit,
    );
  }

  /// "4.2 km · ~18 min", or null when either end has no location.
  String? get label {
    final minutes = measuredMinutes ?? estimatedMinutes;
    final meters = measuredMeters;
    final distance = meters != null ? meters / 1000 : km;
    if (minutes == null || distance == null) {
      return null;
    }
    return '${commuteKmLabel(distance)} km · ~$minutes min';
  }
}

String commuteKmLabel(double km) {
  if (km < 10) {
    return km.toStringAsFixed(1);
  }
  return km.round().toString();
}

IconData commuteModeIcon(String? mode) => switch (mode) {
  'car' => Icons.directions_car_filled_rounded,
  'public_transport' => Icons.directions_transit_filled_rounded,
  'walk' => Icons.directions_walk_rounded,
  _ => Icons.two_wheeler_rounded,
};

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

/// One request per page of cards: card widgets ask for their home, the
/// asks are batched, and Google refines only the homes asked for (the cards
/// on screen), up to 25 per Distance Matrix request, each saved once.
class OfficeCommutes extends Notifier<Map<String, OfficeCommute>> {
  final _asked = <String>{};
  final _queue = <String, Listing>{};
  final _measuring = <String>{};
  Timer? _timer;

  @override
  Map<String, OfficeCommute> build() {
    ref.watch(officeRevisionProvider);
    _asked.clear();
    _queue.clear();
    _measuring.clear();
    _timer?.cancel();
    _timer = null;
    ref.onDispose(() => _timer?.cancel());
    return const {};
  }

  SupabaseClient? get _client {
    try {
      final client = Supabase.instance.client;
      return client.auth.currentUser == null ? null : client;
    } on Object {
      return null;
    }
  }

  /// Called by a card while it is on screen. Cheap and idempotent.
  void want(Listing listing) {
    if (!_uuid.hasMatch(listing.id) || !_asked.add(listing.id)) {
      return;
    }
    _queue[listing.id] = listing;
    _timer ??= Timer(const Duration(milliseconds: 150), () {
      unawaited(_flush());
    });
  }

  Future<void> _flush() async {
    _timer = null;
    final batch = Map<String, Listing>.of(_queue);
    _queue.clear();
    final client = _client;
    if (batch.isEmpty || client == null) {
      return;
    }
    final found = <String, OfficeCommute>{};
    try {
      final rows = await client.rpc<dynamic>(
        'commute_to_my_office',
        params: {'p_listing_ids': batch.keys.toList()},
      );
      if (rows is List) {
        for (final row in rows) {
          if (row is Map && row['listing_id'] != null) {
            found[row['listing_id'].toString()] = OfficeCommute.fromRow(
              Map<String, dynamic>.from(row),
            );
          }
        }
      }
    } on Object catch (error) {
      debugPrint('commute_to_my_office: $error');
      return;
    }
    if (found.isEmpty) {
      return;
    }
    state = {...state, ...found};
    await _refine(batch, found);
  }

  Future<void> _refine(
    Map<String, Listing> batch,
    Map<String, OfficeCommute> found,
  ) async {
    if (!kIsWeb) {
      return;
    }
    final key = ref.read(appConfigProvider).mapsApiKey.trim();
    if (key.isEmpty) {
      return;
    }
    OfficeLocation? office;
    try {
      office = await ref.read(savedOfficeProvider.future);
    } on Object {
      return;
    }
    if (office == null || !office.hasCoordinates) {
      return;
    }
    final todo = <Listing>[
      for (final entry in found.entries)
        if (!entry.value.measured &&
            entry.value.estimatedMinutes != null &&
            !_measuring.contains(entry.key) &&
            batch[entry.key]?.approxLatitude != null &&
            batch[entry.key]?.approxLongitude != null)
          batch[entry.key]!,
    ];
    for (var start = 0; start < todo.length; start += 25) {
      final chunk = todo.sublist(start, math.min(start + 25, todo.length));
      _measuring.addAll(chunk.map((listing) => listing.id));
      List<JsDistanceLeg>? legs;
      try {
        legs = await jsMeasureDistances(
          apiKey: key,
          latitude: office.latitude!,
          longitude: office.longitude!,
          destinations: [
            for (final listing in chunk)
              GeoFix(
                latitude: listing.approxLatitude!,
                longitude: listing.approxLongitude!,
              ),
          ],
          travelMode: jsMatrixMode(office.transport),
        );
      } on Object {
        legs = null;
      }
      if (legs == null || legs.length != chunk.length) {
        continue;
      }
      final next = {...state};
      for (var i = 0; i < chunk.length; i++) {
        final seconds = legs[i].seconds;
        final meters = legs[i].meters;
        final current = next[chunk[i].id];
        if (seconds == null || meters == null || current == null) {
          continue;
        }
        final minutes = math.max(1, (seconds / 60).round());
        if (minutes > 600 || meters < 1 || meters > 400000) {
          continue;
        }
        next[chunk[i].id] = current.withMeasured(
          minutes,
          meters,
          office.maxCommuteMinutes,
        );
        unawaited(_save(chunk[i].id, minutes, meters));
      }
      state = next;
    }
  }

  Future<void> _save(String listingId, int minutes, int meters) async {
    try {
      await _client?.rpc<dynamic>(
        'save_measured_commute',
        params: {
          'p_listing_id': listingId,
          'p_minutes': minutes,
          'p_meters': meters,
        },
      );
    } on Object catch (error) {
      debugPrint('save_measured_commute: $error');
    }
  }
}

final officeCommuteProvider =
    NotifierProvider<OfficeCommutes, Map<String, OfficeCommute>>(
      OfficeCommutes.new,
    );

/// "4.2 km · ~18 min" from the person's office to this home, on any card.
/// Hidden until there is a value; a Google time fades in over the estimate.
class OfficeCommuteLine extends ConsumerWidget {
  const OfficeCommuteLine({
    required this.listing,
    this.compact = false,
    super.key,
  });

  final Listing listing;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(officeCommuteProvider.notifier).want(listing);
    final commute = ref.watch(
      officeCommuteProvider.select((all) => all[listing.id]),
    );
    final label = commute?.label;
    final within = commute?.withinLimit;
    final tint = within == false
        ? HomiziColors.logoOrange
        : HomiziColors.success;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: label == null
          ? const SizedBox.shrink()
          : Padding(
              key: ValueKey('$label-${commute?.measured}'),
              padding: EdgeInsets.only(top: compact ? 4 : 6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Row(
                    key: Key('office-commute-${listing.id}'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        commuteModeIcon(commute?.transportMode),
                        size: 15,
                        color: tint,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: HomiziColors.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: compact ? 12 : 13,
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
