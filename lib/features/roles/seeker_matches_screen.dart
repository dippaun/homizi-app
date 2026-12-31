import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/broker/broker_chip.dart';
import 'package:homizi/features/discovery/match_breakdown_sheet.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/features/listings/published_search.dart';
import 'package:homizi/features/matching/match_controller.dart';
import 'package:homizi/features/matching/match_inputs.dart';
import 'package:homizi/features/owner/demo_listing_memory.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';
import 'package:homizi/features/roles/seeker_providers.dart';
import 'package:homizi/features/seekers/domain/host_property.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';
import 'package:homizi/features/seekers/live_host_seekers.dart';
import 'package:homizi/features/seekers/seeker_board.dart';
import 'package:homizi/features/seekers/seeker_preview_screen.dart';
import 'package:homizi/features/seekers/seeker_score.dart';
import 'package:homizi/features/seekers/seeker_shortlist.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SeekerMatchesScreen extends ConsumerStatefulWidget {
  const SeekerMatchesScreen({
    required this.title,
    this.showBrokerBadge = false,
    this.topMatches = false,
    super.key,
  });

  /// Kept so existing call sites still compile. The visible heading is
  /// Interested Seekers.
  final String title;
  final bool showBrokerBadge;

  /// "Top match profiles": Top matches / Other profiles, ranked by the
  /// host's saved preferred tenant profile.
  final bool topMatches;

  @override
  ConsumerState<SeekerMatchesScreen> createState() =>
      _SeekerMatchesScreenState();
}

class _SeekerMatchesScreenState extends ConsumerState<SeekerMatchesScreen> {
  List<HostProperty> _properties = const [];
  List<SeekerPublicProfile> _seekers = const [];
  String? _propertyId;
  SeekerListFilter _filter = const SeekerListFilter();
  SeekerTab _tab = SeekerTab.all;
  var _topTab = 0;
  String? _error;
  var _loading = true;
  var _gatewayEmpty = false;

