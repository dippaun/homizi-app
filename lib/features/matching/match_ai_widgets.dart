import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/matching/match_ai.dart';
import 'package:homizi/features/matching/match_ai_facts.dart';
import 'package:homizi/features/matching/match_ai_store.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/session/sign_in_source.dart';

/// Starts a profile read after sign-in and whenever saved answers change.
class MatchAiProfileBinder extends ConsumerStatefulWidget {
  const MatchAiProfileBinder({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<MatchAiProfileBinder> createState() =>
      _MatchAiProfileBinderState();
}

class _MatchAiProfileBinderState extends ConsumerState<MatchAiProfileBinder> {
  @override
  void initState() {
    super.initState();
    MatchAiSignals.instance.addListener(_ping);
    WidgetsBinding.instance.addPostFrameCallback((_) => _ping());
  }

  @override
  void dispose() {
    MatchAiSignals.instance.removeListener(_ping);
    super.dispose();
  }

  void _ping() {
    if (!mounted) {
      return;
    }
    ref.read(matchAiProfileProvider.notifier).request();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(searchPrioritiesProvider, (previous, next) => _ping());
    ref.listen(hostTenantPrioritiesProvider, (previous, next) => _ping());
    ref.listen(officeRevisionProvider, (previous, next) => _ping());
    ref.listen(currentRoleProvider, (previous, next) => _ping());
    ref.listen(signedInProvider, (previous, next) => _ping());
    return widget.child;
  }
}

/// Fades a section in once it exists. Nothing is shown while it is empty.
class MatchAiFadeIn extends StatefulWidget {
  const MatchAiFadeIn({required this.child, super.key});

  final Widget? child;

  @override
  State<MatchAiFadeIn> createState() => _MatchAiFadeInState();
}

class _MatchAiFadeInState extends State<MatchAiFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    if (widget.child != null) {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant MatchAiFadeIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.child == null) {
      _controller.value = 0;
      return;
    }
    if (oldWidget.child == null) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (child == null) {
      return const SizedBox.shrink();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _controller,
        curve: const Cubic(0.2, 0.8, 0.2, 1),
      ),
      child: child,
    );
  }
}

class MatchAiExplanationSlot extends ConsumerWidget {
  const MatchAiExplanationSlot({required this.request, super.key});

  final MatchAiRequest? request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = this.request;
    if (request == null) {
      return const SizedBox.shrink();
    }
    final insight = ref.watch(matchAiInsightProvider(request)).asData?.value;
    final text = insight?.explanation.trim() ?? '';
    return MatchAiFadeIn(
      child: text.isEmpty ? null : _ExplanationCard(text: text),
    );
  }
}

