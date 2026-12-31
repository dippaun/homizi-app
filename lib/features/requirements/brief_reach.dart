import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// How many owners and brokers a brief reaches (`brief_reach`): [matching]
/// have a live home or service area that fits it, out of [total] who list
/// in the brief's city.
class BriefReach {
  const BriefReach({required this.matching, required this.total});

  final int matching;
  final int total;

  /// Share of the city's owners and brokers that fit, 0 to 100.
  int get percent {
    if (total <= 0) {
      return 0;
    }
    return (matching * 100 / total).round().clamp(0, 100);
  }
}

/// The key for [briefReachProvider]: the brief's answers that the server
/// counts by. Empty when there is no city yet.
String briefReachKey({
  required String city,
  required List<String> localities,
  required List<String> propertyTypes,
  required int? budgetMin,
  required int? budgetMax,
}) {
  final place = city.trim();
  if (place.isEmpty) {
    return '';
  }
  return jsonEncode({
    'p_city': place,
    'p_localities': localities,
    'p_property_types': propertyTypes,
    'p_budget_min': budgetMin,
    'p_budget_max': budgetMax,
  });
}

/// The real reach of a brief. Null in demo mode, signed out, without a
/// city, or before `brief_reach` is on the database: then no number shows.
final briefReachProvider = FutureProvider.autoDispose
    .family<BriefReach?, String>((ref, key) async {
      final config = ref.watch(appConfigProvider);
      final self = ref.watch(sessionProvider).userId;
      if (key.isEmpty ||
          !config.connectsToSupabase ||
          ref.watch(forceDemoModeProvider) ||
          self == null ||
          !isUuid(self)) {
        return null;
      }
      final params = Map<String, dynamic>.from(jsonDecode(key) as Map);
      return loadBriefReach(Supabase.instance.client, params);
    });

/// Calls `brief_reach`. Any failure (a missing function included) is null.
Future<BriefReach?> loadBriefReach(
  SupabaseClient client,
  Map<String, dynamic> params,
) async {
  try {
    final raw = await client.rpc<dynamic>('brief_reach', params: params);
    final row = raw is List && raw.isNotEmpty && raw.first is Map
        ? Map<String, dynamic>.from(raw.first as Map)
        : raw is Map
        ? Map<String, dynamic>.from(raw)
        : null;
    if (row == null) {
      return null;
    }
    int count(Object? value) => value is num ? value.round() : 0;
    final total = count(row['total']);
    if (total <= 0) {
      return null;
    }
    return BriefReach(matching: count(row['matching']), total: total);
  } on Object {
    return null;
  }
}

/// The city part of a place name: "Pune, Maharashtra" is "Pune".
String briefCityName(String city) => city.split(',').first.trim();

/// The most popular localities of [city] from `public.localities`, at most
/// six, as on the canvas. Empty when the city is unknown or has none.
final briefAreasProvider = FutureProvider.autoDispose
    .family<List<String>, String>((ref, city) async {
      final place = briefCityName(city);
      if (place.isEmpty) {
        return const [];
      }
      final gateway = ref.watch(exploreGatewayProvider);
      try {
        var rows = await gateway.localities(city: place);
        if (rows.isEmpty) {
          final all = await gateway.localities();
          rows = [
            for (final row in all)
              if (row.city.trim().toLowerCase() == place.toLowerCase()) row,
          ];
        }
        final sorted = [...rows]
          ..sort((a, b) => b.popularity.compareTo(a.popularity));
        final names = <String>[];
        for (final row in sorted) {
          final name = row.name.trim();
          if (name.isNotEmpty && !names.contains(name)) {
            names.add(name);
          }
          if (names.length == 6) {
            break;
          }
        }
        return names;
      } on Object {
        return const [];
      }
    });

/// Cities that have localities on file, busiest first. The Where section
/// offers these when the member's city is not known yet.
final briefCitiesProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  final gateway = ref.watch(exploreGatewayProvider);
  try {
    final rows = [...await gateway.localities()]
      ..sort((a, b) => b.popularity.compareTo(a.popularity));
    final cities = <String>[];
    for (final row in rows) {
      final city = row.city.trim();
      if (city.isNotEmpty && !cities.contains(city)) {
        cities.add(city);
      }
    }
    return cities;
  } on Object {
    return const [];
  }
});
