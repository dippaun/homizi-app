import 'dart:convert';

/// Habits the model may suggest. A value outside this list is dropped.
const matchAiHabitValues = <String, List<String>>{
  'smoking': ['no', 'yes', 'occasional'],
  'drinking': ['no', 'yes', 'occasional'],
  'food': ['vegetarian', 'non_vegetarian', 'both'],
  'pets': ['required', 'ok', 'avoid'],
  'schedule': ['early', 'flexible', 'night'],
  'work': ['office', 'hybrid', 'home'],
  'tidy': ['relaxed', 'average', 'tidy'],
  'guests': ['rarely', 'occasionally', 'frequently'],
  'cooking': ['cook_myself', 'shared', 'prefer_not'],
};

/// Fields a prompt may ask the person to fill. Nothing else is shown.
const matchAiMissingFields = <String>[
  'smoking',
  'drinking',
  'food',
  'pets',
  'schedule',
  'work',
  'tidy',
  'guests',
  'cooking',
  'budget',
  'occupancy',
  'location',
  'move_in',
  'gender',
  'property_type',
  'furnishing',
  'commute',
];

const matchAiFieldLabels = <String, String>{
  'smoking': 'Smoking',
  'drinking': 'Drinking',
  'food': 'Food',
  'pets': 'Pets',
  'schedule': 'Sleep schedule',
  'work': 'Work style',
  'tidy': 'Tidiness',
  'guests': 'Guests',
  'cooking': 'Cooking',
  'budget': 'Budget',
  'occupancy': 'Occupancy',
  'location': 'Location',
  'move_in': 'Move-in date',
  'gender': 'Gender',
  'property_type': 'Property type',
  'furnishing': 'Furnishing',
  'commute': 'Commute from office',
};

/// Minimum confidence before a bio suggestion is shown.
const matchAiMinConfidence = 0.6;

/// One habit the model read out of free text. It is not an answer.
class MatchAiInferred {
  const MatchAiInferred({
    required this.field,
    required this.value,
    required this.confidence,
    required this.quote,
  });

  final String field;
  final String value;
  final double confidence;
  final String quote;

  String get label {
    final name = matchAiFieldLabels[field] ?? field;
    return '$name: ${matchAiValueLabel(field, value)}';
  }
}

/// Cached picture of one signed-in person. The match percent never reads it.
class MatchAiProfile {
  const MatchAiProfile({
    required this.userId,
    required this.answersHash,
    required this.answered,
    required this.missing,
    required this.inferred,
    required this.rankHints,
    this.summary = '',
  });

  final String userId;
  final String answersHash;
  final Map<String, String> answered;
  final List<String> missing;
  final List<MatchAiInferred> inferred;
  final List<String> rankHints;
  final String summary;

  bool get hasPrompts => missing.isNotEmpty || inferred.isNotEmpty;
}

/// One nearby place that was actually saved or measured.
class MatchAiNearby {
  const MatchAiNearby({
    required this.kind,
    required this.name,
    this.km,
    this.minutes,
  });

  final String kind;
  final String name;
  final double? km;
  final int? minutes;
}

/// Office and commute facts. [officeLabel] is null when none is saved.
class MatchAiPlace {
  const MatchAiPlace({
    this.officeLabel,
    this.maxCommuteMinutes,
    this.transport,
    this.commuteLabel,
    this.commuteMinutes,
    this.nearby = const [],
  });

  final String? officeLabel;
  final int? maxCommuteMinutes;
  final String? transport;
  final String? commuteLabel;
  final int? commuteMinutes;
  final List<MatchAiNearby> nearby;

  bool get hasOffice {
    final label = officeLabel?.trim() ?? '';
    return label.length >= 2;
  }

  bool get hasCommute {
    final label = commuteLabel?.trim() ?? '';
    if (label.isEmpty || label == 'Distance unavailable') {
      return commuteMinutes != null && commuteMinutes! > 0;
    }
    return true;
  }
}

class MatchAiFactor {
  const MatchAiFactor({
    required this.id,
    required this.label,
    required this.points,
    required this.maxPoints,
    required this.matched,
    required this.detail,
    this.gap = 'none',
  });

