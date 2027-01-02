import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/saved_summary.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/priorities/host_priority_providers.dart';
import 'package:homizi/features/priorities/priority_canvas.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/priorities/priority_profile.dart';
import 'package:homizi/features/priorities/priority_store.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/search_properties/search_store.dart';
import 'package:homizi/features/seekers/domain/host_property.dart';
import 'package:homizi/features/seekers/seeker_board.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_final_priorities.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

bool prioritiesAreHost(HomiziRole? role) {
  return role == HomiziRole.host || role == HomiziRole.broker;
}

/// Space the fixed back button takes above the page content.
const _backSpace = 62.0;

/// Set Your Priorities (canvas Priorities.dc.html). Tenants and flatmates
/// rank what they need in a home; hosts rank their preferred tenant
/// profile. Saved priorities feed flat_fit / deck_rank, so every card and
/// the screen it opens agree.
class PrioritiesScreen extends ConsumerWidget {
  const PrioritiesScreen({
    this.side,
    this.focus,
    this.editing = false,
    super.key,
  });

  /// `host` or `tenant`. Null follows the current role.
  final String? side;

  /// Priority field to open, such as `location` or `budget`.
  final String? focus;

  /// True when the person tapped Edit. The canvas page always opens the
  /// ranking itself, saved or not, so this only opens [focus].
  final bool editing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final host = switch (side) {
      'host' => true,
      'tenant' => false,
      _ => prioritiesAreHost(ref.watch(currentRoleProvider)),
    };
    final state = ref.watch(priorityStateProvider);
    return RepaintBoundary(
      key: const Key('priority-shot'),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: switch (state.phase) {
                  PriorityPhase.loading => const Padding(
                    padding: EdgeInsets.only(top: _backSpace),
                    child: LoadingState(message: 'Loading your priorities'),
                  ),
                  PriorityPhase.empty => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, _backSpace, 20, 110),
                    child: HzEmptyPage(
                      key: const Key('empty-state'),
                      art: 'step_rules',
                      badge: 'Nothing ranked yet',
                      title: 'No priorities',
                      italic: 'yet',
                      body: 'Nothing is ranked yet. Add what matters to you.',
                      steps: const [
                        ('step_areas', 'Rank', 'What matters most'),
                        ('step_rules', 'Must or flexible', 'Hard rules'),
                        ('glass_2bhk', 'Match %', 'On every card'),
                      ],
                      cta: 'Add priorities',
                      onCta: () => ref
                          .read(priorityStateProvider.notifier)
                          .useStartingOrder(host: host),
                    ),
                  ),
                  PriorityPhase.error => Padding(
                    padding: const EdgeInsets.only(top: _backSpace),
                    child: _PriorityError(
                      message: state.message,
                      onRetry: () => ref
                          .read(priorityStateProvider.notifier)
                          .save(host: host),
                    ),
                  ),
                  PriorityPhase.ready => _PriorityGate(
                    host: host,
                    focus: focus,
                    editing: editing,
                  ),
                },
              ),
              Positioned(
                left: 20,
                top: 18,
                child: Tooltip(
                  message: homiziText(context, 'Back'),
                  child: HzBackButton(
                    onPressed: () {
                      final router = GoRouter.of(context);
                      if (router.canPop()) {
                        router.pop();
                      } else {
                        router.go(RoutePaths.home);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.ph`: glow, clipboard picture, floating tags, "YOUR MATCH RULES",
/// "What matters most to *you*?" and the line under it.
class PriorityHero extends StatelessWidget {
  const PriorityHero({
    required this.lead,
    required this.word,
    required this.body,
    this.tail = '?',
    this.tags = const [],
    this.roleLine,
    super.key,
  });

  final String lead;
  final String word;
  final String tail;
  final String body;
  final List<String> tags;
  final String? roleLine;

  @override
  Widget build(BuildContext context) {
    // Tag spots from the canvas, measured from the page's right edge.
    const spots = [(150.0, 52.0), (8.0, 150.0), (118.0, 146.0)];
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 212),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            right: -80,
            top: -40,
            child: PriGlow(width: 260, height: 220),
          ),
          const Positioned(
            right: -6,
            top: 34,
            child: IgnorePointer(
              child: PriArt('step_rules', width: 150, height: 110, zoom: 1.3),
            ),
          ),
          for (var i = 0; i < tags.length && i < spots.length; i++)
            Positioned(
              right: spots[i].$1 - 20,
              top: spots[i].$2,
              child: _Tag(tags[i]),
            ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: _backSpace + 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, 'Your match rules').toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.47,
                    color: Hz.accent,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 200,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: homiziText(context, lead)),
                        TextSpan(
                          text: homiziText(context, word),
                          style: Hz.serif.copyWith(fontSize: 30),
                        ),
                        TextSpan(text: tail),
                      ],
                    ),
                    key: const Key('priority-title'),
                    style: Hz.display.copyWith(fontSize: 27, height: 1.15),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 205,
                  child: Text(
                    homiziText(context, body),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      height: 1.5,
                      color: Hz.muted,
                    ),
                  ),
                ),
                if (roleLine != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    homiziText(context, roleLine!),
                    key: const Key('priority-role'),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Hz.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0xFFFBD3C3)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1FD63E12),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Text(
        homiziText(context, text),
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFFCC3015),
        ),
      ),
    );
  }
}

/// `.rule` and the "Your ranking" heading.
class PriorityDragHint extends StatelessWidget {
  const PriorityDragHint({this.subject = 'home', super.key});

  /// What a missed must-have flags: a home, or a flatmate.
  final String subject;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('priority-drag-hint'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF5F0),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: Hz.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: homiziText(context, 'Must'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: homiziText(
                          context,
                          ' is a hard rule: a $subject that misses it is flagged. ',
                        ),
                      ),
                      TextSpan(
                        text: homiziText(context, 'Flexible'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: homiziText(context, ' only nudges the score.'),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    height: 1.5,
                    color: Hz.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              homiziText(context, 'Your ranking'),
              style: Hz.display.copyWith(fontSize: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                homiziText(context, 'Drag to reorder · 1 is highest'),
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: Hz.muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

/// `.tally`: "2 must-haves · 4 flexible".
class PriorityTally extends StatelessWidget {
  const PriorityTally({required this.must, required this.flexible, super.key});

  final int must;
  final int flexible;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        homiziText(
          context,
          '$must ${must == 1 ? 'must-have' : 'must-haves'} · $flexible flexible',
        ),
        key: const Key('priority-tally'),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Hz.muted,
        ),
      ),
    );
  }
}

/// Loads the device copy, then Supabase, before any priority form is built.
/// How long the priorities page waits for a saved row before it shows the
/// error state with Retry.
@visibleForTesting
Duration prioritiesLoadTimeout = const Duration(seconds: 20);

class _PriorityGate extends ConsumerStatefulWidget {
  const _PriorityGate({required this.host, required this.editing, this.focus});

  final bool host;
  final bool editing;
  final String? focus;

  @override
  ConsumerState<_PriorityGate> createState() => _PriorityGateState();
}

class _PriorityGateState extends ConsumerState<_PriorityGate> {
  var _ready = false;
  var _failed = false;
  List<String> _amenities = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_failed && mounted) {
      setState(() => _failed = false);
    }
    final repo = ref.read(priorityRepositoryProvider);
    SearchPriorities? tenant;
    Map<String, dynamic>? role;
    try {
      // Any failure or a read that never answers ends in the error state
      // with Retry. The skeleton must never spin forever.
      Future<T> capped<T>(Future<T> future) =>
          future.timeout(prioritiesLoadTimeout);
      tenant = widget.host ? null : await capped(repo.readTenant());
      if (widget.host) {
        await capped(repo.readHost());
      }
      role = widget.host
          ? null
          : await capped(RegistrationRepository.ownTenant());
    } on Object catch (error) {
      debugPrint('priorities load: $error');
      if (mounted) {
        setState(() => _failed = true);
      }
      return;
    }
    if (!mounted) {
      return;
    }
    if (tenant != null) {
      // The same database row the app-wide list reads; if that read lost a
      // race after a reload, this one fills it so the list shows ranked.
      ref
          .read(searchPrioritiesProvider.notifier)
          .adoptSaved(
            tenant,
            answers: ref.read(priorityProfileProvider).asData?.value,
          );
    }
    final amenities = mustAmenitiesFrom(role?['wanted_amenities']);
    if (role != null) {
      ref.read(mustAmenitiesProvider.notifier).set(amenities);
    }
    setState(() {
      _amenities = amenities;
      _ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    reloadWhenUserChanges(ref, () {
      setState(() => _ready = false);
      unawaited(_load());
    });
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.only(top: _backSpace),
        child: _PriorityError(
          message:
              'Your saved priorities could not load. Check your '
              'connection and try again.',
          onRetry: () => unawaited(_load()),
        ),
      );
    }
    if (!_ready) {
      return const Padding(
        padding: EdgeInsets.only(top: _backSpace),
        child: PrefsSkeleton(),
      );
    }
    return widget.host
        ? const _HostPriorities()
        : _TenantPriorities(focus: widget.focus, amenities: _amenities);
  }
}

// ---------------------------------------------------------------------------
// Tenant / flatmate
// ---------------------------------------------------------------------------

class _TenantPriorities extends ConsumerStatefulWidget {
  const _TenantPriorities({required this.amenities, this.focus});

  final String? focus;

  /// Saved must-have amenities (role_tenant.wanted_amenities).
  final List<String> amenities;

  @override
  ConsumerState<_TenantPriorities> createState() => _TenantPrioritiesState();
}

class _TenantPrioritiesState extends ConsumerState<_TenantPriorities> {
  SearchPriorities? _draft;
  var _edited = false;
  var _busy = false;
  var _openedFocus = false;
  late List<String> _amenities = [...widget.amenities];

  void _openFocus(SearchPriorities draft) {
    final raw = widget.focus;
    if (_openedFocus || raw == null || raw.isEmpty) {
      return;
    }
    const habits = {
      'smoking',
      'food',
      'pets',
      'schedule',
      'work',
      'tidy',
      'drinking',
      'lifestyle',
    };
    final criterion = criterionForFocus(raw);
    if (criterion == null && !habits.contains(raw)) {
      return;
    }
    _openedFocus = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (habits.contains(raw) || criterion == PriorityCriterion.lifestyle) {
        unawaited(
          _editLifestyle(draft, focus: raw == 'lifestyle' ? 'smoking' : raw),
        );
        return;
      }
      unawaited(_edit(draft, criterion!));
    });
  }

  void _update(SearchPriorities next) {
    setState(() {
      _draft = next;
      _edited = true;
    });
  }

  void _toggleAmenity(String key) {
    final next = [..._amenities];
    if (next.contains(key)) {
      next.remove(key);
    } else if (next.length >= mustAmenitiesMax) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            homiziText(context, 'Pick up to $mustAmenitiesMax amenities.'),
          ),
        ),
      );
      return;
    } else {
      next.add(key);
    }
    setState(() {
      _amenities = next;
      _edited = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(searchPrioritiesProvider, (previous, next) {
      if (next.saved && !_edited) {
        setState(() => _draft = next);
      }
    });
    final saved = ref.watch(searchPrioritiesProvider);
    final search = ref.watch(savedPropertySearchProvider).asData?.value;
    final profile = ref.watch(priorityProfileProvider);
    ref.listen(priorityProfileProvider, (previous, next) {
      final answers = next.asData?.value;
      if (answers == null || _edited) {
        return;
      }
      final current = ref.read(searchPrioritiesProvider);
      setState(() {
        _draft = activateAnsweredPriorities(
          prioritiesWithProfile(
            current.saved ? current : blankTenantPriorities(),
            answers,
          ),
        );
      });
    });
    if (_draft == null) {
      if (profile.isLoading) {
        return const Padding(
          padding: EdgeInsets.only(top: _backSpace),
          child: PrefsSkeleton(),
        );
      }
      _draft = activateAnsweredPriorities(
        prioritiesWithProfile(
          saved.saved ? saved : blankTenantPriorities(),
          profile.asData?.value ?? const PriorityAnswers(),
        ),
      );
    }
    final draft = _draft!;
    _openFocus(draft);
    final ranked = draft.activeOrdered;
    // A list the person never saved or reordered is shown without rank
    // numbers, so a starting order is never presented as their choice.
    final showRanks = saved.saved || _edited;
    final hidden = [
      for (final c in draft.ordered)
        if (!draft.isActive(c)) c,
    ];
    final must = ranked.where(draft.isMustHave).length;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PriorityHero(
          lead: 'What matters most to ',
          word: 'you',
          body:
              'Rank them. Every home and flatmate gets a match score from this.',
          tags: [for (final c in ranked.take(3)) tenantTag(draft, c)],
        ),
        if (search != null && searchDiffers(draft, search))
          _SearchBanner(onUse: () => _update(applySearch(draft, search))),
        const PriorityDragHint(),
        if (ranked.isNotEmpty && !showRanks)
          Padding(
            key: const Key('priority-unranked-note'),
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              homiziText(
                context,
                'Not ranked yet. Drag these into your order, then tap Save.',
              ),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Hz.muted,
              ),
            ),
          ),
      ],
    );
    return Column(
      children: [
        Expanded(
          child: ReorderableListView(
            key: const Key('priority-list-tenant'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            buildDefaultDragHandles: false,
            header: header,
            onReorderItem: (oldIndex, newIndex) =>
                _update(reorderActive(draft, oldIndex, newIndex)),
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ranked.isNotEmpty)
                  PriorityTally(must: must, flexible: ranked.length - must),
                if (hidden.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  PriorityAddMoreButton(
                    onPressed: () => unawaited(_addMore(draft, hidden)),
                  ),
                ],
                _MustAmenities(picked: _amenities, onToggle: _toggleAmenity),
                _LivePreview(must: must + (_amenities.isEmpty ? 0 : 1)),
              ],
            ),
            children: [
              if (ranked.isEmpty)
                Padding(
                  key: const Key('priority-empty'),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    homiziText(
                      context,
                      'No preferences yet. Tap Add more preferences to start.',
                    ),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      color: Hz.muted,
                    ),
                  ),
                ),
              for (var i = 0; i < ranked.length; i++)
                PriRankRow(
                  key: ValueKey(ranked[i]),
                  wire: criterionWire(ranked[i]),
                  index: i,
                  ranked: showRanks,
                  weight: showRanks ? priorityWeightShare(i) : null,
                  art: tenantArt(draft, ranked[i]),
                  title: tenantRowTitle(draft, ranked[i]),
                  line: tenantRowLine(draft, ranked[i]),
                  must: draft.isMustHave(ranked[i]),
                  onMust: (value) {
                    if (value != draft.isMustHave(ranked[i])) {
                      _update(toggleMustHave(draft, ranked[i]));
                    }
                  },
                  onTap: () => unawaited(_edit(draft, ranked[i])),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: HzSignupButton(
            buttonKey: const Key('priority-save'),
            label: 'Save my priorities',
            busy: _busy,
            onPressed: () => unawaited(_save(draft)),
          ),
        ),
      ],
    );
  }

  Future<void> _save(SearchPriorities draft) async {
    setState(() => _busy = true);
    final next = draft.copyWith(saved: true);
    final amenities = [..._amenities];
    // The shared listing scorer (#75) reads this right away.
    ref.read(searchPrioritiesProvider.notifier).replace(next);
    await ref
        .read(priorityStateProvider.notifier)
        .saveOrder(host: false, order: legacyTenantOrder(next));
    final syncs = ref.read(prioritySyncProvider.notifier)..set(null);
    // match_preferences.ranked / must_have: the order here is what flat_fit
    // and deck_rank weight (26, 22, 18, ...). Ticked amenities rank the
    // engine's 'amenities' factor as a must-have after the rows.
    syncs.set(
      await ref
          .read(priorityRepositoryProvider)
          .saveTenant(next, mustAmenities: amenities.isNotEmpty),
    );
    await ref.read(mustAmenitiesProvider.notifier).save(amenities);
    try {
      await savePriorityProfile(ref, next);
    } on RegistrationSaveException catch (error) {
      // Every match % comes from flat_fit / flatmate_fit, which read the
      // saved rows. Refetch so Home and the summary show the new scores.
      refreshFits(ref.read(fitEpochProvider.notifier));
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    refreshFits(ref.read(fitEpochProvider.notifier));
    _mirrorHabits(next);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _edited = false;
    });
    unawaited(context.push(RoutePaths.prioritiesSaved));
  }

  void _mirrorHabits(SearchPriorities p) {
    final ask = ref.read(finderProvider).ask;
    int? tidy;
    switch (p.tidy) {
      case 'relaxed':
        tidy = 2;
      case 'average':
        tidy = 3;
      case 'tidy':
        tidy = 5;
    }
    ref
        .read(finderProvider.notifier)
        .saveAsk(
          ask.copyWith(
            smoking: switch (p.smoking) {
              'no' => 'never',
              'yes' => 'regularly',
              'occasional' => 'sometimes',
              _ => '',
            },
            drinking: switch (p.drinking) {
              'no' => 'no',
              'yes' => 'yes',
              _ => '',
            },
            food: switch (p.food) {
              'vegetarian' => 'veg',
              'non_vegetarian' => 'non_veg',
              'both' => 'any',
              _ => '',
            },
            pets: switch (p.pets) {
              'avoid' => 'none',
              'required' => 'has',
              'ok' => 'ok',
              _ => '',
            },
            sleep: switch (p.schedule) {
              'early' || 'flexible' || 'night' => p.schedule,
              _ => '',
            },
            schedule: switch (p.workStyle) {
              'office' || 'hybrid' || 'home' => p.workStyle,
              _ => '',
            },
            guests: switch (p.guests) {
              'rarely' => 'rare',
              'occasionally' => 'sometimes',
              'frequently' => 'often',
              _ => ask.guests,
            },
            cleanliness: tidy ?? ask.cleanliness,
          ),
        );
  }

  Future<void> _addMore(
    SearchPriorities draft,
    List<PriorityCriterion> hidden,
  ) async {
    final picked = await showHomiziSheet<PriorityCriterion>(
      context: context,
      backgroundColor: HomiziColors.white,
      builder: (context) => PriorityAddSheet(
        rows: [
          for (final c in hidden)
            (
              key: 'priority-add-${criterionWire(c)}',
              art: tenantArt(draft, c),
              title: criterionTitle(c),
              line: criterionValue(draft, c),
              value: c,
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      _update(addCriterion(draft, picked));
    }
  }

  Future<void> _edit(SearchPriorities draft, PriorityCriterion c) async {
    if (c == PriorityCriterion.lifestyle) {
      await _editLifestyle(draft);
      return;
    }
    final next = await showHomiziSheet<SearchPriorities>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomiziColors.white,
      builder: (context) => _TenantEditSheet(
        value: draft,
        criterion: c,
        canRemove: draft.activeOrdered.length > 3,
      ),
    );
    if (next != null && mounted) {
      _update(next);
    }
  }

  Future<void> _editLifestyle(SearchPriorities draft, {String? focus}) async {
    final next = await showHomiziSheet<SearchPriorities>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomiziColors.white,
      builder: (context) => _LifestyleSheet(
        value: draft,
        focus: focus,
        canRemove:
            draft.isActive(PriorityCriterion.lifestyle) &&
            draft.activeOrdered.length > 3,
      ),
    );
    if (next != null && mounted) {
      _update(next);
    }
  }
}

/// "Add a preference": canvas rows with their pictures.
class PriorityAddSheet<T> extends StatelessWidget {
  const PriorityAddSheet({required this.rows, super.key});

  final List<({String key, String art, String title, String line, T value})>
  rows;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        key: const Key('priority-add-sheet'),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        children: [
          Text(
            homiziText(context, 'Add a preference'),
            style: Hz.display.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 12),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: const Color(0xFFF7F4F1),
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  key: Key(row.key),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.of(context).pop(row.value),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(
                      children: [
                        PriArt(row.art, width: 42, height: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                homiziText(context, row.title),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Hz.ink,
                                ),
                              ),
                              Text(
                                homiziText(context, row.line),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11.5,
                                  color: Hz.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.add_rounded, color: Hz.accent),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Must-have amenities": the keys owners, PG owners and brokers tick.
class _MustAmenities extends StatelessWidget {
  const _MustAmenities({required this.picked, required this.onToggle});

  final List<String> picked;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    Widget group(String title, List<(String, String, String)> items) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            homiziText(context, title),
            style: Hz.display.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 8),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 4,
              mainAxisExtent: 92,
            ),
            children: [
              for (final (key, label, art) in items)
                PriAmenityTile(
                  key: Key('priority-amenity-$key'),
                  art: art,
                  label: label,
                  on: picked.contains(key),
                  onTap: () => onToggle(key),
                ),
            ],
          ),
        ],
      );
    }

    return Padding(
      key: const Key('priority-amenities'),
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            homiziText(context, 'Must-have amenities'),
            style: Hz.display.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(
              context,
              'Tick what your home must have. We match it against the same list owners, PG owners and brokers fill in.',
            ),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              height: 1.4,
              color: Hz.muted,
            ),
          ),
          const SizedBox(height: 12),
          group('Inside the flat', mustAmenitiesInFlat),
          const SizedBox(height: 14),
          group('In the society', mustAmenitiesInSociety),
        ],
      ),
    );
  }
}

/// "Live preview · Watch your list re-rank": the person's real top homes,
/// scored by flat_fit from the saved rules. Hidden until there are scores.
class _LivePreview extends ConsumerWidget {
  const _LivePreview({required this.must});

  /// Must-haves set on this page now.
  final int must;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discovery = ref.watch(discoveryProvider);
    final scored = <({Listing listing, FitResult fit})>[
      for (final listing in discovery.listings)
        if (watchListingFit(ref, listing.id) case final fit?)
          if (fit.hasScore) (listing: listing, fit: fit),
    ];
    // A home that misses a must-have drops to the bottom, then by %.
    scored.sort((a, b) {
      if (a.fit.missesMust != b.fit.missesMust) {
        return a.fit.missesMust ? 1 : -1;
      }
      return (b.fit.score ?? 0).compareTo(a.fit.score ?? 0);
    });
    final top = scored.take(3).toList();
    if (top.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('priority-preview'),
      margin: const EdgeInsets.only(top: 22),
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6F1), Colors.white],
          stops: [0, 0.75],
        ),
        border: Border.all(color: const Color(0xFFF6DDD1)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14D63E12),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFF3BD07A),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          homiziText(context, 'Live preview').toUpperCase(),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.26,
                            color: Color(0xFFCC3015),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      homiziText(context, 'Watch your list re-rank'),
                      style: Hz.display.copyWith(fontSize: 18),
                    ),
                  ],
                ),
              ),
              Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1EB),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${homiziText(context, 'Must-haves')}: $must',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFCC3015),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: homiziText(context, 'Switch any row to ')),
                TextSpan(
                  text: homiziText(context, 'Must'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Hz.accent,
                  ),
                ),
                TextSpan(
                  text: homiziText(
                    context,
                    '. Homes that miss a must-have drop to the bottom and get flagged.',
                  ),
                ),
              ],
            ),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              height: 1.5,
              color: Hz.muted,
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < top.length; i++)
            _PreviewHome(
              listing: top[i].listing,
              fit: top[i].fit,
              best: i == 0 && !top[i].fit.missesMust,
            ),
          const SizedBox(height: 2),
          Row(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: const Color(0xFF3BD07A),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD5F5E1), width: 3),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    'Your list re-ranks the moment you save these rules.',
                  ),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: Hz.muted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// `.hm`: one home in the live preview, with its real photo, rent, place,
/// the ranked rules it meets, a missed must-have and its flat_fit %.
class _PreviewHome extends StatelessWidget {
  const _PreviewHome({
    required this.listing,
    required this.fit,
    required this.best,
  });

  final Listing listing;
  final FitResult fit;
  final bool best;

  @override
  Widget build(BuildContext context) {
    final met = [
      for (final f in fit.factors)
        if (f.state == 'full' && fitFactorArt(f.key) != null) f,
    ].take(2).toList();
    FitFactor? miss;
    for (final f in fit.factors) {
      if (f.must && f.state == 'miss' && fitFactorArt(f.key) != null) {
        miss = f;
        break;
      }
    }
    final photo = listing.photoAssets.isEmpty
        ? null
        : listing.photoAssets.first;
    final place = listingCardPlaceLine(listing.locality, listing.city);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: fit.missesMust
                  ? const BorderSide(color: Color(0xFFF04438), width: 2)
                  : const BorderSide(color: Color(0xFFF0E8E2)),
            ),
            shadowColor: const Color(0x24172033),
            elevation: 3,
            child: InkWell(
              key: Key('priority-preview-${listing.id}'),
              borderRadius: BorderRadius.circular(18),
              onTap: () => context.push(RoutePaths.listing(listing.id)),
              child: SizedBox(
                height: 96,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 10, 10),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 72,
                          height: 72,
                          child: photo == null
                              ? const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      center: Alignment(0, 0.4),
                                      colors: [
                                        Color(0xFFFFE9DF),
                                        Color(0xFFFFF8F5),
                                      ],
                                    ),
                                  ),
                                  child: Center(
                                    child: PriArt(
                                      'glass_2bhk',
                                      width: 66,
                                      height: 62,
                                      zoom: 1,
                                    ),
                                  ),
                                )
                              : ListingPhoto(asset: photo),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              listing.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Hz.display.copyWith(
                                fontSize: 13.5,
                                height: 1.25,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              [
                                formatInr(listing.rentInr),
                                if (place.isNotEmpty) place,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                color: Hz.muted,
                              ),
                            ),
                            if (met.isNotEmpty || miss != null) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  for (final f in met)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: _FactorDot(
                                        art: fitFactorArt(f.key)!,
                                        label: '${f.label} met',
                                      ),
                                    ),
                                  if (miss != null)
                                    _FactorDot(
                                      art: fitFactorArt(miss.key)!,
                                      label: 'Misses: ${miss.label}',
                                      missed: true,
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      HomiziWaterScore(
                        percent: fit.score,
                        size: 52,
                        labelKey: Key('priority-preview-match-${listing.id}'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (best)
            Positioned(
              right: 10,
              top: -9,
              child: Container(
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: Hz.orange,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66F75620),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.workspace_premium_rounded,
                      size: 11,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      homiziText(context, 'Best match'),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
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

class _FactorDot extends StatelessWidget {
  const _FactorDot({
    required this.art,
    required this.label,
    this.missed = false,
  });

  final String art;
  final String label;
  final bool missed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: homiziText(context, label),
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: missed ? const Color(0xFFFEECEC) : const Color(0xFFEEF8F1),
              shape: BoxShape.circle,
              border: missed
                  ? Border.all(color: const Color(0xFFD92D20), width: 1.5)
                  : null,
            ),
            child: PriArt(art, width: 21, height: 20),
          ),
          Positioned(
            right: -6,
            top: -6,
            child: PriTick(
              size: 14,
              border: 1.5,
              cross: missed,
              color: missed ? const Color(0xFFD92D20) : const Color(0xFF1E6B3A),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchBanner extends StatelessWidget {
  const _SearchBanner({required this.onUse});

  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('priority-search-banner'),
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4F1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const PriArt('step_areas', width: 34, height: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              homiziText(
                context,
                'Your last search asked for a different budget or place.',
              ),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                height: 1.4,
                color: Hz.ink,
              ),
            ),
          ),
          TextButton(
            key: const Key('priority-use-search'),
            style: TextButton.styleFrom(foregroundColor: Hz.accent),
            onPressed: onUse,
            child: Text(
              homiziText(context, 'Use it'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _TenantEditSheet extends StatefulWidget {
  const _TenantEditSheet({
    required this.value,
    required this.criterion,
    required this.canRemove,
  });

  final SearchPriorities value;
  final PriorityCriterion criterion;
  final bool canRemove;

  @override
  State<_TenantEditSheet> createState() => _TenantEditSheetState();
}

class _TenantEditSheetState extends State<_TenantEditSheet> {
  late SearchPriorities _value = widget.value;
  late final _min = TextEditingController(
    text: widget.value.budgetMinInr > 0 ? '${widget.value.budgetMinInr}' : '',
  );
  late final _max = TextEditingController(
    text: widget.value.budgetMaxInr > 0 ? '${widget.value.budgetMaxInr}' : '',
  );
  String? _problem;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _done() {
    var next = _value;
    if (widget.criterion == PriorityCriterion.budget) {
      final low = int.tryParse(_min.text.trim());
      final high = int.tryParse(_max.text.trim());
      if (low == null || high == null || low < 1000 || high < low) {
        setState(
          () => _problem =
              'Enter a monthly budget from ₹1,000, with the top at least the bottom.',
        );
        return;
      }
      next = next.copyWith(budgetMinInr: low, budgetMaxInr: high);
    }
    if (widget.criterion == PriorityCriterion.location) {
      next = _value;
    }
    if (widget.criterion == PriorityCriterion.propertyType &&
        next.propertyTypes.isEmpty) {
      setState(() => _problem = 'Pick at least one property type.');
      return;
    }
    Navigator.of(context).pop(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.criterion;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          key: const Key('priority-edit-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  PriArt(tenantArt(_value, c), width: 42, height: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      homiziText(context, criterionTitle(c)),
                      style: Hz.display.copyWith(fontSize: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ..._fields(c),
              if (_problem != null) ...[
                const SizedBox(height: 8),
                Text(
                  homiziText(context, _problem!),
                  key: const Key('priority-edit-problem'),
                  style: const TextStyle(color: HomiziColors.error),
                ),
              ],
              const SizedBox(height: 16),
              HzSignupButton(
                buttonKey: const Key('priority-edit-done'),
                label: 'Done',
                onPressed: _done,
              ),
              if (widget.canRemove)
                TextButton(
                  key: const Key('priority-remove'),
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(removeCriterion(widget.value, c)),
                  child: Text(
                    homiziText(context, 'Remove from my priorities'),
                    style: const TextStyle(color: HomiziColors.inkSoft),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(PriorityCriterion c) {
    Widget radios(
      String current,
      Map<String, String> options,
      void Function(String) set,
    ) {
      return OptionGrid(
        children: [
          for (final entry in options.entries)
            OptionTile(
              key: Key('priority-option-${entry.key}'),
              label: homiziText(context, entry.value),
              icon: iconForChoice(entry.value),
              selected: current == entry.key,
              onTap: () => setState(() => set(entry.key)),
            ),
        ],
      );
    }

    return switch (c) {
      PriorityCriterion.budget => [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('priority-budget-min'),
                controller: _min,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'From (₹ / month)',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                key: const Key('priority-budget-max'),
                controller: _max,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'To (₹ / month)'),
              ),
            ),
          ],
        ),
      ],
      PriorityCriterion.location => [
        CityLocalityField(
          localitiesOnly: true,
          localityKey: const Key('priority-places'),
          addKey: const Key('priority-add-locality'),
          city: _value.city.trim(),
          localities: [
            for (final name in _value.locations) PickedPlace(label: name),
          ],
          onChanged: (selection) => setState(() {
            final picked = selection.city.trim();
            _value = _value.copyWith(
              city: picked.isEmpty ? _value.city : picked,
              locations: [
                for (final place in selection.localities) place.label,
              ],
            );
            _problem = null;
          }),
        ),
      ],
      PriorityCriterion.occupancy => [
        radios(_value.occupancy, const {
          'single': 'Single occupancy',
          'shared': 'Shared occupancy',
          'any': 'Either works',
        }, (v) => _value = _value.copyWith(occupancy: v)),
      ],
      PriorityCriterion.gender => [
        radios(_value.gender, const {
          'any': 'Any',
          'women': 'Women',
          'men': 'Men',
          'same': 'Same as me',
        }, (v) => _value = _value.copyWith(gender: v)),
      ],
      PriorityCriterion.furnishing => [
        radios(_value.furnishing, const {
          'furnished': 'Furnished',
          'semi_furnished': 'Semi-furnished',
          'unfurnished': 'Unfurnished',
        }, (v) => _value = _value.copyWith(furnishing: v)),
      ],
      PriorityCriterion.propertyType => [
        Wrap(
          spacing: 8,
          children: [
            for (final type in const ['flat', 'pg', 'shared_room'])
              IconChoiceChip(
                key: Key('priority-type-option-$type'),
                label: Text(homiziText(context, propertyTypeLabel(type))),
                selected: _value.propertyTypes.contains(type),
                onSelected: (on) => setState(() {
                  final next = [..._value.propertyTypes];
                  on ? next.add(type) : next.remove(type);
                  _value = _value.copyWith(propertyTypes: next);
                }),
              ),
          ],
        ),
      ],
      PriorityCriterion.moveIn => [
        _DateRow(
          rowKey: const Key('priority-move-in'),
          label: 'Move in from',
          value: _value.hasMoveIn
              ? dayLabel(_value.moveIn)
              : homiziText(context, priorityUnsetLabel),
          onTap: () async {
            final now = DateTime.now();
            final first = DateTime(now.year, now.month, now.day);
            final current = !_value.hasMoveIn || _value.moveIn.isBefore(first)
                ? first
                : _value.moveIn;
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime(current.year, current.month, current.day),
              firstDate: first,
              lastDate: first.add(const Duration(days: 365)),
            );
            if (picked != null && mounted) {
              setState(
                () => _value = _value.copyWith(
                  moveInYear: picked.year,
                  moveInMonth: picked.month,
                  moveInDay: picked.day,
                ),
              );
            }
          },
        ),
      ],
      PriorityCriterion.lifestyle => const [],
    };
  }
}

class _LifestyleForm extends StatefulWidget {
  const _LifestyleForm({
    required this.value,
    required this.onChanged,
    this.focus,
  });

  final SearchPriorities value;
  final ValueChanged<SearchPriorities> onChanged;
  final String? focus;

  @override
  State<_LifestyleForm> createState() => _LifestyleFormState();
}

class _LifestyleFormState extends State<_LifestyleForm> {
  final _anchors = <String, GlobalKey>{
    for (final id in const [
      'smoking',
      'food',
      'pets',
      'schedule',
      'work',
      'tidy',
      'drinking',
    ])
      id: GlobalKey(),
  };
  String? _shown;

  @override
  void initState() {
    super.initState();
    _reveal(widget.focus);
  }

  @override
  void didUpdateWidget(_LifestyleForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focus != widget.focus) {
      _reveal(widget.focus);
    }
  }

  void _reveal(String? focus) {
    final id = focus ?? '';
    if (id.isEmpty || id == _shown || _anchors[id] == null) {
      return;
    }
    _shown = id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _anchors[id]?.currentContext;
      if (context == null || !context.mounted) {
        return;
      }
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 280),
        alignment: 0.2,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    Widget pick(
      String key,
      String label,
      String current,
      Map<String, String> options,
      SearchPriorities Function(String) apply,
    ) {
      return KeyedSubtree(
        key: _anchors[key],
        child: KitChoiceField<String>(
          key: Key('life-$key'),
          label: label,
          icon: iconForChoice(label),
          dense: true,
          selected: options.containsKey(current) ? current : null,
          options: [
            for (final entry in options.entries)
              KitOption(
                value: entry.key,
                label: entry.value,
                icon: iconForChoice(entry.value),
              ),
          ],
          onChanged: (next) => widget.onChanged(apply(next)),
        ),
      );
    }

    const yesNo = {
      'no': 'No',
      'yes': 'Yes',
      'occasional': 'Occasional',
      'undisclosed': 'Prefer not to say',
    };
    return KeyedSubtree(
      key: const Key('priority-lifestyle'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pick(
            'smoking',
            'Do you smoke?',
            value.smoking,
            yesNo,
            (v) => value.copyWith(smoking: v),
          ),
          pick('food', 'Food', value.food, const {
            'vegetarian': 'Vegetarian',
            'non_vegetarian': 'Non-vegetarian',
            'both': 'Both',
            'undisclosed': 'Prefer not to say',
          }, (v) => value.copyWith(food: v)),
          pick('pets', 'Pets', value.pets, const {
            'avoid': 'No pets',
            'ok': 'Pets are fine',
            'required': 'I have pets',
            'undisclosed': 'Prefer not to say',
          }, (v) => value.copyWith(pets: v)),
          pick(
            'schedule',
            'Sleep schedule',
            value.schedule,
            const {
              'early': 'Early',
              'flexible': 'Flexible',
              'night': 'Night',
              'undisclosed': 'Prefer not to say',
            },
            (v) => value.copyWith(schedule: v),
          ),
          pick('work', 'Work style', value.workStyle, const {
            'office': 'Office',
            'hybrid': 'Hybrid',
            'home': 'Work from home',
            'undisclosed': 'Prefer not to say',
          }, (v) => value.copyWith(workStyle: v)),
          pick('tidy', 'How tidy are you?', value.tidy, const {
            'relaxed': 'Relaxed',
            'average': 'Average',
            'tidy': 'Tidy',
            'undisclosed': 'Prefer not to say',
          }, (v) => value.copyWith(tidy: v)),
          pick(
            'drinking',
            'Do you drink?',
            value.drinking,
            yesNo,
            (v) => value.copyWith(drinking: v),
          ),
          pick('guests', 'Guests', value.guests, const {
            'rarely': 'Rarely',
            'occasionally': 'Occasionally',
            'frequently': 'Frequently',
          }, (v) => value.copyWith(guests: v)),
          pick('cooking', 'Cooking', value.cooking, const {
            'cook_myself': 'I cook myself',
            'shared': 'Shared cooking',
            'prefer_not': 'Prefer not to cook',
          }, (v) => value.copyWith(cooking: v)),
          Text(
            homiziText(
              context,
              'These answers are compared with the home\'s rules and with a roommate\'s habits. Prefer not to say leaves that icon unset.',
            ),
            style: const TextStyle(color: HomiziColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Host / owner / broker: preferred tenant profile
// ---------------------------------------------------------------------------

class _HostPriorities extends ConsumerStatefulWidget {
  const _HostPriorities();

  @override
  ConsumerState<_HostPriorities> createState() => _HostPrioritiesState();
}

class _HostPrioritiesState extends ConsumerState<_HostPriorities> {
  HostTenantPriorities? _draft;
  var _edited = false;
  var _busy = false;

  void _update(HostTenantPriorities next) {
    setState(() {
      _draft = next;
      _edited = true;
    });
  }

  HostTenantPriorities _forProperty(
    HostTenantPriorities base,
    HostProperty property,
  ) {
    return base.forProperty(
      id: property.id,
      label: property.label,
      rentInr: property.rentInr,
      availableFrom: property.availableFrom,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(hostTenantPrioritiesProvider, (previous, next) {
      if (next.saved && !_edited) {
        setState(() => _draft = next);
      }
    });
    final saved = ref.watch(hostTenantPrioritiesProvider);
    final properties = ref.watch(hostPropertiesProvider);
    HostProperty? property;
    for (final item in properties) {
      if (item.id == (_draft ?? saved).propertyId) {
        property = item;
      }
    }
    final own = [
      for (final item in properties)
        if (!isSampleHostHome(item)) item,
    ];
    if (property == null && own.isNotEmpty) {
      final preferred = preferredPropertyId(own);
      property = own.firstWhere(
        (item) => item.id == preferred,
        orElse: () => own.first,
      );
    } else if (property != null && isSampleHostHome(property)) {
      property = own.isEmpty ? null : own.first;
    }
    var draft = _draft ?? saved;
    if (property != null && draft.propertyId != property.id) {
      draft = _forProperty(draft, property);
    }
    _draft = draft;
    final ranked = draft.activeOrdered;
    final hidden = [
      for (final c in draft.order)
        if (!draft.active.contains(c)) c,
    ];
    return Column(
      children: [
        Expanded(
          child: ReorderableListView(
            key: const Key('priority-list-host'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            buildDefaultDragHandles: false,
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PriorityHero(
                  lead: 'Set your ',
                  word: 'priorities',
                  tail: '',
                  body:
                      'Rank your ideal tenant. Every seeker gets a match score from this.',
                  roleLine: 'Preferred tenant profile',
                  tags: [for (final c in ranked.take(3)) hostCriterionTitle(c)],
                ),
                if (property != null && own.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _PropertyPicker(
                      properties: own,
                      selected: property,
                      onPick: (next) => _update(_forProperty(draft, next)),
                    ),
                  ),
                const PriorityDragHint(),
              ],
            ),
            onReorderItem: (oldIndex, newIndex) =>
                _update(draft.reorder(oldIndex, newIndex)),
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ranked.isNotEmpty)
                  PriorityTally(
                    must: ranked.where(draft.isMustHave).length,
                    flexible:
                        ranked.length - ranked.where(draft.isMustHave).length,
                  ),
                if (hidden.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  PriorityAddMoreButton(
                    onPressed: () => unawaited(_addMore(draft, hidden)),
                  ),
                ],
              ],
            ),
            children: [
              if (ranked.isEmpty)
                Padding(
                  key: const Key('priority-empty'),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    homiziText(
                      context,
                      'No preferences yet. Tap Add more preferences to start.',
                    ),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      color: Hz.muted,
                    ),
                  ),
                ),
              for (var i = 0; i < ranked.length; i++)
                PriRankRow(
                  key: ValueKey(ranked[i]),
                  wire: hostCriterionWire(ranked[i]),
                  index: i,
                  weight: priorityWeightShare(i),
                  art: hostArt(ranked[i]),
                  title: hostCriterionTitle(ranked[i]),
                  line: draft.valueLine(ranked[i]),
                  must: draft.isMustHave(ranked[i]),
                  onMust: (value) {
                    if (value != draft.isMustHave(ranked[i])) {
                      _update(draft.toggleMustHave(ranked[i]));
                    }
                  },
                  onTap: () => unawaited(_edit(draft, ranked[i])),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: HzSignupButton(
            buttonKey: const Key('priority-save'),
            label: 'Save my priorities',
            busy: _busy,
            onPressed: () => unawaited(_save(draft)),
          ),
        ),
      ],
    );
  }

  Future<void> _save(HostTenantPriorities draft) async {
    setState(() => _busy = true);
    final notifier = ref.read(hostTenantPrioritiesProvider.notifier);
    final syncs = ref.read(prioritySyncProvider.notifier)..set(null);
    unawaited(
      notifier.save(draft).then((value) {
        syncs.set(value);
        refreshFits(ref.read(fitEpochProvider.notifier));
      }),
    );
    unawaited(
      ref
          .read(priorityStateProvider.notifier)
          .saveOrder(host: true, order: draft.legacyOrder),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _edited = false;
    });
    unawaited(context.push('${RoutePaths.prioritiesSaved}?side=host'));
  }

  Future<void> _addMore(
    HostTenantPriorities draft,
    List<HostCriterion> hidden,
  ) async {
    final picked = await showHomiziSheet<HostCriterion>(
      context: context,
      backgroundColor: HomiziColors.white,
      builder: (context) => PriorityAddSheet(
        rows: [
          for (final c in hidden)
            (
              key: 'priority-add-${hostCriterionWire(c)}',
              art: hostArt(c),
              title: hostCriterionTitle(c),
              line: hostCriterionHint(c),
              value: c,
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      _update(draft.add(picked));
    }
  }

  Future<void> _edit(HostTenantPriorities draft, HostCriterion c) async {
    final next = await showHomiziSheet<HostTenantPriorities>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomiziColors.white,
      builder: (context) => _HostEditSheet(
        value: draft,
        criterion: c,
        canRemove: draft.activeOrdered.length > 3,
      ),
    );
    if (next != null && mounted) {
      _update(next);
    }
  }
}

class _PropertyPicker extends StatelessWidget {
  const _PropertyPicker({
    required this.properties,
    required this.selected,
    required this.onPick,
  });

  final List<HostProperty> properties;
  final HostProperty selected;
  final ValueChanged<HostProperty> onPick;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KitChoiceField<String>(
          key: const Key('priority-host-property'),
          label: 'For your property',
          icon: RealLifeIcons.house,
          dense: true,
          selected: selected.id,
          options: [
            for (final item in properties)
              KitOption(
                value: item.id,
                label: '${item.label} · ${item.locality}',
                icon: RealLifeIcons.house,
              ),
          ],
          onChanged: (id) {
            for (final item in properties) {
              if (item.id == id) {
                onPick(item);
              }
            }
          },
        ),
      ],
    );
  }
}

class _HostEditSheet extends StatefulWidget {
  const _HostEditSheet({
    required this.value,
    required this.criterion,
    required this.canRemove,
  });

  final HostTenantPriorities value;
  final HostCriterion criterion;
  final bool canRemove;

  @override
  State<_HostEditSheet> createState() => _HostEditSheetState();
}

class _HostEditSheetState extends State<_HostEditSheet> {
  late HostTenantPriorities _value = widget.value;
  late final _min = TextEditingController(
    text: widget.value.budgetMinInr > 0 ? '${widget.value.budgetMinInr}' : '',
  );
  late final _max = TextEditingController(
    text: widget.value.budgetMaxInr > 0 ? '${widget.value.budgetMaxInr}' : '',
  );
  String? _problem;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _done() {
    var next = _value;
    if (widget.criterion == HostCriterion.budget) {
      final low = int.tryParse(_min.text.trim());
      final high = int.tryParse(_max.text.trim());
      if (low == null || high == null || low < 1000 || high < low) {
        setState(
          () => _problem =
              'Enter a monthly range from ₹1,000, with the top at least the bottom.',
        );
        return;
      }
      next = next.copyWith(budgetMinInr: low, budgetMaxInr: high);
    }
    if (widget.criterion == HostCriterion.genderAge &&
        (next.ageMin < 18 || next.ageMax < next.ageMin)) {
      setState(() => _problem = 'Pick an age range from 18.');
      return;
    }
    Navigator.of(context).pop(next);
  }

  Future<void> _pickDate({required bool from}) async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final current = (from ? _value.moveInFrom : _value.moveInTo) ?? first;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(first) ? first : current,
      firstDate: first,
      lastDate: first.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      if (from) {
        final to = _value.moveInTo;
        _value = _value.copyWith(
          moveInFrom: picked,
          moveInTo: to == null || to.isBefore(picked)
              ? picked.add(const Duration(days: 30))
              : to,
        );
      } else {
        final start = _value.moveInFrom ?? first;
        _value = _value.copyWith(
          moveInTo: picked.isBefore(start) ? start : picked,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.criterion;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          key: const Key('priority-edit-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  PriArt(hostArt(c), width: 42, height: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, hostCriterionTitle(c)),
                          style: Hz.display.copyWith(fontSize: 18),
                        ),
                        Text(
                          homiziText(context, hostCriterionHint(c)),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: Hz.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...switch (c) {
                HostCriterion.budget => [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('priority-budget-min'),
                          controller: _min,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'From (₹ / month)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          key: const Key('priority-budget-max'),
                          controller: _max,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'To (₹ / month)',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                HostCriterion.moveIn => [
                  _DateRow(
                    rowKey: const Key('priority-move-from'),
                    label: 'Earliest move-in',
                    value: _value.moveInFrom == null
                        ? homiziText(context, 'Not set')
                        : dayLabel(_value.moveInFrom!),
                    onTap: () => unawaited(_pickDate(from: true)),
                  ),
                  const SizedBox(height: 8),
                  _DateRow(
                    rowKey: const Key('priority-move-to'),
                    label: 'Latest move-in',
                    value: _value.moveInTo == null
                        ? homiziText(context, 'Not set')
                        : dayLabel(_value.moveInTo!),
                    onTap: () => unawaited(_pickDate(from: false)),
                  ),
                ],
                HostCriterion.genderAge => [
                  KitChoiceField<String>(
                    label: 'Gender',
                    icon: RealLifeIcons.inclusive,
                    selected: _value.gender,
                    options: const [
                      KitOption(
                        value: 'any',
                        label: 'Any gender',
                        icon: RealLifeIcons.inclusive,
                        key: Key('priority-option-any'),
                      ),
                      KitOption(
                        value: 'male',
                        label: 'Male',
                        icon: RealLifeIcons.man,
                        key: Key('priority-option-male'),
                      ),
                      KitOption(
                        value: 'female',
                        label: 'Female',
                        icon: RealLifeIcons.woman,
                        key: Key('priority-option-female'),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => _value = _value.copyWith(gender: value)),
                  ),
                  Text(
                    '${homiziText(context, 'Age')}: ${(_value.ageMin < 18 || _value.ageMax < _value.ageMin) ? 'Not set' : '${_value.ageMin}–${_value.ageMax}'}',
                    key: const Key('priority-age-label'),
                  ),
                  RangeSlider(
                    key: const Key('priority-age'),
                    values: RangeValues(
                      (_value.ageMin < 18 ? 18 : _value.ageMin).toDouble(),
                      (_value.ageMax < 18 || _value.ageMax < _value.ageMin
                              ? 60
                              : _value.ageMax)
                          .toDouble(),
                    ),
                    min: 18,
                    max: 60,
                    divisions: 42,
                    activeColor: HomiziColors.logoOrange,
                    onChanged: (range) => setState(
                      () => _value = _value.copyWith(
                        ageMin: range.start.round(),
                        ageMax: range.end.round(),
                      ),
                    ),
                  ),
                ],
                _ => [
                  Text(
                    homiziText(
                      context,
                      'Seekers whose public brief shows this score higher. Make it a must-have to keep others out of Top matches.',
                    ),
                    style: const TextStyle(color: HomiziColors.ink),
                  ),
                ],
              },
              if (_problem != null) ...[
                const SizedBox(height: 8),
                Text(
                  homiziText(context, _problem!),
                  key: const Key('priority-edit-problem'),
                  style: const TextStyle(color: HomiziColors.error),
                ),
              ],
              const SizedBox(height: 16),
              HzSignupButton(
                buttonKey: const Key('priority-edit-done'),
                label: 'Done',
                onPressed: _done,
              ),
              if (widget.canRemove)
                TextButton(
                  key: const Key('priority-remove'),
                  onPressed: () =>
                      Navigator.of(context).pop(widget.value.remove(c)),
                  child: Text(
                    homiziText(context, 'Remove from my priorities'),
                    style: const TextStyle(color: HomiziColors.inkSoft),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriorityError extends StatelessWidget {
  const _PriorityError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('priority-error'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 40,
              color: HomiziColors.logoOrange,
            ),
            const SizedBox(height: 12),
            Text(
              homiziText(context, 'Could not sync priorities'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              homiziText(
                context,
                message.isEmpty
                    ? 'The ranking is saved on this device.'
                    : message,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('priority-retry'),
              onPressed: onRetry,
              child: Text(homiziText(context, 'Try again')),
            ),
          ],
        ),
      ),
    );
  }
}

/// "+ Add more preferences": a soft full-width button under the ranking.
class PriorityAddMoreButton extends StatelessWidget {
  const PriorityAddMoreButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF6F3F0),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('priority-add-more'),
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: SizedBox(
          height: 50,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_rounded, color: Hz.ink, size: 20),
              const SizedBox(width: 8),
              Text(
                homiziText(context, 'Add more preferences'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable date line inside an edit sheet.
class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.rowKey,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final Key rowKey;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF7F4F1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: rowKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          child: Row(
            children: [
              const PriArt('fee_days', width: 38, height: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, label),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Hz.ink,
                      ),
                    ),
                    Text(
                      value,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.edit_calendar_outlined, color: Hz.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Lifestyle & habits" in a sheet, opened from its row.
class _LifestyleSheet extends StatefulWidget {
  const _LifestyleSheet({
    required this.value,
    required this.canRemove,
    this.focus,
  });

  final SearchPriorities value;
  final bool canRemove;
  final String? focus;

  @override
  State<_LifestyleSheet> createState() => _LifestyleSheetState();
}

class _LifestyleSheetState extends State<_LifestyleSheet> {
  late SearchPriorities _value = widget.value;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          key: const Key('priority-lifestyle-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  PriArt(
                    tenantArt(_value, PriorityCriterion.lifestyle),
                    width: 42,
                    height: 38,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      homiziText(context, 'Lifestyle & habits'),
                      style: Hz.display.copyWith(fontSize: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _LifestyleForm(
                value: _value,
                focus: widget.focus,
                onChanged: (next) => setState(() => _value = next),
              ),
              const SizedBox(height: 16),
              HzSignupButton(
                buttonKey: const Key('priority-edit-done'),
                label: 'Done',
                onPressed: () => Navigator.of(context).pop(_value),
              ),
              if (widget.canRemove)
                TextButton(
                  key: const Key('priority-remove'),
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(removeCriterion(_value, PriorityCriterion.lifestyle)),
                  child: Text(
                    homiziText(context, 'Remove from my priorities'),
                    style: const TextStyle(color: HomiziColors.inkSoft),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
