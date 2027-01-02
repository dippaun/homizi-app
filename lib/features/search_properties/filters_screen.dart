import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/profile_records.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/explore/explore_gateway.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/search_properties/search_draft.dart';
import 'package:homizi/features/search_properties/search_entry.dart';
import 'package:homizi/features/search_properties/search_persist.dart';
import 'package:homizi/features/search_properties/search_rank.dart';
import 'package:homizi/features/search_properties/search_store.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// Home type on the canvas Filters page and how it maps onto the saved
/// search: a room, a whole flat, a house, or a shared room (PG).
enum FilterHomeType { room, flat, villa, pg }

FilterHomeType? filterHomeTypeOf(PropertySearch s) {
  if (s.occupancy == OccupancyChoice.separateRoom ||
      s.occupancy == OccupancyChoice.masterWc) {
    return FilterHomeType.room;
  }
  if (s.occupancy == OccupancyChoice.sharedRoom) {
    return FilterHomeType.pg;
  }
  if (s.propertyKind == PropertyKindChoice.individualHouse) {
    return FilterHomeType.villa;
  }
  if (s.occupancy == OccupancyChoice.entire) {
    return FilterHomeType.flat;
  }
  return null;
}

PropertySearch withHomeType(PropertySearch s, FilterHomeType? type) {
  return switch (type) {
    null => s.copyWith(
      occupancy: OccupancyChoice.anyBudget,
      propertyKind: s.propertyKind == PropertyKindChoice.individualHouse
          ? PropertyKindChoice.anyBudget
          : s.propertyKind,
    ),
    FilterHomeType.room => s.copyWith(occupancy: OccupancyChoice.separateRoom),
    FilterHomeType.pg => s.copyWith(occupancy: OccupancyChoice.sharedRoom),
    FilterHomeType.flat => s.copyWith(
      occupancy: OccupancyChoice.entire,
      propertyKind: s.propertyKind == PropertyKindChoice.individualHouse
          ? PropertyKindChoice.anyBudget
          : s.propertyKind,
    ),
    FilterHomeType.villa => s.copyWith(
      occupancy: OccupancyChoice.entire,
      propertyKind: PropertyKindChoice.individualHouse,
    ),
  };
}

/// Canvas must-haves in canvas order: (saved key, art, label).
const _insideFlat = <(String, String, String)>[
  ('Wi-Fi', 'am_wifi', 'Wi-Fi'),
  ('AC', 'am_ac', 'AC'),
  ('Fan', 'am_fan', 'Fan'),
  ('Refrigerator', 'am_fridge', 'Fridge'),
  ('Washing Machine', 'am_washing', 'Washer'),
  ('TV', 'am_tv', 'TV'),
  ('Geyser', 'am_geyser', 'Geyser'),
  ('RO water', 'am_ro', 'RO water'),
  ('Piped gas', 'am_gas', 'Piped gas'),
  ('Balcony', 'am_balcony', 'Balcony'),
  ('Cleaning Maid', 'am_maid', 'Housekeeping'),
  ('Cook', 'cook_hired', 'Cook'),
];

const _inSociety = <(String, String, String)>[
  ('Lift', 'am_lift', 'Lift'),
  ('Security (24×7)', 'am_security', 'Security'),
  ('Power Backup', 'am_power', 'Power backup'),
  ('Gym', 'am_gym', 'Gym'),
  ('Parking', 'park_car', 'Car parking'),
  ('Bike parking', 'park_bike', 'Bike parking'),
  ('Biometric', 'am_biometric', 'Biometric'),
  ('Swimming pool', 'am_pool', 'Swimming pool'),
];

/// Canvas Filters (Filters.dc.html): home type, bedrooms, rent with a
/// slider and quick picks, furnishing and must-haves, then "Show N homes".
/// It edits the saved search, saves it on this device and the account, and
/// opens the Search tab results.
class FiltersScreen extends ConsumerStatefulWidget {
  const FiltersScreen({super.key});

  @override
  ConsumerState<FiltersScreen> createState() => _FiltersScreenState();
}

