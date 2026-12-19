import 'package:homizi/features/owner/owner_models.dart';

/// Labels for the owner dashboard chips.
String ownerChipLabel(String chip) {
  return switch (chip.trim()) {
    'draft' => 'Draft',
    'in_review' => 'In review',
    'live' || 'published' => 'Live',
    'paused' => 'Paused',
    'rented' => 'Rented',
    'expired' => 'Expired',
    'removed' => 'Removed',
    '' => 'Draft',
    final raw =>
      raw.contains('_')
          ? raw
                .split('_')
                .where((part) => part.isNotEmpty)
                .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
                .join(' ')
          : '${raw[0].toUpperCase()}${raw.substring(1)}',
  };
}

/// Prefer the dashboard chip, but label a raw database status the same way.
String ownerStatusLabel(String status, {String? chip}) {
  final raw = (chip != null && chip.trim().isNotEmpty) ? chip : status;
  return ownerChipLabel(raw);
}

bool canPauseListing(String status) => status == 'published';

bool canResumeListing(String status) =>
    status == 'paused' || status == 'expired';

bool canMarkRented(String status) =>
    status == 'published' || status == 'paused';

bool canRenewListing(String status) =>
    status == 'published' || status == 'paused' || status == 'expired';

bool canDeleteDraft(String status) => status == 'draft';

/// A posted listing is archived (status `removed`), not erased. Tenants stop
/// seeing it and its leads stay on record.
bool canRemoveListing(String status) =>
    status == 'published' ||
    status == 'paused' ||
    status == 'expired' ||
    status == 'in_review' ||
    status == 'rented';

bool canSubmitForReview(String status) => status == 'draft';

bool canEditListing(String status) => status != 'removed' && status != 'rented';

String ownerActionMessage(String action) {
  return switch (action) {
    'pause' => 'Listing paused.',
    'resume' => 'Listing is live again.',
    'mark_rented' => 'Marked as rented.',
    'renew' => 'The listing window is extended by 30 days.',
    'submit_review' => 'Submitted for review.',
    'delete_draft' => 'Draft deleted.',
    'remove' => 'Listing deleted. Tenants no longer see it.',
    _ => 'Updated.',
  };
}

String ownerActionError(Object? code) {
  return switch (code) {
    'unauthenticated' => 'Sign in before managing a listing.',
    'not_owner' => 'You can only manage your own listing.',
    'incomplete' => 'Add a title, a city, a locality, and the rent first.',
    'rent_too_low' => 'Rent must be at least ₹2,000',
    'photos' => 'The server needs at least 3 photos that are not rejected.',
    'photo_order' => 'Put a room photo first. Exterior shots follow the rooms.',
    'not_draft' => 'Only a draft can be deleted.',
    'invalid' => 'That action is not available for this listing.',
    'not_available' => 'Verification cannot be changed here.',
    'not_found' => 'That lead is not on your listing.',
    _ => 'The server did not update this listing.',
  };
}

/// "Replies in about N min". Null when there are not enough measured replies.
String? repliesInAboutMinutes(int? minutes) {
  if (minutes == null || minutes <= 0) {
    return null;
  }
  if (minutes == 1) {
    return 'Replies in about 1 min';
  }
  return 'Replies in about $minutes min';
}

/// "Usually replies within X h". Hours below 1 are shown as 1.
String replyWithinLabel(int hours) {
  final shown = hours < 1 ? 1 : hours;
  return 'Usually replies within $shown h';
}

/// Lead stages, in order: a lead moves new → replied → visit booked →
/// agreed → rented, or is closed at any point.
const ownerLeadStages = [
  'new',
  'replied',
  'visit_booked',
  'agreed',
  'rented',
  'closed',
];

/// A lead past replying: a visit is booked, the deal is agreed, or it is
/// rented. These leads belong under Visits, not New or Replied.
bool ownerLeadIsBooked(String status) =>
    status == 'visit_booked' || status == 'agreed' || status == 'rented';

bool isOwnerLeadStatus(String status) => ownerLeadStages.contains(status);

/// Printed status. The word is the status, not a colour.
String ownerLeadStatusLabel(String status) {
  return switch (status) {
    'new' => 'New',
    'replied' => 'Replied',
    'visit_booked' => 'Visit booked',
    'agreed' => 'Agreed',
    'rented' => 'Rented',
    'closed' => 'Closed',
    _ => 'New',
  };
}

String ownerLeadKindLabel(String kind) {
  return switch (kind) {
    'interest' => 'Interest',
    'visit' => 'Visit request',
    _ => 'Lead',
  };
}

String ownerLeadAuditLabel(OwnerLeadAudit event) {
  return 'You set this to ${ownerLeadStatusLabel(event.toStatus)}';
}

/// Minutes from the lead to the first replied status.
String ownerLeadResponseLabel(OwnerLead lead) {
  final minutes =
      lead.responseMinutes ??
      _minutesBetween(lead.createdAt, lead.firstRepliedAt);
  if (minutes == null) {
    return 'Not replied yet';
  }
  if (minutes < 1) {
    return 'Replied in under 1 minute';
  }
  if (minutes < 60) {
    return 'Replied in $minutes min';
  }
  return 'Replied in ${minutes ~/ 60} h';
}

int? _minutesBetween(DateTime start, DateTime? end) {
  if (end == null) {
    return null;
  }
  final minutes = end.difference(start).inMinutes;
  if (minutes < 0) {
    return 0;
  }
  return minutes;
}

/// Copy the lead inbox is allowed to show. Contact fields are not included.
String ownerLeadVisibleCopy(OwnerLead lead) {
  return [
    lead.nameLabel,
    ownerLeadKindLabel(lead.kind),
    ownerLeadStatusLabel(lead.status),
    ownerLeadResponseLabel(lead),
    for (final event in lead.audit) ownerLeadAuditLabel(event),
  ].join('\n');
}

List<DayCount> trailingDays(List<DayCount> days, int count) {
  if (count <= 0 || days.isEmpty) {
    return const [];
  }
  if (days.length <= count) {
    return days;
  }
  return days.sublist(days.length - count);
}

/// Leads the owner has not replied to or closed yet.
int newLeadCount(Iterable<OwnerLead> leads) {
  return leads.where((lead) => lead.status == 'new').length;
}
