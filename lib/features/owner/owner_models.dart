import 'package:homizi/features/owner/tenant_name.dart';

/// One owned listing row for the dashboard. Counts come from the server.
class OwnerListing {
  const OwnerListing({
    required this.id,
    required this.title,
    required this.locality,
    required this.city,
    required this.rentInr,
    required this.status,
    required this.chip,
    required this.views,
    required this.saves,
    required this.interests,
    required this.visitRequests,
    this.publishedUntil,
    this.propertyType = '',
    this.furnishing = '',
    this.availableFrom,
    this.publishedAt,
    this.photoCount,
  });

  final String id;
  final String title;
  final String locality;
  final String city;
  final int rentInr;

  /// Database status: draft, in_review, published, paused, rented, expired.
  final String status;

  /// Chip shown to the owner: draft, in_review, live, paused, rented, expired.
  final String chip;
  final int views;
  final int saves;
  final int interests;
  final int visitRequests;
  final DateTime? publishedUntil;

  /// `properties.property_type` when the server sends it, else empty.
  final String propertyType;

  /// `properties.furnishing` (furnished, semi_furnished, unfurnished), else
  /// empty.
  final String furnishing;

  /// `properties.available_from`, when set.
  final DateTime? availableFrom;

  /// `properties.published_at`, when the home went live.
  final DateTime? publishedAt;

  /// Photos on the home, when the server sent the count.
  final int? photoCount;

  String get place => '$locality, $city';

  /// The same row with [propertyType] set. Everything else is kept.
  OwnerListing withPropertyType(String type) {
    return OwnerListing(
      id: id,
      title: title,
      locality: locality,
      city: city,
      rentInr: rentInr,
      status: status,
      chip: chip,
      views: views,
      saves: saves,
      interests: interests,
      visitRequests: visitRequests,
      publishedUntil: publishedUntil,
      propertyType: type,
      furnishing: furnishing,
      availableFrom: availableFrom,
      publishedAt: publishedAt,
      photoCount: photoCount,
    );
  }

  /// The same row with the home facts from `properties` set.
  OwnerListing withFacts({
    String? type,
    String? furnishing,
    DateTime? availableFrom,
    DateTime? publishedAt,
    int? photoCount,
  }) {
    return OwnerListing(
      id: id,
      title: title,
      locality: locality,
      city: city,
      rentInr: rentInr,
      status: status,
      chip: chip,
      views: views,
      saves: saves,
      interests: interests,
      visitRequests: visitRequests,
      publishedUntil: publishedUntil,
      propertyType: type ?? propertyType,
      furnishing: furnishing ?? this.furnishing,
      availableFrom: availableFrom ?? this.availableFrom,
      publishedAt: publishedAt ?? this.publishedAt,
      photoCount: photoCount ?? this.photoCount,
    );
  }
}

/// One day of view counts for the performance chart.
class DayCount {
  const DayCount({
    required this.day,
    required this.views,
    this.saves = 0,
    this.interests = 0,
  });

  /// Calendar day in local date, time ignored.
  final DateTime day;

  /// People who opened the listing that day (one per person).
  final int views;

  /// Saves and interests made that day. Zero on an older server.
  final int saves;
  final int interests;
}

class ListingStats {
  const ListingStats({
    required this.propertyId,
    required this.days,
    required this.saves,
    required this.interests,
    required this.visitRequests,
    this.prevViews7,
    this.prevViews30,
  });

  final String propertyId;

  /// Views in the 7 or 30 days before the current window. Null when the
  /// server did not send them, so no change is shown.
  final int? prevViews7;
  final int? prevViews30;

  /// Views in the window before the last [days]. Null when unknown.
  int? previousViews(int days) => days == 30 ? prevViews30 : prevViews7;

  /// Interests per day over the last [days], oldest first.
  List<int> interestsFor(int days) {
    final slice = this.days.length <= days
        ? this.days
        : this.days.sublist(this.days.length - days);
    return [for (final day in slice) day.interests];
  }

  /// Thirty days ending today, oldest first. Missing days are zero.
  final List<DayCount> days;
  final int saves;
  final int interests;
  final int visitRequests;

  int viewsFor(int days) {
    final slice = this.days.length <= days
        ? this.days
        : this.days.sublist(this.days.length - days);
    var total = 0;
    for (final day in slice) {
      total += day.views;
    }
    return total;
  }
}

