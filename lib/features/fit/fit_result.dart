import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/fit/fit_reason.dart';

/// One factor from `flat_fit` or `flatmate_fit`.
class FitFactor {
  const FitFactor({
    required this.key,
    required this.label,
    required this.mine,
    required this.theirs,
    required this.state,
    required this.must,
    required this.inferred,
    required this.learned,
    required this.weight,
    this.credit,
    this.rawMine,
    this.rawTheirs,
    this.flatmate = false,
    this.host = false,
    this.hostRule = false,
    this.gapSide,
  });

  final String key;
  final String label;
  final String mine;
  final String theirs;

  /// `full`, `partial`, `miss`, or `gap`.
  final String state;
  final bool must;
  final bool inferred;

  /// Learned multiplier. 1.0 means nothing was learned.
  final double learned;
  final double weight;
  final double? credit;

  /// The values exactly as the engine returned them (numbers, dates, lists).
  /// [friendlyReason] reads these; [mine] and [theirs] are display text only.
  final Object? rawMine;
  final Object? rawTheirs;

  /// True for a flatmate_fit factor, false for a flat_fit one.
  final bool flatmate;

  /// True for a factor from seeker_fit_reasons_for_host: an owner reading why
  /// a seeker fits their home. [rawMine] is already cut down by the database
  /// to what an owner may see, and [rawTheirs] is the owner's own home value.
  final bool host;

  /// Host rows only: the owner set this rule (household, or pets / non-veg
  /// when the owner said no). Only these are ever called "your rules".
  final bool hostRule;

  /// Host gap rows only: `seeker`, `home`, `both`, `rule` or `unknown`.
  final String? gapSide;

  bool get countsMore => learned > 1.001;

  bool get countsLess => learned < 0.999;

  String? get learnedLine {
    if (countsMore) {
      return 'Matters more to you, going by what you like';
    }
    if (countsLess) {
      return "Matters a little less to you, going by what you've passed on";
    }
    return null;
  }
}

/// The rules-engine result for one home or one flatmate.
class FitResult {
  const FitResult({
    required this.id,
    required this.kind,
    required this.score,
    required this.band,
    required this.estimated,
    required this.missesMust,
    required this.factors,
    this.mySide,
    this.theirSide,
  });

  final String id;

  /// `listing` or `flatmate`.
  final String kind;
  final int? score;
  final String band;
  final bool estimated;
  final bool missesMust;
  final List<FitFactor> factors;
  final int? mySide;
  final int? theirSide;

  bool get hasScore => score != null;

  bool get flatmate => kind == 'flatmate';

  /// An owner's view of a seeker (seeker_fit_reasons_for_host).
  bool get host => kind == 'seeker';

  String get percentLabel {
    final value = score;
    if (value == null) {
      return '';
    }
    return estimated ? '~$value%' : '$value%';
  }

  /// The first must-have the engine scored under half, for example
  /// "Doesn't meet a must-have: no pets allowed". For an owner it is the first
  /// of the owner's own rules the seeker does not meet, whatever the band.
  /// Null when there is none or when the reason is not known.
  String? get mustMissLine {
    if (host) {
      for (final factor in factors) {
        final why = hostRuleMissPhrase(factor);
        if (why != null) {
          return "Doesn't meet one of your rules: $why";
        }
      }
      return null;
    }
    if (!missesMust && band != 'misses_must') {
      return null;
    }
    for (final factor in factors) {
      final why = mustMissPhrase(factor);
      if (why != null) {
        return "Doesn't meet a must-have: $why";
      }
    }
    return null;
  }

  /// One line under the badge: the must-have miss with its reason, else the band.
  String get summaryLine => mustMissLine ?? bandLabel;

  /// Shown under the percent when the number is marked as an estimate.
  String? get estimateNote =>
      estimated ? 'An early number: some answers are still missing.' : null;

  /// Band name. A must-have miss replaces the band.
  String get bandLabel {
    if (missesMust || band == 'misses_must') {
      return host ? 'Misses something they need' : "Doesn't meet a must-have";
    }
    return switch (band) {
      'great' => 'Great match',
      'good' => 'Good match',
      'partial' => 'Partial match',
      'low' => 'Low match',
      _ => 'Not enough answers',
    };
  }
}

/// What `my_learned_weights()` returns for one factor.
class LearnedWeight {
  const LearnedWeight({
    required this.side,
    required this.factor,
    required this.multiplier,
    required this.evidence,
  });

