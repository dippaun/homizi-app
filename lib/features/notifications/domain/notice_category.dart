enum NoticeCategory { all, matches, visits, chat, listings, system }

NoticeCategory categoryForType(String type) {
  return switch (type) {
    'match' ||
    'like' ||
    'match_reminder' ||
    'homi_invite' ||
    'homi_invite_accepted' => NoticeCategory.matches,
    'message' => NoticeCategory.chat,
    'visit_requested' ||
    'visit_accepted' ||
    'visit_declined' ||
    'visit_cancelled' => NoticeCategory.visits,
    'listing_interest' ||
    'saved_search_match' ||
    'listing_expired' ||
    'saved_search_digest' => NoticeCategory.listings,
    _ => NoticeCategory.system,
  };
}

String categoryLabel(NoticeCategory category) {
  return switch (category) {
    NoticeCategory.all => 'All',
    NoticeCategory.matches => 'Matches',
    NoticeCategory.visits => 'Visits',
    NoticeCategory.chat => 'Chat',
    NoticeCategory.listings => 'Listings',
    NoticeCategory.system => 'System',
  };
}