class _FiltersScreenState extends ConsumerState<FiltersScreen> {
  PropertySearch? _draft;
  var _busy = false;
  var _loading = false;

  PropertySearch get draft => _draft ?? const PropertySearch();

  @override
  void initState() {
    super.initState();
    _draft = ref.read(shownPropertySearchProvider);
  }

  /// The search to edit: this device's copy, else the one saved on the
  /// account, else one seeded from the sign-up answers. A first search
  /// starts from the defaults.
  Future<void> _load() async {
    _loading = true;
    PropertySearch? saved;
    try {
      saved = await loadEntrySearch(
        store: ref.read(propertySearchStoreProvider),
        gateway: _gateway(),
        personal: ref.read(personalizationProvider),
        tenant: await _tenantPreferences(),
      );
    } on Object {
      saved = null;
    }
    if (!mounted || _draft != null) {
      return;
    }
    setState(() => _draft = saved ?? const PropertySearch());
  }

  Future<TenantPreferences?> _tenantPreferences() async {
    try {
      final profile = await ref
          .read(accountGatewayProvider)
          .loadTenantProfile();
      return profile.preferences;
    } on Object {
      return null;
    }
  }

  void _edit(PropertySearch next) => setState(() => _draft = next);

  ExploreGateway? _gateway() {
    try {
      return ref.read(exploreGatewayProvider);
    } on Object {
      return null;
    }
  }

