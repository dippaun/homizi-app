import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/discovery/results_list_card.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/explore/saved_search.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_tenant.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// Saved searches (canvas SavedSearches and SavedSearchesEmpty): a title,
/// the new-homes band with All / With new, one card per search with its
/// filters and new count, and a dashed card to save a new search.
class SavedSearchesScreen extends ConsumerStatefulWidget {
  const SavedSearchesScreen({super.key});

  @override
  ConsumerState<SavedSearchesScreen> createState() =>
      _SavedSearchesScreenState();
}

class _SavedSearchesScreenState extends ConsumerState<SavedSearchesScreen> {
  int _show = 0;

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedSearchesProvider);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: saved.when(
          loading: () => const RowListSkeleton(),
          error: (error, stackTrace) => ErrorState(
            title: 'Could not load saved searches',
            message: '$error',
            onRetry: () => ref.invalidate(savedSearchesProvider),
          ),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                padding: const EdgeInsets.only(bottom: 110),
                children: [
                  HzPlainTitleBar(
                    title: 'Saved searches',
                    onBack: () => HomiziBackButton.leave(context),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: HzEmptyPage(
                      key: const Key('saved-searches-empty'),
                      art: 'step_areas',
                      badge: 'Alerts for new homes',
                      title: 'No saved',
                      italic: 'searches',
                      body:
                          "Save a search and we'll tell you the moment a new home that fits it goes live.",
                      steps: const [
                        ('glass_1bhk', 'Search homes', 'Set filters'),
                        ('step_rules', 'Save search', 'One tap'),
                        ('scene_chat', 'Get alerts', 'As homes list'),
                      ],
                      cta: 'Search homes',
                      ctaKey: const Key('saved-searches-search'),
                      onCta: () => context.go(RoutePaths.explore),
                      footnote: 'Turn alerts on or off any time',
                    ),
                  ),
                ],
              );
            }
            final fresh = items.fold<int>(0, (sum, s) => sum + s.newCount);
            final shown = _show == 0
                ? items
                : [
                    for (final s in items)
                      if (s.newCount > 0) s,
                  ];
            return ListView(
              padding: const EdgeInsets.only(bottom: 110),
              children: [
                HzTitleBar(
                  plain: 'Saved',
                  italic: 'searches',
                  subtitle: items.length == 1
                      ? '1 search'
                      : '${items.length} searches',
                  onBack: () => HomiziBackButton.leave(context),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: _NewBand(
                    fresh: fresh,
                    show: _show,
                    onShow: (i) => setState(() => _show = i),
                  ),
                ),
                for (final search in shown)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: _SavedSearchCard(search: search),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: _SaveNewCard(
                    onTap: () => context.go(RoutePaths.explore),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The warm band: how many new homes, and All / With new.
class _NewBand extends StatelessWidget {
  const _NewBand({
    required this.fresh,
    required this.show,
    required this.onShow,
  });

  final int fresh;
  final int show;
  final ValueChanged<int> onShow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFD9C8)),
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF1EA), Color(0xFFFFF8F4)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1FF75620),
            blurRadius: 24,
            spreadRadius: -8,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  if (fresh > 0)
                    TextSpan(
                      text: '$fresh ',
                      style: Hz.display.copyWith(
                        fontSize: 18,
                        color: Hz.accent,
                      ),
                    ),
                  TextSpan(
                    text: homiziText(
                      context,
                      'new homes\nsince your last look',
                    ),
                  ),
                ],
              ),
              style: const TextStyle(fontSize: 12.5, color: Hz.muted),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 152,
            child: HzSegments(
              labels: const ['All', 'With new'],
              selected: show,
              onSelected: onShow,
              keyPrefix: 'saved-searches-show',
            ),
          ),
        ],
      ),
    );
  }
}