  /// Signed in on the real database: homes, seekers and scores all come
  /// from it. Demo mode and tests use the demo gateway instead.
  var _live = false;
  Map<String, LiveSeekerFit> _fits = const {};
  Map<String, LiveSeekerFit> _fitsByHome = const {};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final self = ref.read(sessionProvider).userId;
      if (ref.read(appConfigProvider).connectsToSupabase &&
          !ref.read(forceDemoModeProvider) &&
          self != null &&
          isUuid(self)) {
        await _loadLive();
        return;
      }
      final page = await ref.read(seekerMatchGatewayProvider).load();
      if (!mounted) {
        return;
      }
      final owned = ref.read(demoListingMemoryProvider).homes.values;
      final published = ref.read(publishedSearchProvider);
      final properties = collectHostProperties(
        owned: owned,
        published: published,
      );
      final query = GoRouter.maybeOf(
        context,
      )?.routeInformationProvider.value.uri.queryParameters['listing'];
      // Top match profiles open on the home the priorities were set for.
      final ranked = ref.read(hostTenantPrioritiesProvider);
      final selected = preferredPropertyId(
        properties,
        queryId:
            query ??
            (widget.topMatches && ranked.saved ? ranked.propertyId : null),
      );
      setState(() {
        _properties = properties;
        _seekers = [
          for (final seeker in page.seekers) profileFromMatch(seeker),
        ];
        _propertyId = selected;
        _gatewayEmpty = page.seekers.isEmpty;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'The seeker list could not be loaded.';
        _loading = false;
      });
    }
  }

  /// The owner's own homes, the live seekers and the engine's scores.
  Future<void> _loadLive() async {
    final data = await loadLiveHostSeekers(
      owner: ref.read(ownerGatewayProvider),
      client: Supabase.instance.client,
    );
    if (!mounted) {
      return;
    }
    final query = GoRouter.maybeOf(
      context,
    )?.routeInformationProvider.value.uri.queryParameters['listing'];
    final ranked = ref.read(hostTenantPrioritiesProvider);
    String? selected;
    for (final wanted in [
      query,
      if (widget.topMatches && ranked.saved) ranked.propertyId,
    ]) {
      if (wanted != null && data.properties.any((item) => item.id == wanted)) {
        selected = wanted;
        break;
      }
    }
    if (selected == null) {
      for (final item in data.properties) {
        if (item.live) {
          selected = item.id;
          break;
        }
      }
    }
    selected ??= data.properties.isEmpty ? null : data.properties.first.id;
    setState(() {
      _live = true;
      _properties = data.properties;
      _seekers = data.seekers;
      _fits = data.fits;
      _fitsByHome = data.fitsByHome;
      _propertyId = selected;
      _gatewayEmpty = data.properties.isEmpty;
      _loading = false;
    });
  }

  HostProperty? get _property {
    for (final item in _properties) {
      if (item.id == _propertyId) {
        return item;
      }
    }
    return _properties.isEmpty ? null : _properties.first;
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(seekerDeckProvider);
    final session = ref.watch(matchControllerProvider);
    final hostPriorities = ref.watch(hostTenantPrioritiesProvider);
    final property = _property;
    final all = property == null
        ? const <ScoredSeeker>[]
        : _live
        ? liveScoredSeekers(
            seekers: _seekers,
            fits: _fits,
            fitsByHome: _fitsByHome,
            property: property,
            filter: _filter,
            dismissed: deck.dismissed,
          )
        : scoreSeekers(
            seekers: _seekers,
            property: property,
            filter: _filter,
            dismissed: deck.dismissed,
            priorities: savedHostPriorities(session.host),
            signals: session.signals,
            hostPriorities: hostPriorities,
          );
    // Interested Seekers leaves out anyone who misses a must-have, as
    // before. Top match profiles shows them under Other profiles.
    final scored = widget.topMatches
        ? all
        : [
            for (final row in all)
              if (!(row.priorityMatch?.missesMustHave ?? false) &&
                  !row.missesMust)
                row,
          ];
    final top = [
      for (final row in scored)
        if (row.isTopMatch) row,
    ];
    final others = [
      for (final row in scored)
        if (!row.isTopMatch) row,
    ];
    // Top matches: everyone, best fit first, split by who is moving in.
    final ranked = [...top, ...others]
      ..sort((a, b) => b.fit.percent.compareTo(a.fit.percent));
    final singles = [
      for (final row in ranked)
        if (seekerHousehold(row.profile) == 'single') row,
    ];
    final families = [
      for (final row in ranked)
        if (seekerHousehold(row.profile) == 'family') row,
    ];
    final visible = widget.topMatches
        ? switch (_topTab) {
            1 => singles,
            2 => families,
            _ => ranked,
          }
        : seekersForTab(scored, _tab, deck.shortlisted);
    final best = seekersForTab(scored, SeekerTab.best, deck.shortlisted).length;
    final shortCount = scored
        .where((row) => deck.shortlisted.contains(row.profile.id))
        .length;
    final forHome =
        property != null && !property.sample && property.label.trim().isNotEmpty
        ? property.label.trim()
        : null;
    final trailing = widget.topMatches
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showBrokerBadge) const BrokerChip(),
              IconButton(
                key: const Key('seekers-bell'),
                tooltip: homiziText(context, 'Notifications'),
                onPressed: () {
                  final router = GoRouter.maybeOf(context);
                  if (router != null) {
                    router.push(RoutePaths.notifications);
                  }
                },
                icon: const Icon(Icons.notifications_none, color: Hz.ink),
              ),
              IconButton(
                key: const Key('seekers-open-shortlist'),
                tooltip: homiziText(context, 'Shortlisted'),
                onPressed: () => setState(() => _tab = SeekerTab.shortlisted),
                icon: const Icon(Icons.favorite_border, color: Hz.ink),
              ),
            ],
          );
    return Scaffold(
      key: const Key('interested-seekers'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: HomiziFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.topMatches)
                HzOwnerTitle(
                  plain: 'Top',
                  italic: ranked.isEmpty && !_loading ? '' : 'matches',
                  subtitle: forHome == null || (ranked.isEmpty && !_loading)
                      ? ''
                      : 'For your $forHome',
                  onSubtitle: _properties.length > 1
                      ? () => unawaited(_pickHome())
                      : null,
                  onBack: () => HomiziBackButton.leave(context),
                )
              else
                HzTitleBar(
                  plain: 'People looking for a ',
                  italic: 'home',
                  subtitle: forHome == null ? '' : 'For your $forHome',
                  onBack: () => HomiziBackButton.leave(context),
                  trailing: trailing,
                ),
              Expanded(
                child: _loading
                    ? const RowListSkeleton(
                        padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                      )
                    : _error != null
                    ? ErrorState(
                        title: 'Seekers unavailable',
                        message: _error!,
                        onRetry: () => unawaited(_load()),
                      )
                    : widget.topMatches && (_gatewayEmpty || ranked.isEmpty)
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                        children: [
                          HzOwnerEmpty(
                            key: const Key('seekers-empty'),
                            art: 'live_any',
                            badge: 'Same city only',
                            title: 'No matched tenants',
                            italic: 'yet',
                            body:
                                'Tenants whose budget and needs fit your home show up here. A full listing gets matched sooner.',
                            steps: const [
                              ('step_photo', 'Add photos', 'Every room'),
                              (
                                'step_rules',
                                'Finish details',
                                'Rules, amenities',
                              ),
                              (
                                'scene_verified',
                                'Get matched',
                                'Verified tenants',
                              ),
                            ],
                            cta: property == null || _gatewayEmpty
                                ? 'Post a listing'
                                : 'Improve my listing',
                            onCta: () => context.push(
                              property == null || _gatewayEmpty
                                  ? RoutePaths.postProperty
                                  : '${RoutePaths.listingEditor}?id=${property.id}',
                            ),
                            footnote: 'We never share your number',
                          ),
                        ],
                      )
                    : _gatewayEmpty
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
                        children: [
                          HzEmptyPage(
                            key: const Key('seekers-empty'),
                            art: 'live_any',
                            badge: 'Same city only',
                            title: _live ? 'No homes' : 'No matched tenants',
                            italic: 'yet',
                            body: _live
                                ? 'Post a home and the people who fit it show up here.'
                                : 'No discoverable briefs match your listings yet.',
                            steps: const [
                              ('step_photo', 'Add photos', 'Every room'),
                              (
                                'step_rules',
                                'Finish details',
                                'Rules, amenities',
                              ),
                              (
                                'scene_verified',
                                'Get matched',
                                'Verified tenants',
                              ),
                            ],
                            cta: 'Post a listing',
                            onCta: () => context.push(RoutePaths.postProperty),
                            footnote: 'We never share your number',
                          ),
                        ],
                      )
                    : ListView(
                        key: const Key('seekers-shot'),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                        children: [
                          if (widget.topMatches)
                            _OwnerMatchesBanner(rows: ranked)
                          else
                            _MatchesBanner(
                              heading: widget.topMatches
                                  ? 'Top match profiles'
                                  : 'Interested Seekers',
                              title: widget.topMatches
                                  ? '${top.length} ${top.length == 1 ? 'tenant fits' : 'tenants fit'} your home'
                                  : '${scored.length} ${scored.length == 1 ? 'person is' : 'people are'} looking',
                              ranked: widget.topMatches
                                  ? _live
                                        ? 'Ranked by how well each person fits this home'
                                        : hostPriorities.saved
                                        ? 'Ranked by your priorities'
                                        : 'Ranked by your listing until you set priorities'
                                  : 'People looking for a place like yours',
                              note:
                                  'Contact stays hidden until you both match and they share it.',
                            ),
                          const SizedBox(height: 14),
                          if (property != null && !widget.topMatches)
                            _Selectors(
                              properties: _properties,
                              selected: property,
                              filterOn: !_filter.isDefault,
                              onCity: (city) {
                                final next = propertyInCity(_properties, city);
                                if (next != null) {
                                  setState(() => _propertyId = next.id);
                                }
                              },
                              onProperty: (id) =>
                                  setState(() => _propertyId = id),
                              onFilter: () => unawaited(_openFilter()),
                            ),
                          if (!widget.topMatches) const SizedBox(height: 12),
                          if (widget.topMatches)
                            _KindChips(
                              index: _topTab,
                              all: ranked.length,
                              singles: singles.length,
                              families: families.length,
                              onChanged: (value) =>
                                  setState(() => _topTab = value),
                            )
                          else
                            _TabBar(
                              tab: _tab,
                              all: scored.length,
                              best: best,
                              shortlisted: shortCount,
                              onChanged: (tab) => setState(() => _tab = tab),
                            ),
                          const SizedBox(height: 12),
                          if (visible.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: HzEmptyLine(
                                key: const Key('seekers-tab-empty'),
                                homiziText(
                                  context,
                                  _live && property != null && !property.live
                                      ? 'Publish this home to see the people who fit it.'
                                      : widget.topMatches
                                      ? 'No one in this group yet.'
                                      : _tab == SeekerTab.shortlisted
                                      ? 'No shortlisted seekers for this home yet.'
                                      : 'No seekers in this view.',
                                ),
                              ),
                            )
                          else
                            for (final row in visible)
                              if (widget.topMatches)
                                _TopSeekerCard(
                                  row: row,
                                  saved: deck.shortlisted.contains(
                                    row.profile.id,
                                  ),
                                  onSave: () => ref
                                      .read(seekerDeckProvider.notifier)
                                      .toggleShortlist(row.profile.id),
                                  onOpen: () => _open(row, property!),
                                )
                              else
                                _SeekerCard(
                                  row: row,
                                  saved: deck.shortlisted.contains(
                                    row.profile.id,
                                  ),
                                  onSave: () => ref
                                      .read(seekerDeckProvider.notifier)
                                      .toggleShortlist(row.profile.id),
                                  onOpen: () => _open(row, property!),
                                ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Top matches for an owner with more than one home: pick which one.
  Future<void> _pickHome() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in _properties)
                ListTile(
                  key: Key('seeker-listing-${item.id}'),
                  title: Text(item.label),
                  trailing: item.id == _propertyId
                      ? const Icon(Icons.check_rounded, color: Hz.accent)
                      : null,
                  onTap: () => Navigator.of(sheet).pop(item.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _propertyId = picked);
    }
  }

  Future<void> _openFilter() async {
    final next = await showHomiziSheet<SeekerListFilter>(
      context: context,
      backgroundColor: HomiziColors.white,
      builder: (context) => _FilterSheet(initial: _filter),
    );
    if (next == null || !mounted) {
      return;
    }
    setState(() => _filter = next);
  }

  void _open(ScoredSeeker row, HostProperty property) {
    final args = SeekerPreviewArgs(
      profile: row.profile,
      property: property,
      fit: row.fit,
      fromEngine: _live,
    );
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(RoutePaths.seekerPreview(row.profile.id), extra: args);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            SeekerPreviewScreen(requirementId: row.profile.id, args: args),
      ),
    );
  }
}