  final String side;
  final String factor;
  final double multiplier;
  final int evidence;

  String get line {
    final change = ((multiplier - 1).abs() * 100).round();
    final how = multiplier > 1.001
        ? 'counts $change% more'
        : multiplier < 0.999
        ? 'counts $change% less'
        : 'counts the same';
    return '${factorLabel(factor)} $how · from $evidence likes and passes';
  }

  String get sideLabel => side == 'flatmate' ? 'Flatmates' : 'Homes';
}

/// Labels from the rules engine. Unknown keys stay readable.
String factorLabel(String key) {
  return switch (key) {
    'budget' => 'Budget',
    'location' => 'Area',
    'commute' => 'Commute',
    'move_in' => 'Move-in',
    'property_type' => 'Type of home',
    'bhk' => 'Size',
    'furnishing' => 'Furnishing',
    'food' => 'Food',
    'pets' => 'Pets',
    'household' => 'House rule',
    'amenities' => 'Amenities',
    'verified' => 'Verified',
    'flatmate_gender' => 'Gender',
    'age' => 'Age',
    'smoking' => 'Smoking',
    'drinking' => 'Drinking',
    'sleep' => 'Sleep',
    'guests' => 'Guests',
    'cleanliness' => 'Tidiness',
    'work_style' => 'Works from',
    'cooking' => 'Cooking',
    'language' => 'Language',
    _ => _title(key),
  };
}