class _ExplanationCard extends StatelessWidget {
  const _ExplanationCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('match-ai-explanation'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HomiziColors.accentWash,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HomiziColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _AiMark(),
          const SizedBox(height: 8),
          Text(
            homiziText(context, text),
            style: const TextStyle(
              color: HomiziColors.ink,
              fontSize: 14,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class MatchAiPlaceLineSlot extends ConsumerWidget {
  const MatchAiPlaceLineSlot({required this.request, super.key});

  final MatchAiRequest? request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = this.request;
    final place = request?.place;
    if (request == null || place == null || !place.hasOffice) {
      return const SizedBox.shrink();
    }
    final line =
        ref.watch(matchAiInsightProvider(request)).asData?.value?.placeLine ??
        '';
    return MatchAiFadeIn(
      child: line.trim().isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    size: 16,
                    color: HomiziColors.logoOrange,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      homiziText(context, line.trim()),
                      key: const Key('match-ai-place-line'),
                      style: const TextStyle(
                        color: HomiziColors.inkSoft,
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// "Answer these to improve matches" from the cached profile. Hidden until ready.
class MatchAiPromptStrip extends ConsumerWidget {
  const MatchAiPromptStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(matchAiProfileProvider);
    final priorities = ref.watch(searchPrioritiesProvider);
    final answered = matchAiAnswered(priorities: priorities);
    final missing = openMatchAiMissing(profile, answered);
    if (missing.isEmpty) {
      return const SizedBox.shrink();
    }
    return MatchAiFadeIn(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          key: const Key('match-ai-missing'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: HomiziColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: HomiziColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                homiziText(context, 'Answer these to improve matches'),
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final field in missing)
                    ActionChip(
                      key: Key('match-ai-ask-$field'),
                      label: Text(
                        homiziText(context, matchAiFieldLabels[field] ?? field),
                      ),
                      onPressed: () =>
                          context.push('${RoutePaths.priorities}?focus=$field'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiMark extends StatelessWidget {
  const _AiMark();

  @override
  Widget build(BuildContext context) {
    return const Text.rich(
      TextSpan(
        text: 'HOMIZI ',
        style: TextStyle(color: HomiziColors.ink),
        children: [
          TextSpan(
            text: 'AI',
            style: TextStyle(color: HomiziColors.accent),
          ),
        ],
      ),
      style: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 13,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
      ),
    );
  }
}

/// Confirm chips for the priorities screen. Confirming fills the draft only.
class MatchAiPriorityHints extends ConsumerWidget {
  const MatchAiPriorityHints({
    required this.draft,
    required this.onApply,
    required this.onAsk,
    super.key,
  });

  final SearchPriorities draft;
  final ValueChanged<SearchPriorities> onApply;
  final void Function(String focus) onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(matchAiProfileProvider);
    final answered = matchAiAnswered(priorities: draft);
    final missing = openMatchAiMissing(profile, answered);
    final inferred = openMatchAiInferred(profile, answered);
    if (missing.isEmpty && inferred.isEmpty) {
      return const SizedBox.shrink();
    }
    return MatchAiFadeIn(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (missing.isNotEmpty)
              Container(
                key: const Key('match-ai-missing'),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HomiziColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: HomiziColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'Answer these to improve matches'),
                      style: const TextStyle(
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final field in missing)
                          ActionChip(
                            key: Key('match-ai-ask-$field'),
                            label: Text(
                              homiziText(
                                context,
                                matchAiFieldLabels[field] ?? field,
                              ),
                            ),
                            onPressed: () => onAsk(field),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            if (inferred.isNotEmpty)
              Container(
                key: const Key('match-ai-inferred'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HomiziColors.accentWash,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'We noticed from your bio…'),
                      style: const TextStyle(
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      homiziText(
                        context,
                        'Confirm to add it. It is not used in your match score until you save.',
                      ),
                      style: const TextStyle(
                        color: HomiziColors.inkSoft,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final item in inferred)
                          ActionChip(
                            key: Key('match-ai-confirm-${item.field}'),
                            avatar: const Icon(
                              Icons.auto_awesome,
                              size: 16,
                              color: HomiziColors.logoOrange,
                            ),
                            label: Text(homiziText(context, item.label)),
                            onPressed: () {
                              final next = applyConfirmedHabit(draft, item);
                              if (next != null) {
                                onApply(next);
                              }
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Writes one confirmed habit onto the draft. Does not mark it saved.
SearchPriorities? applyConfirmedHabit(
  SearchPriorities current,
  MatchAiInferred item,
) {
  if (!matchAiHabitValues.containsKey(item.field)) {
    return null;
  }
  final allowed = matchAiHabitValues[item.field]!;
  if (!allowed.contains(item.value)) {
    return null;
  }
  final existing = switch (item.field) {
    'smoking' => current.smoking,
    'drinking' => current.drinking,
    'food' => current.food,
    'pets' => current.pets,
    'schedule' => current.schedule,
    'work' => current.workStyle,
    'tidy' => current.tidy,
    'guests' => current.guests,
    'cooking' => current.cooking,
    _ => '',
  };
  if (existing.trim().isNotEmpty && existing != 'undisclosed') {
    return null;
  }
  return switch (item.field) {
    'smoking' => current.copyWith(smoking: item.value),
    'drinking' => current.copyWith(drinking: item.value),
    'food' => current.copyWith(food: item.value),
    'pets' => current.copyWith(pets: item.value),
    'schedule' => current.copyWith(schedule: item.value),
    'work' => current.copyWith(workStyle: item.value),
    'tidy' => current.copyWith(tidy: item.value),
    'guests' => current.copyWith(guests: item.value),
    'cooking' => current.copyWith(cooking: item.value),
    _ => null,
  };
}