class _Selectors extends StatelessWidget {
  const _Selectors({
    required this.properties,
    required this.selected,
    required this.filterOn,
    required this.onCity,
    required this.onProperty,
    required this.onFilter,
  });

  final List<HostProperty> properties;
  final HostProperty selected;
  final bool filterOn;
  final ValueChanged<String> onCity;
  final ValueChanged<String> onProperty;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    final cities = <String>[];
    for (final item in properties) {
      if (!cities.any((city) => sameSeekerCity(city, item.city))) {
        cities.add(item.city);
      }
    }
    cities.sort();
    final inCity = [
      for (final item in properties)
        if (sameSeekerCity(item.city, selected.city)) item,
    ];
    return Row(
      children: [
        _MenuChip(
          menuKey: const Key('seeker-city'),
          icon: Icons.location_on_outlined,
          label: selected.city,
          expand: false,
          items: [
            for (final city in cities)
              PopupMenuItem<String>(
                key: Key('seeker-city-$city'),
                value: city,
                child: Text(homiziText(context, city)),
              ),
          ],
          onSelected: onCity,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MenuChip(
            menuKey: const Key('seeker-listing'),
            icon: Icons.home_outlined,
            label: selected.label,
            items: [
              for (final item in inCity)
                PopupMenuItem<String>(
                  key: Key('seeker-listing-${item.id}'),
                  value: item.id,
                  child: Text(homiziText(context, item.label)),
                ),
            ],
            onSelected: onProperty,
          ),
        ),
        IconButton(
          key: const Key('seeker-filter'),
          tooltip: homiziText(context, 'Filter'),
          onPressed: onFilter,
          style: IconButton.styleFrom(
            backgroundColor: filterOn
                ? HomiziColors.accentWash
                : HomiziColors.soft,
            foregroundColor: HomiziColors.ink,
          ),
          icon: const Icon(Icons.tune),
        ),
      ],
    );
  }
}

