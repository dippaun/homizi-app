import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/homizi_map_view.dart';
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/analytics/analytics_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/request_visit_action.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/discovery_providers.dart';
import 'package:homizi/features/discovery/domain/contact_gate.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/listing_badges.dart';
import 'package:homizi/features/discovery/listing_detail_gallery.dart';
import 'package:homizi/features/discovery/listing_detail_lower.dart';
import 'package:homizi/features/discovery/listing_detail_sections.dart';
import 'package:homizi/features/discovery/listing_share_sheet.dart';
import 'package:homizi/features/discovery/own_contact_share.dart';
import 'package:homizi/features/explore/explore_gateway.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_reason.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/why_it_fits_card.dart';
import 'package:homizi/features/listings/domain/photo_caption.dart';
import 'package:homizi/features/listings/published_search.dart';
import 'package:homizi/features/listings/rent_cost_breakdown.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/profile_create/verification_gate.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/trust/trust_badge_row.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch5.dart';
import 'package:homizi/ui/design/hz_final_listbar.dart';
import 'package:homizi/ui/design/hz_listing_data.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ListingDetailScreen extends ConsumerStatefulWidget {
  const ListingDetailScreen({required this.listingId, super.key});

  final String listingId;

  @override
  ConsumerState<ListingDetailScreen> createState() =>
      _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  String? _note;
  PreciseAddress _address = const PreciseAddress.hidden();
  int? _replyMinutes;
  List<String>? _galleryLabels;
  int? _commuteMinutes;
  int? _maxCommute;
  Listing? _fetched;
  var _lookupDone = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAddress());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(
        ref
            .read(analyticsGatewayProvider)
            .log('listing_view', properties: {'listing_id': widget.listingId}),
      );
      unawaited(_recordView());
      unawaited(_loadReply());
      unawaited(_loadGalleryLabels());
      unawaited(_loadById());
    });
  }

  Future<void> _loadById() async {
    try {
      final row = await ref
          .read(discoveryGatewayProvider)
          .listingById(widget.listingId);
      if (!mounted) {
        return;
      }
      if (row != null) {
        ref.read(discoveryProvider.notifier).remember(row);
      }
      setState(() {
        _fetched = row;
        _lookupDone = true;
      });
    } on Object {
      if (mounted) {
        setState(() => _lookupDone = true);
      }
    }
  }

  Future<void> _loadGalleryLabels() async {
    final config = ref.read(appConfigProvider);
    if (!config.connectsToSupabase ||
        ref.read(forceDemoModeProvider) ||
        !isUuid(widget.listingId)) {
      return;
    }
    try {
      final rawRows = await Supabase.instance.client
          .from('property_photos')
          .select('sort_order, photo_type, caption, moderation_status')
          .eq('property_id', widget.listingId)
          .order('sort_order');
      if (!mounted) {
        return;
      }
      final rows = <Map<String, dynamic>>[for (final raw in rawRows) raw];
      final listing = ref.read(discoveryProvider).byId(widget.listingId);
      final assets = listing?.photoAssets ?? const <String>[];
      setState(() {
        _galleryLabels = alignGalleryLabels(
          assets: assets,
          fromServer: galleryLabelsFromPhotoRows(rows),
        );
      });
    } catch (_) {
      // Demo mode, or a project that has not applied the caption column yet.
    }
  }

  Future<void> _loadReply() async {
    final listing = ref.read(discoveryProvider).byId(widget.listingId);
    final gateway = ref.read(ownerGatewayProvider);
    // The view is recorded once, in _recordView. Recording it here too
    // counted every open twice in the owner's view stats.
    if (listing == null) {
      return;
    }
    final minutes = await gateway.replyMinutes(listing.hostUserId);
    if (!mounted) {
      return;
    }
    setState(() => _replyMinutes = minutes);
  }

  Future<void> _recordView() async {
    try {
      await ref
          .read(exploreGatewayProvider)
          .recordListingView(widget.listingId);
      ref.invalidate(listingViewCountsProvider);
      ref.invalidate(recentlyViewedProvider);
    } on ExploreFailure {
      // A failed view write must not block the listing.
    }
  }

  Future<void> _requestPhotos() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Request sent',
        detail: 'The host can see this photo request in the demo.',
      );
      return;
    }
    try {
      final result = await ref
          .read(exploreGatewayProvider)
          .requestPhotos(widget.listingId);
      if (!mounted) {
        return;
      }
      setState(() => _note = result.message);
    } on ExploreFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _note = error.message);
    }
  }

  Future<void> _loadAddress() async {
    final address = await ref
        .read(discoveryGatewayProvider)
        .preciseAddress(widget.listingId);
    if (!mounted) {
      return;
    }
    setState(() => _address = address);
  }

  Future<void> _toggleSave(String listingId) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Request sent',
        detail: 'This home is saved for the demo.',
      );
      return;
    }
    final notice = await ref
        .read(discoveryProvider.notifier)
        .toggleSave(listingId);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(homiziText(context, notice.message))),
    );
  }

  void _toastAndLeave(String message) {
    final messenger = ScaffoldMessenger.of(context);
    final text = homiziText(context, message);
    final navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  /// The heart, and Book a visit before a match: sends the same like
  /// ("I'm interested") to the server as the swipe deck.
  Future<void> _like(
    Listing listing, {
    String note = 'Interest sent. The owner sees you in Interested tenants.',
  }) async {
    if (!contactActionsOpen(ref)) {
      await guardVerifiedAction(
        context,
        ref,
        action: () => _like(listing, note: note),
      );
      return;
    }
    final notice = await ref.read(discoveryProvider.notifier).like(listing.id);
    if (!mounted) {
      return;
    }
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Interest sent',
        detail: 'The host can see this interest in the demo.',
      );
      return;
    }
    if (!notice.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, notice.message))),
      );
      return;
    }
    unawaited(playHomiziAnimation(context, HomiziAnim.likeSent, size: 160));
    // Stay on the home so the person sees the confirmation.
    setState(() => _note = note);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(homiziText(context, 'Interest sent'))),
    );
  }

  /// Book a visit: with a match it opens the visit booking. Before a
  /// match it sends the interest first; the owner has to accept.
  Future<void> _bookVisit(Listing listing, MatchSummary? match) async {
    if (match != null) {
      await requestVisitFromMatch(
        context,
        ref,
        matchId: match.matchId,
        name: match.otherDisplayName,
        title: listing.title,
        otherUserId: listing.hostUserId,
        avatar: listing.hostAvatarUrl,
      );
      return;
    }
    if (ref.read(discoveryProvider).likedIds.contains(listing.id)) {
      setState(() => _note = _bookNote);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(homiziText(context, _bookNote))));
      return;
    }
    await _like(listing, note: _bookNote);
  }

  void _message(Listing listing, MatchSummary? match) {
    unawaited(
      openProfileChat(
        context,
        ref,
        otherUserId: listing.hostUserId,
        name: match?.otherDisplayName ?? listing.hostDisplayName,
        avatarUrl: listing.hostAvatarUrl,
        listingId: listing.id,
        listingTitle: listing.title,
      ),
    );
  }

  Future<void> _skip(Listing listing) async {
    final notice = await ref.read(discoveryProvider.notifier).pass(listing.id);
    if (!mounted) {
      return;
    }
    if (!notice.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, notice.message))),
      );
      return;
    }
    _toastAndLeave(notice.message);
  }

  void _share(Listing listing) {
    final place = listingPlaceLine(listing.locality, listing.city);
    unawaited(
      showListingShareSheet(
        context: context,
        listingId: listing.id,
        title: listing.title,
        place: place,
      ),
    );
  }

  void _onCommute(int? minutes, int? maxMinutes) {
    if (!mounted || (_commuteMinutes == minutes && _maxCommute == maxMinutes)) {
      return;
    }
    setState(() {
      _commuteMinutes = minutes;
      _maxCommute = maxMinutes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final discovery = ref.watch(discoveryProvider);
    final published = ref.watch(publishedSearchProvider);
    final located = ref.watch(locatedListingsProvider);
    Listing? fromFeed;
    for (final item in located) {
      if (item.id == widget.listingId) {
        fromFeed = item;
      }
    }
    PublishedHome? publishedHome;
    for (final home in published) {
      if (home.listing.id == widget.listingId) {
        publishedHome = home;
      }
    }
    final listing =
        discovery.byId(widget.listingId) ??
        publishedHome?.listing ??
        fromFeed ??
        _fetched;
    if (listing == null && (discovery.loading || !_lookupDone)) {
      return const Scaffold(body: ListingDetailSkeleton());
    }
    if (listing == null) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const HomiziBackButton(),
          title: Text(homiziText(context, 'Listing')),
        ),
        body: EmptyMessage(
          text: homiziText(
            context,
            'That listing is not in the published feed.',
          ),
        ),
      );
    }
    final match = discovery.matchForHost(listing.hostUserId);
    final gate = match?.contact ?? const ContactGate.hidden('no_match');
    final areaPoint = publicPin(
      storedLatitude: listing.approxLatitude,
      storedLongitude: listing.approxLongitude,
      city: listing.city,
      locality: listing.locality,
      salt: listing.id,
    );
    final badges = listingBadges(listing, published: publishedHome);
    final posted = listingPostedLabel(listing.publishedAt, DateTime.now());
    final saved = discovery.savedIds.contains(listing.id);
    final replyLine = repliesInAboutMinutes(_replyMinutes);
    final labels =
        _galleryLabels ?? galleryLabelsForAssets(listing.photoAssets);
    final cost = publishedHome?.cost ?? rentingCostForListing(listing);
    final selfId = ref.watch(sessionProvider).userId ?? '';
    final ownListing = selfId.isNotEmpty && listing.hostUserId == selfId;
    // The one server fit (flat_fit) says how each rule sits with the viewer.
    final rules = listingRuleCards(
      listing,
      ownListing ? null : watchListingFit(ref, listing.id),
    );
    final liked = discovery.likedIds.contains(listing.id);
    // The owner's own home has no heart, Message or Book a visit.
    final actionBar = ownListing
        ? null
        : HzListingBar(
            busy: discovery.busy,
            note: _note,
            messageKey: Key('open-chat-${match?.matchId ?? listing.id}'),
            bookKey: const Key('interested-button'),
            onMessage: () => _message(listing, match),
            onBook: () => unawaited(_bookVisit(listing, match)),
          );
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                ListingDetailGallery(
                  assets: listing.photoAssets,
                  labels: labels,
                  heroTag: listing.heroTag,
                  price: listing.rentInr > 0
                      ? formatInr(listing.rentInr)
                      : null,
                  liked: liked,
                  showHeart: !ownListing,
                  onHeart: discovery.busy
                      ? null
                      : () => unawaited(_like(listing)),
                  saved: saved,
                  onSave: ownListing || discovery.busy
                      ? null
                      : () => unawaited(_toggleSave(listing.id)),
                  onSkip: ownListing || discovery.busy
                      ? null
                      : () => unawaited(_skip(listing)),
                  onShare: () => _share(listing),
                  onReport: () => context.push(
                    RoutePaths.reportLocation(
                      targetType: 'property',
                      targetId: listing.id,
                      blockedUserId: listing.hostUserId,
                    ),
                  ),
                ),
                if (listing.photoCount < 3)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const Key('request-photos'),
                        onPressed: () => unawaited(_requestPhotos()),
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(homiziText(context, 'Request photos')),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ListingLookAround(
                    assets: listing.photoAssets,
                    labels: labels,
                    compact: true,
                  ),
                ),
                FadeUp(
                  child: Padding(
                    key: const Key('listing-glass-sheet'),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: Padding(
                        padding: EdgeInsets.zero,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (badges.verified || badges.hostVerified)
                                  Container(
                                    key: const Key('listing-verified-owner'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE6F4EC),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.verified_user_outlined,
                                          size: 13,
                                          color: Color(0xFF16794A),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          homiziText(context, 'Verified owner'),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF16794A),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (badges.verifiedListing)
                                  Text(
                                    homiziText(context, 'Verified listing'),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Hz.muted,
                                    ),
                                  ),
                                Text(
                                  [
                                    if (badges.photosVerified)
                                      homiziText(context, 'Photos verified'),
                                    if (posted.isNotEmpty)
                                      homiziText(context, posted),
                                    if (listing.depositInr > 0)
                                      '${formatInr(listing.depositInr)} ${homiziText(context, 'deposit')}',
                                  ].join(' · '),
                                  key: const Key('listing-posted-line'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: Hz.muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ListingTitleBlock(listing: listing),
                            const SizedBox(height: 6),
                            ListingPlaceRow(listing: listing),
                            const SizedBox(height: 14),
                            _ListingStats(listing: listing),
                            const SizedBox(height: 14),
                            ListingPriceBlock(listing: listing),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                FadeUp(
                  delay: const Duration(milliseconds: 60),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!ownListing) ...[
                          WhyItFitsCard(
                            listingId: listing.id,
                            commuteMinutes: _commuteMinutes,
                          ),
                          const SizedBox(height: 14),
                        ],
                        const HzSectionTitle(title: 'Where it is'),
                        const SizedBox(height: 10),
                        ListingPlaceCards(
                          listing: listing,
                          point: areaPoint,
                          onCommute: _onCommute,
                          // Commute to your office is the tenant's own
                          // fit; the owner of the home never sees it.
                          showCommute: !ownListing,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          homiziText(
                            context,
                            'The circle is the locality, not the building. The exact point stays hidden until a visit is agreed.',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: Hz.muted,
                          ),
                        ),
                        const SizedBox(height: 18),
                        HzPanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              HzSectionTitle(title: listingAboutTitle(listing)),
                              const SizedBox(height: 10),
                              ListingSpecRow(listing: listing),
                            ],
                          ),
                        ),
                        if (listing.pg != null) ...[
                          const SizedBox(height: 14),
                          ListingPgDetails(pg: listing.pg!),
                        ],
                        if (listing.photoAssets.length > 1) ...[
                          const SizedBox(height: 20),
                          const HzSectionTitle(title: 'Photos by room'),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 118,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: listing.photoAssets.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final label = index < labels.length
                                    ? labels[index]
                                    : '';
                                return SizedBox(
                                  width: 118,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: SizedBox(
                                          width: 118,
                                          height: 88,
                                          child: ListingPhoto(
                                            asset: listing.photoAssets[index],
                                            heroTag: index == 0
                                                ? 'listing-photo-${listing.id}'
                                                : null,
                                            semanticLabel: label,
                                          ),
                                        ),
                                      ),
                                      if (label.trim().isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          homiziText(context, label),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: Hz.ink,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        ListingAmenityGrid(listing: listing),
                        if (rules.isNotEmpty) ...[
                          HzSectionTitle(
                            title: 'House rules',
                            trailing: _rulesFitLine(rules),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            key: const Key('listing-house-rules'),
                            height: 236,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              clipBehavior: Clip.none,
                              itemCount: rules.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final rule = rules[index];
                                return HzRuleFitCard(
                                  key: Key('listing-rule-$index'),
                                  art: rule.art,
                                  title: rule.title,
                                  subtitle: rule.subtitle,
                                  state: rule.factor?.state,
                                  why: rule.factor == null
                                      ? null
                                      : friendlyReason(rule.factor!),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        HzPanel(
                          child: ListingHostRow(
                            listing: listing,
                            verifiedHost:
                                badges.hostVerified || badges.verified,
                            replyLabel: replyLine,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FadeUp(
                          delay: const Duration(milliseconds: 120),
                          child: HomiziMapView(
                            mapsEnabled: ref
                                .watch(locationServiceProvider)
                                .mapsEnabled,
                            apiKey: ref.watch(appConfigProvider).mapsApiKey,
                            latitude: listing.approxLatitude,
                            longitude: listing.approxLongitude,
                            label: listing.locality.trim().isEmpty
                                ? listing.city
                                : listing.locality,
                          ),
                        ),
                        if (listing.trust.any) ...[
                          const SizedBox(height: 8),
                          TrustBadgeRow(badges: listing.trust),
                        ],
                        if (!listing.trust.anyIdentity) ...[
                          const SizedBox(height: 8),
                          Text(
                            homiziText(
                              context,
                              'Aadhaar and face badges appear only after Digio confirms them.',
                            ),
                            key: const Key('listing-identity-note'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Hz.muted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        ListingWhyMatch(listing: listing),
                        const SizedBox(height: 8),
                        if (!_summaryIsBoilerplate(listing.summary)) ...[
                          Text(
                            homiziText(context, listing.summary),
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.5,
                              color: Hz.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (listing.friendlyTags.isNotEmpty) ...[
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final tag in listing.friendlyTags)
                                Container(
                                  key: Key('detail-tag-$tag'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Hz.wash,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    homiziText(
                                      context,
                                      listingFriendlyTagLabel(tag),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Hz.accent,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                        ListingLowerSection(
                          listing: listing,
                          cost: cost,
                          detailed: publishedHome != null,
                          addressShown: _address.showsLine,
                          addressLine: _address.line,
                          landmark: _address.landmark,
                          gate: gate,
                          matchId: match?.matchId,
                        ),
                        if (match != null)
                          OwnContactShare(
                            match: match,
                            onDeviceOnly:
                                !ref
                                    .watch(appConfigProvider)
                                    .connectsToSupabase ||
                                ref.watch(forceDemoModeProvider),
                          ),
                        const SizedBox(height: 14),
                        const HzNote(
                          'Your phone number stays private until you both agree to share.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          ?actionBar,
        ],
      ),
    );
  }
}

const _bookNote = 'Interest sent, you can book once the owner accepts.';

bool _summaryIsBoilerplate(String summary) {
  final text = summary.trim().toLowerCase();
  return text.isEmpty ||
      text.contains('street address') ||
      text.startsWith('published home');
}

class EmptyMessage extends StatelessWidget {
  const EmptyMessage({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(homiziText(context, text)),
      ),
    );
  }
}

/// Four facts with pictures under the title, as the canvas: bedrooms,
/// bathrooms or occupancy, size, furnishing. Only what the listing has.
class _ListingStats extends StatelessWidget {
  const _ListingStats({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final bhk = listing.bedrooms.clamp(1, 4);
    final furnishing = listing.furnishing.trim();
    final baths = listing.bathrooms;
    final pgRooms = listing.pg?.rooms;
    final pgBeds = listing.pg?.beds;
    final isPg = listing.pg != null || listing.propertyType == 'pg';
    final items = <(String, String, String)>[
      if (!isPg && listing.bedroomsGiven && listing.bedrooms > 0)
        ('bhk_$bhk', '${listing.bedrooms}', 'Bedrooms'),
      if (pgRooms != null) ('home_room', '$pgRooms', 'Rooms'),
      if (pgBeds != null) ('glass_pg', '$pgBeds', 'Beds'),
      if (baths != null && baths > 0)
        (
          listing.bathroom.trim() == 'shared' ? 'bath_shared' : 'bath_attached',
          '$baths',
          baths == 1 ? 'Bath' : 'Baths',
        ),
      if ((listing.areaSqft ?? 0) > 0)
        ('glass_2bhk', '${listing.areaSqft}', 'sq ft'),
      if (furnishing.isNotEmpty)
        (
          furnishing.startsWith('semi')
              ? 'semi_furnished'
              : furnishing.startsWith('un')
              ? 'unfurnished'
              : 'furnished',
          furnishing.startsWith('semi')
              ? 'Semi'
              : furnishing.startsWith('un')
              ? 'No'
              : 'Full',
          'Furnished',
        ),
      // People only fills a slot the home's own facts left empty.
      if (listing.occupancyMax > 0)
        ('who_friends', '${listing.occupancyMax}', 'People'),
    ];
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Row(
      key: const Key('listing-stats'),
      children: [
        for (final item in items.take(4))
          Expanded(
            child: Column(
              children: [
                HzArt(item.$1, size: 46),
                const SizedBox(height: 4),
                Text(item.$2, style: Hz.display.copyWith(fontSize: 16)),
                Text(
                  homiziText(context, item.$3),
                  style: const TextStyle(fontSize: 11.5, color: Hz.muted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One house-rule card: the picture, the rule, who set it and the matching
/// flat_fit factor when the engine scores that rule.
typedef ListingRuleCard = ({
  String art,
  String title,
  String subtitle,
  FitFactor? factor,
});

/// "Who can live here" from the home's tenant types, then each rule the
/// owner set. A rule gets a fit line only when flat_fit scores it (pets,
/// food and household); a factor with no data (`gap`) gets none.
List<ListingRuleCard> listingRuleCards(Listing listing, FitResult? fit) {
  FitFactor? factor(String key) {
    for (final item in fit?.factors ?? const <FitFactor>[]) {
      if (item.key == key && item.state != 'gap') {
        return item;
      }
    }
    return null;
  }

  String? factorKey(String rule) {
    final text = rule.toLowerCase();
    if (text.contains('pet')) {
      return 'pets';
    }
    if (text.contains('veg')) {
      return 'food';
    }
    if (text.contains('famil') ||
        text.contains('bachelor') ||
        text.contains('couple') ||
        text.contains('girl') ||
        text.contains('women') ||
        text.contains('female')) {
      return 'household';
    }
    return null;
  }

  final who = listing.preferredTenantsLabel.trim();
  return [
    if (who.isNotEmpty)
      (
        art: _ruleArt(who),
        title: who,
        subtitle: 'Who can live here',
        factor: factor('household'),
      ),
    for (final rule in listing.restrictions)
      (
        art: _ruleArt(rule),
        title: rule,
        subtitle: "Owner's rule",
        factor: switch (factorKey(rule)) {
          final String key => factor(key),
          null => null,
        },
      ),
  ];
}

/// "2 of 3 fit you" over the rules the fit engine scored. Null when none.
String? _rulesFitLine(List<ListingRuleCard> rules) {
  final scored = [
    for (final rule in rules)
      if (rule.factor != null) rule.factor!,
  ];
  if (scored.isEmpty) {
    return null;
  }
  final fits = scored.where((factor) => factor.state == 'full').length;
  return '$fits of ${scored.length} fit you';
}

/// The canvas picture for a house rule, by its words.
String _ruleArt(String rule) {
  final key = rule.toLowerCase();
  if (key.contains('pet')) {
    return 'pets_none';
  }
  if (key.contains('smok')) {
    return 'smoke_no';
  }
  if (key.contains('drink') || key.contains('alcohol')) {
    return 'drink_no';
  }
  if (key.contains('party') || key.contains('loud') || key.contains('noise')) {
    return 'db_loud';
  }
  if (key.contains('overnight')) {
    return 'db_overnight';
  }
  if (key.contains('guest') || key.contains('visitor')) {
    return 'guests_rare';
  }
  if (key.contains('gate') ||
      key.contains('curfew') ||
      key.contains('late') ||
      key.contains('pm')) {
    return 'curfew_11';
  }
  if (key.contains('non-veg') || key.contains('non veg')) {
    return 'food_non_veg';
  }
  if (key.contains('veg')) {
    return 'food_veg';
  }
  if (key.contains('couple')) {
    return 'who_couple';
  }
  if (key.contains('family') || key.contains('families')) {
    return 'who_family';
  }
  if (key.contains('bachelor') || key.contains('single')) {
    return 'who_single';
  }
  if (key.contains('women') ||
      key.contains('girls') ||
      key.contains('female')) {
    return 'live_women';
  }
  if (key.contains('men') || key.contains('boys') || key.contains('male')) {
    return 'live_men';
  }
  return 'step_rules';
}