  final String id;
  final String label;
  final int points;
  final int maxPoints;
  final bool matched;
  final String detail;
  final String gap;

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'label': label,
      'points': points,
      'max': maxPoints,
      'matched': matched,
      'detail': detail,
      'gap': gap,
    };
  }
}

/// What one opened match sends. The percent is copied, never recomputed.
class MatchAiRequest {
  const MatchAiRequest({
    required this.targetKind,
    required this.targetId,
    required this.viewer,
    required this.viewerBio,
    required this.other,
    required this.otherText,
    required this.factors,
    this.shownPercent,
    this.place,
  });

  final String targetKind;
  final String targetId;
  final Map<String, String> viewer;
  final String viewerBio;
  final Map<String, String> other;
  final String otherText;
  final List<MatchAiFactor> factors;
  final int? shownPercent;
  final MatchAiPlace? place;

  String get answersHash => matchAiAnswersHash(
    answered: viewer,
    bio: viewerBio,
    other: other,
    otherText: otherText,
    factors: factors,
    place: place,
    shownPercent: shownPercent,
  );

  String get cacheKey => '$targetKind|$targetId|$answersHash';

  Map<String, Object?> toJson() {
    final savedPlace = place;
    return {
      'mode': 'explain',
      'target_kind': targetKind,
      'target_id': targetId,
      'viewer': viewer,
      'viewer_bio': viewerBio,
      'other': other,
      'other_text': otherText,
      'factors': [for (final factor in factors) factor.toJson()],
      if (shownPercent != null) 'shown_percent': shownPercent,
      if (savedPlace != null) 'place': _placeJson(savedPlace),
    };
  }

  @override
  bool operator ==(Object other) {
    return other is MatchAiRequest && other.cacheKey == cacheKey;
  }

  @override
  int get hashCode => cacheKey.hashCode;
}

class MatchAiInsight {
  const MatchAiInsight({
    required this.explanation,
    required this.placeLine,
    required this.inferred,
    required this.missing,
  });

  final String explanation;
  final String placeLine;
  final List<MatchAiInferred> inferred;
  final List<String> missing;

  bool get hasExplanation => explanation.trim().isNotEmpty;
}

Map<String, Object?> _placeJson(MatchAiPlace place) {
  return {
    if (place.hasOffice) 'office_label': place.officeLabel!.trim(),
    if (place.maxCommuteMinutes != null)
      'max_commute_minutes': place.maxCommuteMinutes,
    if ((place.transport ?? '').trim().isNotEmpty)
      'transport': place.transport!.trim(),
    if (place.hasCommute) ...{
      if ((place.commuteLabel ?? '').trim().isNotEmpty &&
          place.commuteLabel!.trim() != 'Distance unavailable')
        'commute_label': place.commuteLabel!.trim(),
      if (place.commuteMinutes != null && place.commuteMinutes! > 0)
        'commute_minutes': place.commuteMinutes,
    },
    'nearby': [
      for (final row in place.nearby)
        if (row.name.trim().isNotEmpty)
          {
            'kind': row.kind,
            'name': row.name.trim(),
            if (row.km != null && row.km! >= 0) 'km': row.km,
            if (row.minutes != null && row.minutes! > 0) 'minutes': row.minutes,
          },
    ],
  };
}

/// Stable cache key. The same answers always hash the same.
String matchAiAnswersHash({
  required Map<String, String> answered,
  String bio = '',
  Map<String, String> other = const {},
  String otherText = '',
  List<MatchAiFactor> factors = const [],
  MatchAiPlace? place,
  int? shownPercent,
  String office = '',
}) {
  final lines = <String>[
    'v1',
    bio.trim(),
    office.trim(),
    'answered',
    ..._pairs(answered),
    'other',
    otherText.trim(),
    ..._pairs(other),
    'factors',
    for (final factor in factors)
      '${factor.id}|${factor.points}|${factor.maxPoints}|${factor.matched}|${factor.gap}|${factor.detail.trim()}',
    'percent',
    shownPercent?.toString() ?? '',
    'place',
    place?.officeLabel?.trim() ?? '',
    place?.commuteLabel?.trim() ?? '',
    place?.commuteMinutes?.toString() ?? '',
    for (final row in place?.nearby ?? const <MatchAiNearby>[])
      '${row.kind}|${row.name.trim()}|${row.km ?? ''}|${row.minutes ?? ''}',
  ];
  return fnv1a64(lines.join('\n'));
}