int _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

DateTime? _asDate(Object? value) {
  if (value is DateTime) {
    return DateTime(value.year, value.month, value.day);
  }
  if (value is String && value.length >= 10) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) {
      return null;
    }
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
  return null;
}

DateTime? _asTimestamp(Object? value) {
  if (value is DateTime) {
    return value;
  }
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return const {};
}

OwnerListing ownerListingFromJson(Map<String, dynamic> json) {
  return OwnerListing(
    id: json['id']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    locality: json['locality']?.toString() ?? '',
    city: json['city']?.toString() ?? '',
    rentInr: _asInt(json['rent_inr']),
    status: json['status']?.toString() ?? 'draft',
    chip: _ownerChip(json['chip']?.toString(), json['status']?.toString()),
    views: _asInt(json['views']),
    saves: _asInt(json['saves']),
    interests: _asInt(json['interests']),
    visitRequests: _asInt(json['visit_requests']),
    publishedUntil: _asTimestamp(json['published_until']),
    propertyType: json['property_type']?.toString() ?? '',
  );
}

ListingStats listingStatsFromJson(Map<String, dynamic> json) {
  final rawDays = json['days'];
  final days = <DayCount>[];
  if (rawDays is List) {
    for (final item in rawDays) {
      final row = _map(item);
      final day = _asDate(row['day']);
      if (day == null) {
        continue;
      }
      days.add(
        DayCount(
          day: day,
          views: _asInt(row['views']),
          saves: _asInt(row['saves']),
          interests: _asInt(row['interests']),
        ),
      );
    }
  }
  return ListingStats(
    propertyId: json['property_id']?.toString() ?? '',
    days: days,
    saves: _asInt(json['saves']),
    interests: _asInt(json['interests']),
    visitRequests: _asInt(json['visit_requests']),
    prevViews7: json.containsKey('prev_views_7')
        ? _asInt(json['prev_views_7'])
        : null,
    prevViews30: json.containsKey('prev_views_30')
        ? _asInt(json['prev_views_30'])
        : null,
  );
}

/// A tenant who liked one of the owner's homes. No phone or email.
class InterestedTenant {
  const InterestedTenant({
    required this.userId,
    required this.displayName,
    this.occupation = '',
    this.about = '',
    this.avatarUrl,
    this.ageRange,
    this.budgetMinInr,
    this.budgetMaxInr,
    this.moveInIso,
    this.lifestyle = const [],
  });

  final String userId;
  final String displayName;
  final String occupation;
  final String about;
  final String? avatarUrl;
  final String? ageRange;
  final int? budgetMinInr;
  final int? budgetMaxInr;
  final String? moveInIso;
  final List<String> lifestyle;
}

/// One person who opened a listing. The name is whatever they saved.
class ListingViewer {
  const ListingViewer({
    required this.userId,
    required this.displayName,
    required this.viewedOn,
  });

  final String userId;
  final String displayName;
  final String viewedOn;

  /// When they last opened it. A date with no time reads as midnight.
  DateTime get viewedAt =>
      DateTime.tryParse(viewedOn)?.toLocal() ??
      DateTime.fromMillisecondsSinceEpoch(0);

  /// `7 Dec 2026`, or `7 Dec 2026, 3:05 PM` when the row carries a time.
  String get viewedLabel {
    final parsed = DateTime.tryParse(viewedOn);
    if (parsed == null) {
      return viewedOn;
    }
    final when = parsed.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final day = '${when.day} ${months[when.month - 1]} ${when.year}';
    if (!viewedOn.contains('T') && !viewedOn.contains(' ')) {
      return day;
    }
    final hour = when.hour % 12 == 0 ? 12 : when.hour % 12;
    final minute = when.minute.toString().padLeft(2, '0');
    final suffix = when.hour >= 12 ? 'PM' : 'AM';
    return '$day, $hour:$minute $suffix';
  }
}

ListingViewer listingViewerFromJson(Map<String, dynamic> json) {
  return ListingViewer(
    userId: json['user_id']?.toString() ?? '',
    displayName: json['display_name']?.toString() ?? '',
    viewedOn: json['viewed_on']?.toString() ?? '',
  );
}

