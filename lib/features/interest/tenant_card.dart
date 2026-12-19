import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/features/trust/user_badges.dart';

/// A personality card a host reviews. Age is a range the person chose.
/// It is not a date of birth and it is not a match score.
class TenantCard {
  const TenantCard({
    required this.userId,
    required this.name,
    required this.occupation,
    required this.about,
    required this.city,
    this.ageRange = '',
    this.lifestyle = const [],
    this.budgetMinInr,
    this.budgetMaxInr,
    this.moveInIso,
    this.photoRef,
    this.trust = const UserBadges(),
  });

  final String userId;
  final String name;
  final String occupation;
  final String about;
  final String city;
  final String ageRange;
  final List<String> lifestyle;
  final int? budgetMinInr;
  final int? budgetMaxInr;
  final String? moveInIso;
  final String? photoRef;
  final UserBadges trust;

  String get budgetLabel {
    final min = budgetMinInr;
    final max = budgetMaxInr;
    if (min == null && max == null) {
      return 'Budget not set';
    }
    if (min != null && max != null) {
      return '${formatInr(min)}–${formatInr(max)}';
    }
    if (max != null) {
      return 'Up to ${formatInr(max)}';
    }
    return 'From ${formatInr(min!)}';
  }

  String get moveInLabel => moveInDayLabel(moveInIso);
}

/// `Move-in 1 Dec 2026` from a stored `YYYY-MM-DD` (a timestamp's day part
/// is used). Anything unreadable reads `Move-in flexible`, never a raw date.
String moveInDayLabel(String? stored) {
  final raw = (stored ?? '').trim();
  final day = parseHomiziDay(raw.length > 10 ? raw.substring(0, 10) : raw);
  if (day == null) {
    return 'Move-in flexible';
  }
  return 'Move-in ${formatHomiziDay(day)}';
}

TenantCard tenantCardFromRows({
  required Map<String, dynamic> profile,
  required Map<String, dynamic> requirement,
  UserBadges trust = const UserBadges(),
}) {
  final lifestyle = requirement['lifestyle'];
  return TenantCard(
    userId: profile['user_id']?.toString() ?? '',
    // `member_profile` columns: public_name, occupation_type, about.
    name: _text(profile['public_name'] ?? profile['display_name'], ''),
    occupation: _spoken(
      _text(profile['occupation_type'] ?? profile['occupation'], ''),
    ),
    about: _text(profile['about'] ?? profile['public_bio'], ''),
    city: _text(requirement['city'], ''),
    ageRange: _text(profile['age_range'], ''),
    lifestyle: [
      for (final item in (lifestyle is List ? lifestyle : const []))
        item.toString(),
    ],
    budgetMinInr: _int(requirement['budget_min_inr']),
    budgetMaxInr: _int(requirement['budget_max_inr']),
    moveInIso: requirement['move_in_date']?.toString(),
    photoRef: _text(profile['avatar_path'], ''),
    trust: trust,
  );
}

/// `working_professional` to "Working professional".
String _spoken(String value) {
  final text = value.replaceAll('_', ' ').trim();
  return text.isEmpty ? '' : '${text[0].toUpperCase()}${text.substring(1)}';
}

String _text(Object? value, String fallback) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return fallback;
}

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