class _MenuChip extends StatelessWidget {
  const _MenuChip({
    required this.menuKey,
    required this.icon,
    required this.label,
    required this.items,
    required this.onSelected,
    this.expand = true,
  });

  final Key menuKey;
  final IconData icon;
  final String label;
  final List<PopupMenuEntry<String>> items;
  final ValueChanged<String> onSelected;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      homiziText(context, label),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: HomiziColors.ink,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    );
    return PopupMenuButton<String>(
      key: menuKey,
      onSelected: onSelected,
      itemBuilder: (context) => items,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: HomiziColors.soft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: HomiziColors.logoOrange),
            const SizedBox(width: 6),
            if (expand) Expanded(child: text) else text,
            const Icon(Icons.expand_more, size: 18, color: HomiziColors.muted),
          ],
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.tab,
    required this.all,
    required this.best,
    required this.shortlisted,
    required this.onChanged,
  });

  final SeekerTab tab;
  final int all;
  final int best;
  final int shortlisted;
  final ValueChanged<SeekerTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Tab(
          tabKey: const Key('seeker-tab-all'),
          label: 'All Seekers ($all)',
          selected: tab == SeekerTab.all,
          onTap: () => onChanged(SeekerTab.all),
        ),
        _Tab(
          tabKey: const Key('seeker-tab-best'),
          label: 'Best Matches ($best)',
          selected: tab == SeekerTab.best,
          onTap: () => onChanged(SeekerTab.best),
        ),
        _Tab(
          tabKey: const Key('seeker-tab-shortlist'),
          label: 'Shortlisted ($shortlisted)',
          selected: tab == SeekerTab.shortlisted,
          onTap: () => onChanged(SeekerTab.shortlisted),
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.tabKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key tabKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: selected ? HomiziColors.white : HomiziColors.clear,
            borderRadius: BorderRadius.circular(16),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: HomiziColors.shadow,
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            key: tabKey,
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Text(
                homiziText(context, label),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? HomiziColors.ink : HomiziColors.muted,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeekerCard extends StatelessWidget {
  const _SeekerCard({
    required this.row,
    required this.saved,
    required this.onSave,
    required this.onOpen,
  });

  final ScoredSeeker row;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return _CanvasSeekerCard(
      row: row,
      saved: saved,
      onSave: onSave,
      onOpen: onOpen,
    );
  }
}

/// The canvas match card: round photo, name and age, one muted line,
/// picture traits, the water score, then "Why N% fit" and Shortlist.
class _CanvasSeekerCard extends StatefulWidget {
  const _CanvasSeekerCard({
    required this.row,
    required this.saved,
    required this.onSave,
    required this.onOpen,
    this.onChat,
  });

  final ScoredSeeker row;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback onOpen;
  final VoidCallback? onChat;

  @override
  State<_CanvasSeekerCard> createState() => _CanvasSeekerCardState();
}

class _CanvasSeekerCardState extends State<_CanvasSeekerCard> {
  var _why = false;

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final profile = row.profile;
    final percent = row.fit.percent;
    final first = profile.name.trim().split(' ').first;
    final line = [
      if (engineShowsDetail(EngineDetail.occupation)) profile.occupationLabel,
      if (profile.hasBudget) profile.budgetText,
      if (profile.moveInLabel.trim().isNotEmpty)
        'moves ${profile.moveInLabel.trim()}',
    ].where((part) => part.trim().isNotEmpty).join(' · ');
    final place = profile.localities.isEmpty
        ? profile.city.trim()
        : profile.localities.first.trim();
    final traits = <(String, String)>[
      if (profile.lifestyleKnown)
        profile.wantsNonVeg ? ('food_non_veg', 'Non-veg') : ('food_veg', 'Veg'),
      if (profile.lifestyleKnown)
        profile.smokes
            ? ('smoke_yes', 'Smokes')
            : ('smoke_no', "Doesn't smoke"),
      if (profile.hasPets) ('pets_ok', 'Has pets'),
      if (place.isNotEmpty) ('role_home', place),
    ].take(3).toList();
    final misses =
        (row.priorityMatch?.missesMustHave ?? false) || row.missesMust;
    final engine = row.engineFit;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: Hz.card(),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  key: Key('seeker-card-${profile.id}'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: widget.onOpen,
                  child: Row(
                    children: [
                      Align(
                        alignment: Alignment.topCenter,
                        child: _avatar(profile),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    profile.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Hz.display.copyWith(fontSize: 15.5),
                                  ),
                                ),
                                if (profile.age != null)
                                  Text(
                                    ', ${profile.age}',
                                    style: Hz.display.copyWith(fontSize: 15.5),
                                  ),
                                if (profile.verified) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 16,
                                    color: Color(0xFF1E6B3A),
                                  ),
                                ],
                              ],
                            ),
                            if (line.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                homiziText(context, line),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  height: 1.35,
                                  color: Hz.muted,
                                ),
                              ),
                            ],
                            if (traits.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final trait in traits)
                                    Expanded(child: _trait(context, trait)),
                                  for (var i = traits.length; i < 3; i++)
                                    const Spacer(),
                                ],
                              ),
                            ],
                            if (misses) ...[
                              const SizedBox(height: 6),
                              Text(
                                homiziText(
                                  context,
                                  'Misses something they need',
                                ),
                                key: Key('seeker-must-miss-${profile.id}'),
                                style: const TextStyle(
                                  color: Hz.danger,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        key: Key('seeker-match-${profile.id}'),
                        onTap: () => _openSeekerWhy(context, row),
                        child: HomiziWaterScore(percent: percent, size: 46),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFF0EBE6),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    InkWell(
                      key: Key('seeker-why-${profile.id}'),
                      onTap: () {
                        if (engine == null) {
                          _openSeekerWhy(context, row);
                          return;
                        }
                        setState(() => _why = !_why);
                      },
                      child: SizedBox(
                        height: 44,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              homiziText(context, 'Why $percent% fit'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Hz.ink,
                              ),
                            ),
                            const SizedBox(width: 6),
                            AnimatedRotation(
                              turns: _why ? 0.5 : 0,
                              duration: const Duration(milliseconds: 300),
                              child: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: Hz.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (widget.onChat != null) ...[
                      _pill(
                        key: Key('seeker-message-${profile.id}'),
                        icon: Icons.chat_bubble_outline_rounded,
                        label: 'Message',
                        onTap: widget.onChat!,
                      ),
                      const SizedBox(width: 8),
                    ],
                    _pill(
                      key: Key('seeker-shortlist-${profile.id}'),
                      icon: widget.saved
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      label: widget.saved ? 'Shortlisted' : 'Shortlist',
                      on: widget.saved,
                      onTap: widget.onSave,
                    ),
                  ],
                ),
                if (_why && engine != null) ...[
                  const SizedBox(height: 4),
                  HostFitReasonBlock(fit: engine),
                ],
                if (widget.onChat != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    key: Key('seeker-number-hidden-${profile.id}'),
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 14,
                        color: Hz.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          homiziText(
                            context,
                            "$first's number stays hidden until you match and $first shares it.",
                          ),
                          style: const TextStyle(fontSize: 12, color: Hz.muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatar(SeekerPublicProfile profile) {
    final frames = homiziCardPhotos(
      [profile.photoAsset],
      seed: profile.id,
      person: true,
    );
    final name = profile.name.trim();
    return SizedBox(
      width: 64,
      height: 64,
      child: ClipOval(
        child: ColoredBox(
          color: const Color(0xFFFFE6DA),
          child: ListingPhoto(
            asset: frames.isEmpty ? null : frames.first,
            fallbackAsset: homiziFallbackPhoto(
              '${profile.id}-stand-in',
              person: true,
            ),
            initialLetter: name.isEmpty ? '?' : name[0].toUpperCase(),
            semanticLabel: profile.name,
            alignment: const Alignment(0, -0.4),
          ),
        ),
      ),
    );
  }

  Widget _trait(BuildContext context, (String, String) trait) {
    return Column(
      children: [
        HzArt(trait.$1, size: 28),
        const SizedBox(height: 2),
        Text(
          homiziText(context, trait.$2),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10.5,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: Color(0xFF7A2A0E),
          ),
        ),
      ],
    );
  }

  Widget _pill({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool on = false,
  }) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: key,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on ? const Color(0xFFFFF1EB) : Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on ? const Color(0xFFF2B79F) : Hz.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: on ? const Color(0xFFB3330F) : Hz.ink,
              ),
              const SizedBox(width: 6),
              Text(
                homiziText(context, label),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: on ? const Color(0xFFB3330F) : Hz.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});

  final SeekerListFilter initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late SeekerListFilter _draft = widget.initial;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            homiziText(context, 'Filter seekers'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('seeker-filter-verified'),
            contentPadding: EdgeInsets.zero,
            title: Text(homiziText(context, 'Verified seekers')),
            value: _draft.verifiedOnly,
            activeThumbColor: HomiziColors.success,
            onChanged: (value) =>
                setState(() => _draft = _draft.copyWith(verifiedOnly: value)),
          ),
          SwitchListTile(
            key: const Key('seeker-filter-budget'),
            contentPadding: EdgeInsets.zero,
            title: Text(homiziText(context, 'Budget covers this rent')),
            value: _draft.budgetFits,
            activeThumbColor: HomiziColors.success,
            onChanged: (value) =>
                setState(() => _draft = _draft.copyWith(budgetFits: value)),
          ),
          const SizedBox(height: 8),
          Text(
            homiziText(context, 'Profession'),
            style: const TextStyle(color: HomiziColors.muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final item in const ['any', 'working', 'student'])
                ChoiceChip(
                  key: Key('seeker-filter-$item'),
                  label: Text(
                    homiziText(
                      context,
                      item == 'any'
                          ? 'Any'
                          : item == 'working'
                          ? 'Working'
                          : 'Student',
                    ),
                  ),
                  selected: _draft.profession == item,
                  onSelected: (_) => setState(
                    () => _draft = _draft.copyWith(profession: item),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('seeker-filter-apply'),
            style: FilledButton.styleFrom(
              backgroundColor: HomiziColors.accent,
              foregroundColor: HomiziColors.onPrimary,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => Navigator.of(context).pop(_draft),
            child: Text(homiziText(context, 'Apply')),
          ),
        ],
      ),
    );
  }
}