List<ListingViewer> listingViewersFromPayload(Object? raw) {
  final body = _map(raw);
  final rows = body['viewers'];
  if (rows is! List) {
    return const [];
  }
  final latest = <String, ListingViewer>{};
  for (final item in rows) {
    if (_map(item)['user_id'] == null) {
      continue;
    }
    final viewer = listingViewerFromJson(_map(item));
    final seen = latest[viewer.userId];
    if (seen == null || viewer.viewedAt.isAfter(seen.viewedAt)) {
      latest[viewer.userId] = viewer;
    }
  }
  final viewers = latest.values.toList()
    ..sort((a, b) => b.viewedAt.compareTo(a.viewedAt));
  return viewers;
}

InterestedTenant interestedTenantFromJson(Map<String, dynamic> json) {
  final lifestyle = <String>[];
  final rawLifestyle = json['lifestyle'];
  if (rawLifestyle is List) {
    for (final item in rawLifestyle) {
      if (item is String && item.isNotEmpty) {
        lifestyle.add(item);
      }
    }
  }
  return InterestedTenant(
    userId: json['user_id']?.toString() ?? '',
    displayName: json['display_name']?.toString() ?? '',
    occupation: json['occupation']?.toString() ?? '',
    about: json['public_bio']?.toString() ?? '',
    avatarUrl: json['avatar_path']?.toString(),
    ageRange: json['age_range']?.toString(),
    budgetMinInr: _asInt(json['budget_min_inr']) == 0
        ? null
        : _asInt(json['budget_min_inr']),
    budgetMaxInr: _asInt(json['budget_max_inr']) == 0
        ? null
        : _asInt(json['budget_max_inr']),
    moveInIso: json['move_in_date']?.toString(),
    lifestyle: lifestyle,
  );
}

List<InterestedTenant> interestedTenantsFromPayload(Object? raw) {
  final body = _map(raw);
  final rows = body['tenants'];
  if (rows is! List) {
    return const [];
  }
  return [
    for (final item in rows)
      if (_map(item)['user_id'] != null) interestedTenantFromJson(_map(item)),
  ];
}

/// One interest or visit request on the owner's own listing.
class OwnerLead {
  const OwnerLead({
    required this.id,
    required this.propertyId,
    required this.kind,
    required this.status,
    required this.personUserId,
    required this.displayName,
    required this.createdAt,
    this.firstRepliedAt,
    this.responseMinutes,
    this.audit = const [],
  });

  final String id;
  final String propertyId;

  /// interest or visit.
  final String kind;

  /// new, replied, or closed.
  final String status;
  final String personUserId;
  final String displayName;
  final DateTime createdAt;
  final DateTime? firstRepliedAt;

  /// Minutes from [createdAt] to the first replied status. Null until then.
  final int? responseMinutes;
  final List<OwnerLeadAudit> audit;

  /// The lead payload carries no email, so a blank name reads "New tenant".
  String get nameLabel => tenantNameLabel(displayName);

  OwnerLead copyWith({
    String? displayName,
    String? status,
    DateTime? firstRepliedAt,
    bool keepFirstRepliedAt = true,
    int? responseMinutes,
    bool keepResponseMinutes = true,
    List<OwnerLeadAudit>? audit,
  }) {
    return OwnerLead(
      id: id,
      propertyId: propertyId,
      kind: kind,
      status: status ?? this.status,
      personUserId: personUserId,
      displayName: displayName ?? this.displayName,
      createdAt: createdAt,
      firstRepliedAt: keepFirstRepliedAt
          ? (firstRepliedAt ?? this.firstRepliedAt)
          : firstRepliedAt,
      responseMinutes: keepResponseMinutes
          ? (responseMinutes ?? this.responseMinutes)
          : responseMinutes,
      audit: audit ?? this.audit,
    );
  }
}

/// One status change on an owner lead.
class OwnerLeadAudit {
  const OwnerLeadAudit({
    required this.actorId,
    required this.toStatus,
    required this.changedAt,
    this.fromStatus,
  });

  final String actorId;
  final String? fromStatus;
  final String toStatus;
  final DateTime changedAt;
}

int? _asIntOrNull(Object? value) {
  if (value == null) {
    return null;
  }
  return _asInt(value);
}

