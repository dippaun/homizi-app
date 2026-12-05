/// Human label for a stored occupation or profession wire value.
String humanOccupationLabel(String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return '';
  }
  final key = value.toLowerCase().replaceAll(' ', '_');
  return switch (key) {
    'working_professional' ||
    'working_professionals' ||
    'working' => 'Working professional',
    'student' || 'students' => 'Student',
    'both' => 'Student or professional',
    'actor' || 'actors' => 'Actor',
    'others' || 'other' => 'Other',
    _ =>
      value.contains('_')
          ? value
                .split('_')
                .where((part) => part.isNotEmpty)
                .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
                .join(' ')
          : value,
  };
}

/// Age is omitted when it is missing or zero. Profession uses a human label.
String ageProfessionLine({required int age, required String profession}) {
  final job = humanOccupationLabel(profession);
  final showAge = age > 0;
  if (showAge && job.isNotEmpty) {
    return '$age · $job';
  }
  if (showAge) {
    return '$age';
  }
  return job;
}