List<String> _pairs(Map<String, String> values) {
  final keys = values.keys.toList()..sort();
  return [
    for (final key in keys)
      if (values[key]!.trim().isNotEmpty) '$key=${values[key]!.trim()}',
  ];
}

/// FNV-1a 64-bit over UTF-8. Matches the edge function.
String fnv1a64(String input) {
  final mask = BigInt.parse('ffffffffffffffff', radix: 16);
  var hash = BigInt.parse('cbf29ce484222325', radix: 16);
  final prime = BigInt.parse('100000001b3', radix: 16);
  for (final byte in utf8.encode(input)) {
    hash = (hash ^ BigInt.from(byte)) & mask;
    hash = (hash * prime) & mask;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

String matchAiValueLabel(String field, String value) {
  return switch ('$field:$value') {
    'smoking:no' => 'Non-smoker',
    'smoking:yes' => 'Smokes',
    'smoking:occasional' => 'Smokes sometimes',
    'drinking:no' => 'Does not drink',
    'drinking:yes' => 'Drinks',
    'drinking:occasional' => 'Drinks sometimes',
    'food:vegetarian' => 'Vegetarian',
    'food:non_vegetarian' => 'Non-vegetarian',
    'food:both' => 'Both veg and non-veg',
    'pets:required' => 'Has pets',
    'pets:ok' => 'Pets are fine',
    'pets:avoid' => 'No pets',
    'schedule:early' => 'Early sleeper',
    'schedule:flexible' => 'Flexible schedule',
    'schedule:night' => 'Night owl',
    'work:office' => 'Works from office',
    'work:hybrid' => 'Hybrid work',
    'work:home' => 'Works from home',
    'tidy:relaxed' => 'Relaxed about tidiness',
    'tidy:average' => 'Average tidiness',
    'tidy:tidy' => 'Keeps things tidy',
    'guests:rarely' => 'Rare guests',
    'guests:occasionally' => 'Occasional guests',
    'guests:frequently' => 'Frequent guests',
    'cooking:cook_myself' => 'Cooks',
    'cooking:shared' => 'Shared cooking',
    'cooking:prefer_not' => 'Prefers not to cook',
    _ => value,
  };
}

/// Drops anything the model was not allowed to say.
MatchAiProfile? sanitizeMatchAiProfile({
  required String userId,
  required String answersHash,
  required Map<String, String> answered,
  required String bio,
  required Object? raw,
}) {
  if (raw is! Map) {
    return null;
  }
  final known = _cleanAnswered(answered);
  final inferred = _inferred(raw['inferred'], bio: bio, answered: known);
  final missing = _missing(raw['missing'], answered: known);
  final hints = _hints(raw['rank_hints'], answered: known);
  final summary = _sentences(raw['summary'], maxSentences: 2, maxChars: 320);
  if (inferred.isEmpty && missing.isEmpty && hints.isEmpty && summary.isEmpty) {
    return MatchAiProfile(
      userId: userId,
      answersHash: answersHash,
      answered: known,
      missing: const [],
      inferred: const [],
      rankHints: const [],
    );
  }
  return MatchAiProfile(
    userId: userId,
    answersHash: answersHash,
    answered: known,
    missing: missing,
    inferred: inferred,
    rankHints: hints,
    summary: summary,
  );
}

MatchAiInsight? sanitizeMatchAiInsight({
  required Object? raw,
  required String bio,
  required Map<String, String> answered,
  required bool hasOffice,
  required bool hasCommute,
  required List<MatchAiNearby> nearby,
  String commuteText = '',
}) {
  if (raw is! Map) {
    return null;
  }
  final known = _cleanAnswered(answered);
  final placeLine = hasOffice
      ? _groundedPlaceLine(
          _sentences(raw['place_line'], maxSentences: 2, maxChars: 280),
          hasCommute: hasCommute,
          nearby: nearby,
          commuteText: commuteText,
        )
      : '';
  return MatchAiInsight(
    explanation: _sentences(raw['explanation'], maxSentences: 3, maxChars: 600),
    placeLine: placeLine,
    inferred: _inferred(raw['inferred'], bio: bio, answered: known),
    missing: _missing(raw['missing'], answered: known),
  );
}

Map<String, String> _cleanAnswered(Map<String, String> answered) {
  final out = <String, String>{};
  for (final entry in answered.entries) {
    final value = entry.value.trim();
    if (value.isEmpty || value == 'undisclosed') {
      continue;
    }
    out[entry.key] = value;
  }
  return out;
}

List<MatchAiInferred> _inferred(
  Object? raw, {
  required String bio,
  required Map<String, String> answered,
}) {
  if (raw is! List) {
    return const [];
  }
  final text = bio.trim().toLowerCase();
  final rows = <MatchAiInferred>[];
  final seen = <String>{};
  for (final item in raw) {
    if (item is! Map) {
      continue;
    }
    final field = item['field']?.toString().trim() ?? '';
    final value = item['value']?.toString().trim() ?? '';
    final quote = item['quote']?.toString().trim() ?? '';
    final confidence = _confidence(item['confidence']);
    final allowed = matchAiHabitValues[field];
    if (allowed == null || !allowed.contains(value)) {
      continue;
    }
    if (answered.containsKey(field)) {
      continue;
    }
    if (confidence < matchAiMinConfidence || quote.length < 3) {
      continue;
    }
    if (!text.contains(quote.toLowerCase())) {
      continue;
    }
    if (!seen.add(field)) {
      continue;
    }
    rows.add(
      MatchAiInferred(
        field: field,
        value: value,
        confidence: confidence,
        quote: quote,
      ),
    );
    if (rows.length == 4) {
      break;
    }
  }
  return rows;
}

List<String> _missing(Object? raw, {required Map<String, String> answered}) {
  if (raw is! List) {
    return const [];
  }
  final rows = <String>[];
  for (final item in raw) {
    final field = item?.toString().trim() ?? '';
    if (!matchAiMissingFields.contains(field) || answered.containsKey(field)) {
      continue;
    }
    if (rows.contains(field)) {
      continue;
    }
    rows.add(field);
    if (rows.length == 3) {
      break;
    }
  }
  return rows;
}

List<String> _hints(Object? raw, {required Map<String, String> answered}) {
  if (raw is! List) {
    return const [];
  }
  final rows = <String>[];
  for (final item in raw) {
    final field = item?.toString().trim() ?? '';
    if (!answered.containsKey(field) || rows.contains(field)) {
      continue;
    }
    rows.add(field);
    if (rows.length == 6) {
      break;
    }
  }
  return rows;
}

double _confidence(Object? raw) {
  if (raw is num) {
    return raw.toDouble();
  }
  return double.tryParse(raw?.toString() ?? '') ?? 0;
}

String _sentences(
  Object? raw, {
  required int maxSentences,
  required int maxChars,
}) {
  final text = raw?.toString().trim() ?? '';
  if (text.isEmpty) {
    return '';
  }
  final parts = text
      .split(RegExp(r'(?<=[.!?])\s+'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .take(maxSentences)
      .join(' ');
  if (parts.length <= maxChars) {
    return parts;
  }
  return parts.substring(0, maxChars).trim();
}

/// A commute sentence may only repeat numbers that were measured.
String _groundedPlaceLine(
  String line, {
  required bool hasCommute,
  required List<MatchAiNearby> nearby,
  required String commuteText,
}) {
  if (line.isEmpty) {
    return '';
  }
  final claims = RegExp(
    r'\d+(?:\.\d+)?\s*(?:min|km|minute|kilomet)',
    caseSensitive: false,
  ).allMatches(line);
  for (final claim in claims) {
    final number = RegExp(
      r'\d+(?:\.\d+)?',
    ).firstMatch(claim.group(0)!)!.group(0)!;
    final inNearby = nearby.any((row) {
      final km = row.km?.toString() ?? '';
      final minutes = row.minutes?.toString() ?? '';
      return km.startsWith(number) || minutes == number;
    });
    final inCommute = hasCommute && commuteText.contains(number);
    if (!inNearby && !inCommute) {
      return '';
    }
  }
  return line;
}

/// Higher means a better tie. Zero when there is no profile or no overlap.
int aiTieBreakScore({
  required MatchAiProfile? profile,
  required Map<String, String> candidate,
}) {
  if (profile == null || profile.rankHints.isEmpty) {
    return 0;
  }
  var total = 0;
  final hints = profile.rankHints;
  for (var i = 0; i < hints.length; i++) {
    final key = hints[i];
    final want = profile.answered[key];
    final got = candidate[key];
    if (want == null || got == null) {
      continue;
    }
    if (matchAiValuesAgree(key, want, got)) {
      total += hints.length - i;
    }
  }
  return total;
}

/// Sort by the rule-based percent, then the AI tie, then [fallback].
int compareScoreThenAi({
  required int scoreA,
  required int scoreB,
  required int tieA,
  required int tieB,
  required int Function() fallback,
}) {
  final byScore = scoreB.compareTo(scoreA);
  if (byScore != 0) {
    return byScore;
  }
  final byTie = tieB.compareTo(tieA);
  if (byTie != 0) {
    return byTie;
  }
  return fallback();
}

bool matchAiValuesAgree(String key, String want, String got) {
  final left = want.trim().toLowerCase();
  final right = got.trim().toLowerCase();
  if (left.isEmpty || right.isEmpty || left == 'undisclosed' || left == 'any') {
    return false;
  }
  if (key == 'budget') {
    return _budgetOverlaps(left, right);
  }
  if (key == 'city' || key == 'location') {
    return left == right;
  }
  if (left == right) {
    return true;
  }
  const groups = <List<String>>[
    ['no', 'never', 'non_smoker', 'non-smoker'],
    ['yes', 'regularly', 'smokes'],
    ['occasional', 'sometimes'],
    ['vegetarian', 'veg', 'veg_only'],
    ['non_vegetarian', 'non_veg', 'non-veg'],
    ['both', 'any_food'],
    ['avoid', 'none', 'not_allowed'],
    ['required', 'has'],
    ['ok', 'allowed'],
    ['single', 'solo'],
    ['shared', 'shared_room'],
    ['early'],
    ['night'],
    ['flexible'],
    ['home', 'wfh'],
    ['office'],
    ['hybrid'],
  ];
  for (final group in groups) {
    if (group.contains(left) && group.contains(right)) {
      return true;
    }
  }
  return false;
}

bool _budgetOverlaps(String want, String got) {
  final wantRange = _range(want);
  final gotRange = _range(got);
  if (wantRange == null || gotRange == null) {
    return false;
  }
  return wantRange.$1 <= gotRange.$2 && gotRange.$1 <= wantRange.$2;
}

(int, int)? _range(String raw) {
  final numbers = RegExp(r'\d+')
      .allMatches(raw.replaceAll(',', ''))
      .map((match) => int.tryParse(match.group(0)!))
      .whereType<int>()
      .toList();
  if (numbers.isEmpty) {
    return null;
  }
  if (numbers.length == 1) {
    return (numbers.first, numbers.first);
  }
  final low = numbers.first < numbers.last ? numbers.first : numbers.last;
  final high = numbers.first > numbers.last ? numbers.first : numbers.last;
  return (low, high);
}

/// Prompts still worth showing after the person filled a field locally.
List<String> openMatchAiMissing(
  MatchAiProfile? profile,
  Map<String, String> answeredNow,
) {
  if (profile == null) {
    return const [];
  }
  final known = _cleanAnswered(answeredNow);
  return [
    for (final field in profile.missing)
      if (!known.containsKey(field)) field,
  ];
}

List<MatchAiInferred> openMatchAiInferred(
  MatchAiProfile? profile,
  Map<String, String> answeredNow,
) {
  if (profile == null) {
    return const [];
  }
  final known = _cleanAnswered(answeredNow);
  return [
    for (final item in profile.inferred)
      if (!known.containsKey(item.field)) item,
  ];
}