  Future<void> _apply() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final saved = await persistPropertySearch(
      store: ref.read(propertySearchStoreProvider),
      gateway: _gateway(),
      draft: draft,
    );
    if (!mounted) {
      return;
    }
    ref.read(shownPropertySearchProvider.notifier).replace(saved);
    ref.invalidate(savedPropertySearchProvider);
    ref.read(listingFilterProvider.notifier).replace(saved.toListingFilters());
    final listings = ref
        .read(discoveryProvider)
        .visibleFeed(ref.read(discoveryProvider).listings);
    ref
        .read(rankedHomesProvider.notifier)
        .replace(
          listings.isEmpty
              ? const <RankedHome>[]
              : rankHomes(listings: listings, search: saved),
        );
    setState(() => _busy = false);
    // The canvas Results (Search tab) show the homes that fit.
    context.go(RoutePaths.explore);
  }

  void _toggleAmenity(String amenity) {
    final next = {...draft.amenities};
    if (!next.remove(amenity)) {
      next.add(amenity);
    }
    _edit(draft.copyWith(amenities: next));
  }

  void _clear() {
    final base = draft;
    _edit(
      base.copyWith(
        occupancy: OccupancyChoice.anyBudget,
        propertyKind: PropertyKindChoice.anyBudget,
        budgetMaxInr: searchBudgetCeiling,
        furnishing: FurnishingChoice.anyBudget,
        amenities: const <String>{},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(currentRoleProvider) != HomiziRole.tenant) {
      return const SearchTenantPrompt();
    }
    if (_draft == null) {
      if (!_loading) {
        unawaited(_load());
      }
      // Saved answers are read before any filter shows, so nothing flashes
      // from the defaults to the saved search.
      return const Scaffold(
        key: Key('filters-loading'),
        backgroundColor: Colors.white,
        body: SafeArea(child: FormSkeleton()),
      );
    }
    // The same homes the results deck shows: published, in the viewer's
    // city, not already liked or hidden. Other cities never count.
    final filters = draft.toListingFilters();
    final count = ref
        .watch(locatedListingsProvider)
        .where(filters.matches)
        .length;
    final type = filterHomeTypeOf(draft);
    // "Avg ₹24k here": the mean rent of the live homes in the viewer's city.
    final rents = [
      for (final home in ref.watch(locatedListingsProvider))
        if (home.rentInr > 0) home.rentInr,
    ];
    final average = rents.isEmpty
        ? null
        : (rents.reduce((a, b) => a + b) / rents.length / 1000).round() * 1000;
    return Scaffold(
      key: const Key('filters-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: homiziText(context, 'Close'),
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: const Key('filters-close'),
                      onTap: () => HomiziBackButton.leave(context),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFECE6E0)),
                        ),
                        child: const Icon(Icons.close, size: 20, color: Hz.ink),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      homiziText(context, 'Filters'),
                      style: Hz.display.copyWith(fontSize: 19),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('filters-clear'),
                    onTap: _clear,
                    child: Text(
                      homiziText(context, 'Clear all'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  const _Head('Home type'),
                  Row(
                    children: [
                      for (final (t, art, label) in const [
                        (FilterHomeType.room, 'home_room', 'Room'),
                        (FilterHomeType.flat, 'home_flat', 'Flat'),
                        (FilterHomeType.villa, 'home_villa', 'Villa'),
                        (FilterHomeType.pg, 'home_pg', 'PG'),
                      ])
                        Expanded(
                          child: _ArtPick(
                            pickKey: Key('filters-type-${t.name}'),
                            art: art,
                            label: label,
                            selected: type == t,
                            onTap: () => _edit(
                              withHomeType(draft, type == t ? null : t),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (type != FilterHomeType.room &&
                      type != FilterHomeType.pg) ...[
                    const _Head('Bedrooms'),
                    Row(
                      children: [
                        for (final kind in const [
                          PropertyKindChoice.rk1,
                          PropertyKindChoice.bhk1,
                          PropertyKindChoice.bhk2,
                          PropertyKindChoice.bhk3,
                        ]) ...[
                          if (kind != PropertyKindChoice.rk1)
                            const SizedBox(width: 8),
                          Expanded(
                            child: _Pill(
                              pillKey: Key('filters-bhk-${kind.name}'),
                              label: kind.label,
                              on: draft.propertyKind == kind,
                              onTap: () => _edit(
                                draft.copyWith(
                                  propertyKind: draft.propertyKind == kind
                                      ? PropertyKindChoice.anyBudget
                                      : kind,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const _Head('Rent per month'),
                  _RentCard(
                    max: draft.budgetMaxInr,
                    average: average,
                    onChanged: (v) => _edit(draft.copyWith(budgetMaxInr: v)),
                  ),
                  const _Head('Furnishing'),
                  Row(
                    children: [
                      for (final (f, art, label) in const [
                        (FurnishingChoice.furnished, 'furnished', 'Furnished'),
                        (FurnishingChoice.semi, 'semi_furnished', 'Semi'),
                        (FurnishingChoice.unfurnished, 'unfurnished', 'Empty'),
                      ])
                        Expanded(
                          child: _ArtPick(
                            pickKey: Key('filters-furnishing-${f.name}'),
                            art: art,
                            label: label,
                            selected: draft.furnishing == f,
                            onTap: () => _edit(
                              draft.copyWith(
                                furnishing: draft.furnishing == f
                                    ? FurnishingChoice.anyBudget
                                    : f,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const _Head('Must have'),
                  _AmenityGroup(
                    title: 'Inside the flat',
                    hint: 'Tick your must-haves',
                    items: _insideFlat,
                    picked: draft.amenities,
                    onToggle: _toggleAmenity,
                  ),
                  const SizedBox(height: 8),
                  _AmenityGroup(
                    title: 'In the society',
                    items: _inSociety,
                    picked: draft.amenities,
                    onToggle: _toggleAmenity,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
              ),
              child: HzSignupButton(
                buttonKey: const Key('filters-show'),
                label: _busy
                    ? homiziText(context, 'Saving…')
                    : homiziText(
                        context,
                        count == 1 ? 'Show 1 home' : 'Show $count homes',
                      ),
                onPressed: () => unawaited(_apply()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Text(
        homiziText(context, text),
        style: Hz.display.copyWith(fontSize: 16),
      ),
    );
  }
}

/// A picture with its label; the picked one lifts with an orange glow, a
/// red label and an orange bar, or a tick for must-haves.
class _ArtPick extends StatelessWidget {
  const _ArtPick({
    required this.pickKey,
    required this.art,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tick = false,
  });

  final Key pickKey;
  final String art;
  final String label;
  final bool selected;
  final bool tick;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        key: pickKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: const Duration(milliseconds: 250),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: selected
                          ? const [
                              BoxShadow(
                                color: Color(0x33F75620),
                                blurRadius: 18,
                                spreadRadius: -2,
                                offset: Offset(0, 8),
                              ),
                            ]
                          : null,
                    ),
                    child: HzArt(art, size: 46),
                  ),
                ),
                if (tick && selected)
                  Positioned(
                    right: -8,
                    top: -4,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: const BoxDecoration(
                        color: Hz.orange,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 11,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(context, label),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.15,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? const Color(0xFFCC3015) : Hz.ink,
              ),
            ),
            if (!tick) ...[
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: selected ? 16 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: Hz.orange,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A canvas must-have block: a small bold title (with "Tick your
/// must-haves" on the first) over a four-across grid of pictures.
class _AmenityGroup extends StatelessWidget {
  const _AmenityGroup({
    required this.title,
    required this.items,
    required this.picked,
    required this.onToggle,
    this.hint,
  });

  final String title;
  final String? hint;
  final List<(String, String, String)> items;
  final Set<String> picked;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                homiziText(context, title),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                ),
              ),
            ),
            if (hint != null)
              Text(
                homiziText(context, hint!),
                style: const TextStyle(fontSize: 12, color: Hz.muted),
              ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.92,
          children: [
            for (final (key, art, label) in items)
              _ArtPick(
                pickKey: Key('filters-amenity-$key'),
                art: art,
                label: label,
                selected: picked.contains(key),
                tick: true,
                onTap: () => onToggle(key),
              ),
          ],
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.pillKey,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final Key pillKey;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: pillKey,
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Hz.ink : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? Hz.ink : Hz.line),
          ),
          child: Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: on ? Colors.white : Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Rent card: "Up to ₹28,000", a slider from the floor to ₹80k+, and
/// quick picks.
class _RentCard extends StatelessWidget {
  const _RentCard({required this.max, required this.onChanged, this.average});

  final int max;
  final int? average;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final any = max >= searchBudgetCeiling;
    final value = max.clamp(5000, searchBudgetCeiling).toDouble();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  any
                      ? homiziText(context, 'Any rent')
                      : '${homiziText(context, 'Up to')} ${formatInr(max)}',
                  key: const Key('filters-rent'),
                  style: Hz.display.copyWith(fontSize: 19),
                ),
              ),
              if (average != null)
                Text(
                  '${homiziText(context, 'Avg')} '
                  '${formatInrCompact(average!)} '
                  '${homiziText(context, 'here')}',
                  key: const Key('filters-rent-average'),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Hz.orange,
              inactiveTrackColor: const Color(0xFFEEE9E4),
              thumbColor: Colors.white,
              overlayColor: const Color(0x22F75620),
              trackHeight: 4,
            ),
            child: Slider(
              key: const Key('filters-rent-slider'),
              min: 5000,
              max: searchBudgetCeiling.toDouble(),
              divisions: (searchBudgetCeiling - 5000) ~/ 500,
              value: value,
              onChanged: (v) => onChanged((v / 500).round() * 500),
            ),
          ),
          Row(
            children: [
              Text(
                '${homiziText(context, 'From')} ${formatInr(searchBudgetFloor)}',
                style: const TextStyle(fontSize: 11.5, color: Hz.muted),
              ),
              const Spacer(),
              Text(
                '${formatInrCompact(searchBudgetCeiling)}+',
                style: const TextStyle(fontSize: 11.5, color: Hz.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pick in const [10000, 15000, 20000, 30000, 40000])
                SizedBox(
                  width: 56,
                  child: _Pill(
                    pillKey: Key('filters-rent-$pick'),
                    label: formatInrCompact(pick),
                    on: max == pick,
                    onTap: () => onChanged(pick),
                  ),
                ),
              SizedBox(
                width: 56,
                child: _Pill(
                  pillKey: const Key('filters-rent-any'),
                  label: 'Any',
                  on: any,
                  onTap: () => onChanged(searchBudgetCeiling),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