/// The orange "Ranked by HOMIZI fit" card at the top of the list.
class _MatchesBanner extends StatelessWidget {
  const _MatchesBanner({
    required this.heading,
    required this.title,
    required this.ranked,
    required this.note,
  });

  final String heading;
  final String title;
  final String ranked;
  final String note;

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Hz.orange, Hz.accent, Color(0xFFB8340E)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40D63E12),
            blurRadius: 24,
            offset: Offset(0, 12),
            spreadRadius: -8,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, heading),
                  style: white.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: const Color(0xE6FFFFFF),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, title),
                  style: white.copyWith(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, ranked),
                  style: white.copyWith(fontSize: 13, height: 1.35),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(context, note),
                  style: white.copyWith(
                    fontSize: 12,
                    height: 1.35,
                    color: const Color(0xD9FFFFFF),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const HzArt('bhk_3', size: 104),
        ],
      ),
    );
  }
}

class _TopSeekerCard extends StatelessWidget {
  const _TopSeekerCard({
    required this.row,
    required this.saved,
    required this.onSave,
    required this.onOpen,
  });

  final ScoredSeeker row;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return _CanvasSeekerCard(
      row: row,
      saved: saved,
      onSave: onSave,
      onOpen: onOpen,
    );
  }
}

/// Single or family from what the seeker said they move in with
/// (`lookingWith`). Empty when they did not say.
String seekerHousehold(SeekerPublicProfile profile) {
  final mates = profile.lookingWith.toLowerCase();
  if (mates.contains('family') || mates.contains('kids')) {
    return 'family';
  }
  if (mates.contains('solo') || mates.contains('alone')) {
    return 'single';
  }
  return '';
}