String _artFor(ListingFilters f) {
  final type = f.propertyType ?? '';
  if (type == 'pg') {
    return 'role_pg';
  }
  if (type.contains('room')) {
    return 'home_room';
  }
  return switch (f.bedrooms) {
    1 => 'bhk_1',
    3 => 'bhk_3',
    final b? when b >= 4 => 'bhk_4',
    _ => 'bhk_2',
  };
}

String _ago(DateTime when) {
  final gap = DateTime.now().difference(when);
  if (gap.inMinutes < 60) {
    return gap.inMinutes <= 1 ? 'just now' : '${gap.inMinutes}m ago';
  }
  if (gap.inHours < 24) {
    return '${gap.inHours}h ago';
  }
  if (gap.inDays == 1) {
    return 'Yesterday';
  }
  return '${gap.inDays} days ago';
}

class _SavedSearchCard extends ConsumerStatefulWidget {
  const _SavedSearchCard({required this.search});

  final SavedSearch search;

  @override
  ConsumerState<_SavedSearchCard> createState() => _SavedSearchCardState();
}

class _SavedSearchCardState extends ConsumerState<_SavedSearchCard> {
  bool _open = false;

  SavedSearch get search => widget.search;

  @override
  Widget build(BuildContext context) {
    final place = [
      if (search.locality != null) search.locality,
      if (search.city != null) search.city,
    ].whereType<String>().join(', ');
    final chips = appliedFilterChips(search.filters);
    return DecoratedBox(
      decoration: Hz.card(),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              key: Key('saved-search-${search.id}'),
              onTap: () {
                ref
                    .read(listingFilterProvider.notifier)
                    .replace(search.filters);
                context.go(RoutePaths.explore);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 14, 8, 14),
                child: Row(
                  children: [
                    HzArt(_artFor(search.filters), size: 72),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(context, search.label),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Hz.display.copyWith(fontSize: 15),
                          ),
                          if (chips.isNotEmpty || place.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final chip in [
                                  ...chips.take(3),
                                  if (chips.isEmpty) place,
                                ])
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1EEEA),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      homiziText(context, chip),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Hz.muted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            homiziText(
                              context,
                              'Alerts · ${_ago(search.lastCheckedAt)}',
                            ),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Hz.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (search.newCount > 0)
                      Container(
                        key: Key('saved-search-new-${search.id}'),
                        constraints: const BoxConstraints(minWidth: 24),
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Hz.accent,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          homiziText(context, '${search.newCount} new'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    Semantics(
                      button: true,
                      label: homiziText(
                        context,
                        _open ? 'Hide actions' : 'Show actions',
                      ),
                      excludeSemantics: true,
                      child: GestureDetector(
                        key: Key('saved-search-more-${search.id}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _open = !_open),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: AnimatedRotation(
                            turns: _open ? 0.5 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: const Icon(
                              Icons.expand_more,
                              size: 20,
                              color: Hz.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_open)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: HzPillButton(
                        label: 'Mark checked',
                        onPressed: () => unawaited(_checked()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: HzPillButton(
                        label: 'Delete search',
                        onPressed: () => unawaited(_delete()),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _checked() async {
    await ref.read(exploreGatewayProvider).markSearchChecked(search.id);
    ref.invalidate(savedSearchesProvider);
  }

  Future<void> _delete() async {
    await ref.read(exploreGatewayProvider).deleteSavedSearch(search.id);
    ref.invalidate(savedSearchesProvider);
  }
}

/// Dashed card: save a new search from the results.
class _SaveNewCard extends StatelessWidget {
  const _SaveNewCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _DashedBorder(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('saved-searches-new'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              children: [
                const HzArt('step_areas', size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'Save a new search'),
                        style: Hz.display.copyWith(fontSize: 14.5),
                      ),
                      Text(
                        homiziText(context, 'Pick filters, then tap Save'),
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward, size: 18, color: Hz.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      );
    final paint = Paint()
      ..color = const Color(0xFFCFC6BE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => false;
}