String formatLearnedMultiplier(double value) {
  final text = value.toStringAsFixed(2);
  return text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

/// Band colour from [HomiziColors]. A must-have miss uses the error pair.
({Color background, Color foreground, Color ink}) fitBandColors(FitResult fit) {
  if (fit.missesMust || fit.band == 'misses_must') {
    return (
      background: HomiziColors.error,
      foreground: HomiziColors.onError,
      ink: HomiziColors.error,
    );
  }
  return switch (fit.band) {
    'great' => (
      background: HomiziColors.success,
      foreground: HomiziColors.onSuccess,
      ink: HomiziColors.success,
    ),
    'good' => (
      background: HomiziColors.successWash,
      foreground: HomiziColors.success,
      ink: HomiziColors.success,
    ),
    // Never white on amber: warning ink on its pale wash.
    'partial' => (
      background: HomiziColors.warningWash,
      foreground: HomiziColors.warning,
      ink: HomiziColors.warning,
    ),
    'low' => (
      background: HomiziColors.error,
      foreground: HomiziColors.onError,
      ink: HomiziColors.error,
    ),
    _ => (
      background: HomiziColors.mist,
      foreground: HomiziColors.ink,
      ink: HomiziColors.muted,
    ),
  };
}

IconData factorIcon(String key) {
  return switch (key) {
    'budget' => Icons.currency_rupee,
    'location' => Icons.place_outlined,
    'commute' => Icons.commute_outlined,
    'move_in' => Icons.event_outlined,
    'property_type' => Icons.apartment_outlined,
    'bhk' => Icons.meeting_room_outlined,
    'furnishing' => Icons.chair_outlined,
    'food' => Icons.restaurant_outlined,
    'pets' => Icons.pets_outlined,
    'household' => Icons.home_outlined,
    'amenities' => Icons.checklist_outlined,
    'verified' => Icons.verified_outlined,
    'flatmate_gender' => Icons.person_outline,
    'age' => Icons.cake_outlined,
    'smoking' => Icons.smoke_free,
    'drinking' => Icons.local_bar_outlined,
    'sleep' => Icons.bedtime_outlined,
    'guests' => Icons.groups_outlined,
    'cleanliness' => Icons.cleaning_services_outlined,
    'work_style' => Icons.laptop_outlined,
    'cooking' => Icons.soup_kitchen_outlined,
    'language' => Icons.translate,
    _ => Icons.auto_awesome_outlined,
  };
}

/// Parses one `flat_fit` or `flatmate_fit` row. A row without an id is dropped.
FitResult? fitResultFromRow(Map<dynamic, dynamic> row, {required String kind}) {
  final id = (row['listing_id'] ?? row['user_id'])?.toString().trim() ?? '';
  if (id.isEmpty) {
    return null;
  }
  final factors = _factors(
    row['factors'],
    flatmate: kind == 'flatmate',
    host: kind == 'seeker',
  );
  factors.sort((a, b) {
    final byWeight = b.weight.compareTo(a.weight);
    if (byWeight != 0) {
      return byWeight;
    }
    return a.key.compareTo(b.key);
  });
  return FitResult(
    id: id,
    kind: kind,
    score: _int(row['score']),
    band: _text(row['band']).isEmpty ? 'unknown' : _text(row['band']),
    estimated: row['estimated'] == true,
    missesMust: row['misses_must'] == true,
    factors: factors,
    mySide: _int(row['my_side']),
    theirSide: _int(row['their_side']),
  );
}

List<FitResult> fitResultsFromRpc(Object? raw, {required String kind}) {
  final rows = _rows(raw);
  return [for (final row in rows) ?fitResultFromRow(row, kind: kind)];
}

List<LearnedWeight> learnedWeightsFromRpc(Object? raw) {
  return [
    for (final row in _rows(raw))
      LearnedWeight(
        side: _text(row['side']),
        factor: _text(row['factor']),
        multiplier: _double(row['multiplier']) ?? 1,
        evidence: _int(row['evidence']) ?? 0,
      ),
  ];
}

String fitValueText(String key, Object? value) {
  if (value == null) {
    return 'Not answered';
  }
  if (value is List) {
    if (value.isEmpty) {
      return 'Not answered';
    }
    if (key == 'budget' && value.length >= 2) {
      final low = _int(value[0]);
      final high = _int(value[1]);
      if (low != null && high != null) {
        return '${formatInr(low)} – ${formatInr(high)}';
      }
    }
    return value.map((item) => fitValueText(key, item)).join(', ');
  }
  if (value is num) {
    if (key == 'budget') {
      return formatInr(value.round());
    }
    if (key == 'commute') {
      return '${value.round()} min';
    }
    if (key == 'cleanliness') {
      return '${value.round()} / 5';
    }
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }
  if (value is bool) {
    return value ? 'Yes' : 'No';
  }
  final text = value.toString().trim();
  if (text.isEmpty || text == 'null') {
    return 'Not answered';
  }
  return _human(text);
}

List<FitFactor> _factors(
  Object? raw, {
  bool flatmate = false,
  bool host = false,
}) {
  final decoded = raw is String ? _decode(raw) : raw;
  if (decoded is! List) {
    return [];
  }
  final factors = <FitFactor>[];
  for (final item in decoded) {
    if (item is! Map) {
      continue;
    }
    final key = _text(item['key']);
    if (key.isEmpty) {
      continue;
    }
    factors.add(
      FitFactor(
        key: key,
        label: factorLabel(key),
        mine: fitValueText(key, item['mine']),
        theirs: fitValueText(key, item['theirs']),
        state: _state(item['state']),
        must: item['must'] == true,
        inferred: item['inferred'] == true,
        learned: _double(item['learned']) ?? 1,
        // An owner only gets a coarse tier, never the seeker's exact weight.
        weight: host
            ? switch (_text(item['weight_tier'])) {
                'high' => 30.0,
                'medium' => 14.0,
                _ => 5.0,
              }
            : _double(item['weight']) ?? 0,
        credit: _double(item['credit']),
        rawMine: item['mine'],
        rawTheirs: item['theirs'],
        flatmate: flatmate,
        host: host,
        hostRule: host && item['host_rule'] == true,
        gapSide: host ? _text(item['gap_side']) : null,
      ),
    );
  }
  return factors;
}

String _state(Object? value) {
  final text = _text(value);
  return switch (text) {
    'full' || 'partial' || 'miss' || 'gap' => text,
    _ => 'gap',
  };
}

List<Map<dynamic, dynamic>> _rows(Object? raw) {
  final decoded = raw is String ? _decode(raw) : raw;
  if (decoded is List) {
    return [
      for (final item in decoded)
        if (item is Map) item,
    ];
  }
  if (decoded is Map) {
    return [decoded];
  }
  return const [];
}

Object? _decode(String raw) {
  try {
    return jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

String _text(Object? value) => value is String ? value.trim() : '';

int? _int(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

double? _double(Object? value) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value);
  }
  return null;
}

String _human(String value) {
  final words = value.replaceAll('_', ' ').trim();
  if (words.isEmpty) {
    return 'Not answered';
  }
  return words[0].toUpperCase() + words.substring(1);
}

String _title(String key) {
  final words = key.replaceAll('_', ' ').trim();
  if (words.isEmpty) {
    return key;
  }
  return words[0].toUpperCase() + words.substring(1);
}