/// "Ranked by HOMIZI fit": how many tenants fit, their faces and the
/// living-room picture.
class _OwnerMatchesBanner extends StatelessWidget {
  const _OwnerMatchesBanner({required this.rows});

  final List<ScoredSeeker> rows;

  @override
  Widget build(BuildContext context) {
    final verified = rows.where((row) => row.profile.verified).length;
    final count = verified > 0 ? verified : rows.length;
    final noun = verified > 0 ? 'verified tenant' : 'tenant';
    final faces = [
      for (final row in rows.take(3))
        if (row.profile.photoAsset.trim().isNotEmpty) row.profile,
    ];
    return Container(
      key: const Key('seekers-owner-banner'),
      padding: const EdgeInsets.fromLTRB(18, 18, 10, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
          stops: [0, 0.45, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x42D63E12),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, 'Ranked by HOMIZI Fit').toUpperCase(),
                  style: Hz.label.copyWith(color: const Color(0xFFFFE6DA)),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(
                    context,
                    '$count ${count == 1 ? '$noun fits' : '${noun}s fit'} your home',
                  ),
                  style: Hz.display.copyWith(
                    fontSize: 19,
                    height: 1.25,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(
                    context,
                    'Budget, commute and house rules checked. Numbers stay hidden until they reply.',
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: Color(0xE0FFFFFF),
                  ),
                ),
                if (faces.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 32,
                    width: 32.0 + (faces.length - 1) * 24,
                    child: Stack(
                      children: [
                        for (var i = 0; i < faces.length; i++)
                          Positioned(
                            left: i * 24.0,
                            child: HzPhoto(
                              photo: faces[i].photoAsset,
                              name: faces[i].name,
                              size: 32,
                              border: 2.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          const HzArt('splash_flatmates', size: 110),
        ],
      ),
    );
  }
}

/// All · Singles · Family chips; the chosen one orange with a count.
class _KindChips extends StatelessWidget {
  const _KindChips({
    required this.index,
    required this.all,
    required this.singles,
    required this.families,
    required this.onChanged,
  });

  final int index;
  final int all;
  final int singles;
  final int families;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(int i, String label, int count, Key key) {
      final on = index == i;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          key: key,
          onTap: () => onChanged(i),
          child: Container(
            height: 36,
            padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
            decoration: BoxDecoration(
              color: on ? Hz.accent : Colors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? Hz.accent : Hz.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  homiziText(context, label),
                  style: TextStyle(
                    color: on ? Colors.white : Hz.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: on
                        ? const Color(0x33FFFFFF)
                        : const Color(0xFFF1EEEA),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: on ? Colors.white : Hz.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Singles and Family show only when seekers said who moves in with them.
    final split = singles + families > 0;
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            chip(0, 'All', all, const Key('seeker-tab-all-top')),
            if (split) ...[
              chip(1, 'Singles', singles, const Key('seeker-tab-singles')),
              chip(2, 'Family', families, const Key('seeker-tab-family')),
            ],
          ],
        ),
      ),
    );
  }
}

void _openSeekerWhy(BuildContext context, ScoredSeeker row) {
  final engine = row.engineFit;
  if (engine != null && engine.factors.isNotEmpty) {
    unawaited(showWhyThisMatch(context, engine));
    return;
  }
  final report = row.report;
  if (report == null || !report.visible) {
    return;
  }
  showMatchBreakdown(context, match: listingMatchFromReport(report));
}
