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
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/analytics/analytics_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/discovery_providers.dart';
import 'package:homizi/features/discovery/domain/contact_gate.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/discovery/listing_badges.dart';
import 'package:homizi/features/discovery/listing_detail_gallery.dart';
import 'package:homizi/features/discovery/listing_detail_lower.dart';
import 'package:homizi/features/discovery/listing_detail_sections.dart';
import 'package:homizi/features/discovery/listing_match_providers.dart';
import 'package:homizi/features/discovery/listing_share_sheet.dart';
import 'package:homizi/features/discovery/own_contact_share.dart';
import 'package:homizi/features/explore/explore_gateway.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/listings/domain/photo_caption.dart';
import 'package:homizi/features/listings/published_search.dart';
import 'package:homizi/features/listings/rent_cost_breakdown.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/matching/match_ai.dart';
import 'package:homizi/features/matching/match_ai_facts.dart';
import 'package:homizi/features/matching/match_ai_widgets.dart';
import 'package:homizi/features/nearby/nearby_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/profile_create/verification_gate.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/trust/trust_badge_row.dart';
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
  int? _replyHours;
  List<String>? _galleryLabels;
  int? _commuteMinutes;
  int? _maxCommute;
  MatchAiPlace? _aiPlace;
  List<MatchAiNearby>? _aiNearby;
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
    await gateway.recordView(widget.listingId);
    if (listing == null) {
      return;
    }
    final hours = await gateway.replyHours(listing.hostUserId);
    if (!mounted) {
      return;
    }
    setState(() => _replyHours = hours ?? listing.replyWithinHours);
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

  Future<void> _like(Listing listing) async {
    if (!contactActionsOpen(ref)) {
      await guardVerifiedAction(context, ref, action: () => _like(listing));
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
    setState(() => _note = notice.message);
  }

  Future<void> _skip(Listing listing) async {
    final notice = await ref.read(discoveryProvider.notifier).pass(listing.id);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(homiziText(context, notice.message))),
    );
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

  void _onAiPlace(MatchAiPlace place) {
    if (!mounted) {
      return;
    }
    setState(() => _aiPlace = place);
  }

  void _onAiNearby(List<NearbyCommuteRow> rows) {
    if (!mounted) {
      return;
    }
    setState(() {
      _aiNearby = [
        for (final row in rows)
          if (row.name.trim().isNotEmpty)
            MatchAiNearby(
              kind: row.kind,
              name: row.name,
              km: row.km,
              minutes: row.minutes,
            ),
      ];
    });
  }

  MatchAiRequest? _listingAiRequest(Listing listing, ListingMatch match) {
    final place = _aiPlace;
    final nearby = _aiNearby;
    if (place == null || nearby == null) {
      return null;
    }
    final priorities = ref.watch(searchPrioritiesProvider);
    final saved = [
      for (final row in listing.nearbyPlaces)
        MatchAiNearby(
          kind: row.kind,
          name: row.name,
          km: row.km,
          minutes: row.minutes,
        ),
    ];
    return listingExplainRequest(
      listing: listing,
      match: match,
      viewer: matchAiAnswered(priorities: priorities),
      bio: matchAiBio('', priorities.lifestyleNote),
      place: MatchAiPlace(
        officeLabel: place.officeLabel,
        maxCommuteMinutes: place.maxCommuteMinutes,
        transport: place.transport,
        commuteLabel: place.commuteLabel,
        commuteMinutes: place.commuteMinutes,
        nearby: [...nearby, ...saved],
      ),
    );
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
      return const Scaffold(
        body: LoadingState(message: 'Opening the listing…'),
      );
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
    final matchScore = ref.watch(listingScorerProvider)(listing);
    final areaPoint = publicPin(
      storedLatitude: listing.approxLatitude,
      storedLongitude: listing.approxLongitude,
      city: listing.city,
      locality: listing.locality,
      salt: listing.id,
    );
    final badges = listingBadges(listing, published: publishedHome);
    final saved = discovery.savedIds.contains(listing.id);
    final hours = _replyHours ?? listing.replyWithinHours;
    final labels =
        _galleryLabels ?? galleryLabelsForAssets(listing.photoAssets);
    final cost = publishedHome?.cost ?? rentingCostForListing(listing);
    final showFit = matchScore.showBadge && matchScore.score > 0;
    return HandoffScaffold(
      bottom: ListingActionBar(
        saved: saved,
        busy: discovery.busy,
        note: _note,
        onSkip: () => unawaited(_skip(listing)),
        onSave: () => unawaited(_toggleSave(listing.id)),
        onInterested: () => unawaited(_like(listing)),
        price: formatInr(listing.rentInr),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          ListingDetailGallery(
            assets: listing.photoAssets,
            labels: labels,
            heroTag: listing.heroTag,
            verified: badges.verifiedListing,
            saved: saved,
            onSave: discovery.busy
                ? null
                : () => unawaited(_toggleSave(listing.id)),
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
          FadeUp(
            child: ColoredBox(
              color: HomiziColors.white,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (badges.verified)
                          VerifiedBadge(
                            label: homiziText(context, 'Verified'),
                            showCheck: true,
                          ),
                        if (badges.verifiedListing)
                          const VerifiedBadge(
                            label: 'Verified listing',
                            showCheck: true,
                          ),
                        VerifiedBadge(
                          label: badges.photosVerified
                              ? 'Photos verified'
                              : 'Photos declared',
                          showCheck: badges.photosVerified,
                        ),
                        VerifiedBadge(label: listing.hostKind),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ListingTitleBlock(listing: listing, match: matchScore),
                    const SizedBox(height: 8),
                    ListingPlaceRow(listing: listing),
                    const SizedBox(height: 8),
                    ListingPriceBlock(listing: listing),
                    if (listing.depositInr > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          homiziText(
                            context,
                            'Deposit ${formatInr(listing.depositInr)}',
                          ),
                          style: handoffLabel,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          FadeUp(
            delay: const Duration(milliseconds: 60),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showFit) ...[
                    _FitCard(match: matchScore),
                    const SizedBox(height: 14),
                  ],
                  HandoffSection(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, 'About this room'),
                          style: handoffSectionTitle,
                        ),
                        const SizedBox(height: 10),
                        ListingSpecRow(listing: listing),
                      ],
                    ),
                  ),
                  if (listing.photoAssets.length > 1) ...[
                    const SizedBox(height: 14),
                    Text(
                      homiziText(context, 'Photos by room'),
                      style: handoffSectionTitle,
                    ),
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
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                                    style: handoffBody.copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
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
                  const SizedBox(height: 14),
                  Text(
                    homiziText(context, 'Where it is'),
                    style: handoffSectionTitle,
                  ),
                  const SizedBox(height: 10),
                  ListingPlaceCards(
                    listing: listing,
                    point: areaPoint,
                    onCommute: _onCommute,
                    onPlace: _onAiPlace,
                    onNearby: _onAiNearby,
                  ),
                  MatchAiPlaceLineSlot(
                    request: _listingAiRequest(listing, matchScore),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(
                      context,
                      'The circle is the locality, not the building. The exact point stays hidden until a visit is agreed.',
                    ),
                    style: handoffLabel.copyWith(fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  HandoffSection(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, "What's included"),
                          style: handoffSectionTitle,
                        ),
                        const SizedBox(height: 10),
                        ListingAmenityGrid(listing: listing),
                      ],
                    ),
                  ),
                  if (listing.restrictions.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    HandoffSection(
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                            child: Text(
                              homiziText(context, 'House rules'),
                              style: handoffSectionTitle,
                            ),
                          ),
                          for (var i = 0; i < listing.restrictions.length; i++)
                            HandoffRow(
                              title: homiziText(
                                context,
                                listing.restrictions[i],
                              ),
                              divider: i < listing.restrictions.length - 1,
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ListingHostRow(
                    listing: listing,
                    verifiedHost: badges.hostVerified || badges.verified,
                    replyLabel: hours == null ? null : replyWithinLabel(hours),
                  ),
                  const SizedBox(height: 12),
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
                      style: handoffLabel,
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (showFit)
                    ListingWhyMatch(listing: listing, match: matchScore),
                  MatchAiExplanationSlot(
                    request: _listingAiRequest(listing, matchScore),
                  ),
                  const SizedBox(height: 8),
                  if (!_summaryIsBoilerplate(listing.summary)) ...[
                    Text(
                      homiziText(context, listing.summary),
                      style: handoffBody,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (listing.friendlyTags.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final tag in listing.friendlyTags)
                          Chip(
                            key: Key('detail-tag-$tag'),
                            label: Text(
                              homiziText(context, listingFriendlyTagLabel(tag)),
                            ),
                            side: BorderSide.none,
                            backgroundColor: HomiziColors.accentWash,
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
                    onMessage: () => unawaited(
                      openProfileChat(
                        context,
                        ref,
                        otherUserId: listing.hostUserId,
                        name:
                            match?.otherDisplayName ?? listing.hostDisplayName,
                        avatarUrl: listing.hostAvatarUrl,
                        listingId: listing.id,
                        listingTitle: listing.title,
                      ),
                    ),
                  ),
                  if (match != null)
                    OwnContactShare(
                      match: match,
                      onDeviceOnly:
                          !ref.watch(appConfigProvider).connectsToSupabase ||
                          ref.watch(forceDemoModeProvider),
                    ),
                  const SizedBox(height: 14),
                  HandoffBanner(
                    text: homiziText(
                      context,
                      'Your phone number stays private until you both agree to share.',
                    ),
                    tone: HandoffTone.roommate,
                    icon: Icons.lock_outline,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FitCard extends StatelessWidget {
  const _FitCard({required this.match});

  final ListingMatch match;

  @override
  Widget build(BuildContext context) {
    return HandoffSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    HandoffRing(progress: match.score / 100, size: 72),
                    Text(
                      '${match.score}%',
                      style: handoffTitle.copyWith(fontSize: 19),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'Homizi Fit'),
                      style: handoffSectionTitle,
                    ),
                    Text(
                      homiziText(context, match.summaryLine),
                      style: handoffLabel,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (match.factors.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final factor in match.factors)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        homiziText(
                          context,
                          factor.detail.trim().isEmpty
                              ? factor.label
                              : factor.detail,
                        ),
                        style: handoffBody.copyWith(fontSize: 14.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    HandoffPill(
                      label: homiziText(
                        context,
                        factor.mark == MatchMark.full
                            ? 'Yes'
                            : factor.mark == MatchMark.partial
                            ? 'Close'
                            : 'No',
                      ),
                      tone: factor.mark == MatchMark.full
                          ? HandoffTone.success
                          : HandoffTone.caution,
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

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