OwnerLeadAudit? _auditFromJson(Object? raw) {
  final row = _map(raw);
  final toStatus = row['to_status']?.toString() ?? '';
  final changedAt = _asTimestamp(row['changed_at']);
  if (toStatus.isEmpty || changedAt == null) {
    return null;
  }
  final fromStatus = row['from_status']?.toString();
  return OwnerLeadAudit(
    actorId: row['actor_id']?.toString() ?? '',
    fromStatus: fromStatus == null || fromStatus.isEmpty ? null : fromStatus,
    toStatus: toStatus,
    changedAt: changedAt,
  );
}

OwnerLead ownerLeadFromJson(Map<String, dynamic> json) {
  final audit = <OwnerLeadAudit>[];
  final rawAudit = json['audit'];
  if (rawAudit is List) {
    for (final item in rawAudit) {
      final event = _auditFromJson(item);
      if (event != null) {
        audit.add(event);
      }
    }
  }
  return OwnerLead(
    id: json['id']?.toString() ?? '',
    propertyId: json['property_id']?.toString() ?? '',
    kind: json['kind']?.toString() ?? 'interest',
    status: json['status']?.toString() ?? 'new',
    personUserId: json['person_user_id']?.toString() ?? '',
    displayName: json['display_name']?.toString() ?? '',
    createdAt: _asTimestamp(json['created_at']) ?? DateTime.now(),
    firstRepliedAt: _asTimestamp(json['first_replied_at']),
    responseMinutes: _asIntOrNull(json['response_minutes']),
    audit: audit,
  );
}

List<OwnerLead> ownerLeadsFromPayload(Object? raw) {
  final body = _map(raw);
  final rows = body['leads'];
  if (rows is! List) {
    return const [];
  }
  return [
    for (final item in rows)
      if (_map(item)['id'] != null) ownerLeadFromJson(_map(item)),
  ];
}

List<OwnerListing> ownerListingsFromPayload(Object? raw) {
  final body = _map(raw);
  final rows = body['listings'];
  if (rows is! List) {
    return const [];
  }
  return [
    for (final item in rows)
      if (_map(item)['id'] != null) ownerListingFromJson(_map(item)),
  ];
}

/// Fills each row's `property_type` from the caller's own `properties` rows
/// (`id`, `property_type`), because `list_my_listings` does not send it. A row
/// with no matching type keeps what it had.
List<OwnerListing> ownerListingsWithTypes(
  List<OwnerListing> rows,
  Object? typeRows,
) {
  final facts = <String, OwnerListing Function(OwnerListing)>{};
  if (typeRows is List) {
    for (final item in typeRows) {
      final row = _map(item);
      final id = row['id']?.toString() ?? '';
      if (id.isEmpty) {
        continue;
      }
      final type = row['property_type']?.toString().trim() ?? '';
      final furnishing = row['furnishing']?.toString().trim() ?? '';
      final available = DateTime.tryParse(
        row['available_from']?.toString() ?? '',
      );
      final published = DateTime.tryParse(
        row['published_at']?.toString() ?? '',
      );
      final photos = _photoCount(row['property_photos']);
      if (type.isEmpty &&
          furnishing.isEmpty &&
          available == null &&
          published == null &&
          photos == null) {
        continue;
      }
      facts[id] = (listing) => listing.withFacts(
        type: type.isEmpty ? null : type,
        furnishing: furnishing.isEmpty ? null : furnishing,
        availableFrom: available,
        publishedAt: published,
        photoCount: photos,
      );
    }
  }
  if (facts.isEmpty) {
    return rows;
  }
  return [
    for (final row in rows)
      if (facts[row.id] case final apply?) apply(row) else row,
  ];
}

/// `property_photos(count)` comes back as `[{count: n}]`.
int? _photoCount(Object? raw) {
  if (raw is List && raw.isNotEmpty) {
    final first = raw.first;
    if (first is Map && first['count'] is num) {
      return (first['count'] as num).round();
    }
  }
  return null;
}

String _ownerChip(String? chip, String? status) {
  final raw = (chip != null && chip.trim().isNotEmpty)
      ? chip.trim()
      : (status ?? 'draft').trim();
  return switch (raw) {
    'published' => 'live',
    '' => 'draft',
    _ => raw,
  };
}
