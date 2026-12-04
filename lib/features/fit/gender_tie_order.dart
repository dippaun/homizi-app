/// Stable deck order after `flatmate_fit`.
///
/// Engine scores decide the order. When two engine scores are equal, the
/// viewer's preferred gender comes first. If the preference is any or same as
/// me, the viewer's own gender comes first. A missing engine score sorts last
/// and does not reshuffle people whose engine score is still loading when both
/// sides are missing: those keep the order they already had.
library;

int genderTieRank({
  required String preference,
  required String ownGender,
  required String? personGender,
}) {
  final wanted = _normalizePreference(preference);
  final own = _normalizePerson(ownGender);
  final person = _normalizePerson(personGender);
  if (wanted == 'women') {
    return person == 'woman' ? 0 : 1;
  }
  if (wanted == 'men') {
    return person == 'man' ? 0 : 1;
  }
  // any, or same as me: own gender first when it is known.
  if (own == null || person == null) {
    return 0;
  }
  return person == own ? 0 : 1;
}

List<T> stableEngineGenderOrder<T>({
  required List<T> items,
  required int? Function(T item) engineScore,
  required int Function(T item) genderRank,
}) {
  final indexed = <(int, T)>[
    for (var index = 0; index < items.length; index++) (index, items[index]),
  ];
  indexed.sort((left, right) {
    final leftScore = engineScore(left.$2);
    final rightScore = engineScore(right.$2);
    if (leftScore == null && rightScore == null) {
      return left.$1.compareTo(right.$1);
    }
    if (leftScore == null) {
      return 1;
    }
    if (rightScore == null) {
      return -1;
    }
    final byScore = rightScore.compareTo(leftScore);
    if (byScore != 0) {
      return byScore;
    }
    final byGender = genderRank(left.$2).compareTo(genderRank(right.$2));
    if (byGender != 0) {
      return byGender;
    }
    return left.$1.compareTo(right.$1);
  });
  return [for (final entry in indexed) entry.$2];
}

String _normalizePreference(String raw) {
  final value = raw.trim().toLowerCase();
  return switch (value) {
    'women' || 'woman' || 'female' => 'women',
    'men' || 'man' || 'male' => 'men',
    'same' || 'same as me' => 'same',
    _ => 'any',
  };
}

String? _normalizePerson(String? raw) {
  final value = (raw ?? '').trim().toLowerCase();
  return switch (value) {
    'woman' || 'women' || 'female' => 'woman',
    'man' || 'men' || 'male' => 'man',
    _ => null,
  };
}
