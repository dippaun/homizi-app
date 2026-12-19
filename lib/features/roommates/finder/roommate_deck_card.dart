import 'package:flutter/material.dart';
import 'package:homizi/core/format/occupation_label.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/profile/profile_extras.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/finder/finder_widgets.dart';
import 'package:homizi/ui/kit/choice_photos.dart';

/// Full-width profile card for the Find Roomie deck.
class RoommateDeckCard extends StatefulWidget {
  const RoommateDeckCard({
    required this.person,
    required this.percent,
    required this.reasons,
    required this.onOpen,
    required this.onSkip,
    required this.onInterested,
    this.onSave,
    this.quiet = false,
    this.viewerCity = '',
    this.matchBadge,
    this.activity,
    super.key,
  });

  final FinderPerson person;

  /// "Active today" / "Active this week" chip, when the caller has one.
  final Widget? activity;
  final int? percent;
  final List<String> reasons;
  final VoidCallback onOpen;
  final VoidCallback onSkip;
  final VoidCallback onInterested;

  /// Keeps the person for later (the swipe-up action). Hidden when null.
  final VoidCallback? onSave;

  /// Back card in the stack. No buttons, so the front card stays the control.
  final bool quiet;

  /// The viewer's city. A different city draws the city chip.
  final String viewerCity;

  /// Rules-engine badge. When set, it replaces [percent].
  final Widget? matchBadge;

  @override
  State<RoommateDeckCard> createState() => _RoommateDeckCardState();
}

class _RoommateDeckCardState extends State<RoommateDeckCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter;

  /// Every saved photo and answer for this person, read from the database
  /// (profile_media). Tapping the photo steps through them, Hinge style.
  List<String> _photos = const [];
  List<ProfilePromptAnswer> _prompts = const [];
  var _index = 0;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 640),
    )..forward();
    _loadMedia();
  }

  @override
  void didUpdateWidget(covariant RoommateDeckCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.person.id != widget.person.id) {
      _enter.forward(from: 0);
      _photos = const [];
      _prompts = const [];
      _index = 0;
      _loadMedia();
    }
  }

  Future<void> _loadMedia() async {
    final id = widget.person.id;
    final store = ProfileMediaStore.tryLive();
    if (store == null || !isUuid(id)) {
      return;
    }
    final media = await store.load(userId: id);
    if (!mounted || widget.person.id != id) {
      return;
    }
    setState(() {
      _photos = [for (final photo in media.photos) ?store.urlFor(photo.path)];
      _prompts = [
        for (final prompt in media.prompts)
          if (prompt.answer.trim().isNotEmpty) prompt,
      ];
      _index = 0;
    });
  }

  /// One page per saved photo.
  int get _pages => _photos.isEmpty ? 1 : _photos.length;

  void _step(TapUpDetails details, double width) {
    if (_pages < 2) {
      widget.onOpen();
      return;
    }
    final back = details.localPosition.dx < width / 3;
    setState(() {
      _index = (back ? _index - 1 : _index + 1).clamp(0, _pages - 1);
    });
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final portrait = _photos.isNotEmpty
        ? _photos[_index.clamp(0, _photos.length - 1)]
        : savedPersonPhoto(
            photoRef: person.seeker.photoRef,
            gallery: person.gallery,
          );
    // An answer shows on every photo after the first, one per photo.
    final prompt = _index > 0 && _index - 1 < _prompts.length
        ? _prompts[_index - 1]
        : (_photos.length < 2 && _prompts.isNotEmpty ? _prompts.first : null);
    final otherCity = differentCityNote(person.traits.city, widget.viewerCity);
    final profession = !engineShowsDetail(EngineDetail.occupation)
        ? ''
        : person.seeker.profession.trim().isNotEmpty
        ? person.seeker.profession
        : person.field.trim() == 'Roommate'
        ? ''
        : person.field;
    final who = ageProfessionLine(age: 0, profession: profession);
    final place =
        person.traits.localities.isNotEmpty ||
            person.traits.city.trim().isNotEmpty
        ? person.seeker.localityLabel
        : '';
    final budget =
        person.traits.budgetMinInr != null || person.traits.budgetMaxInr != null
        ? person.seeker.budgetLabel
        : '';
    final facts = <(IconData, String)>[
      if (person.traits.moveIn != null)
        (Icons.calendar_today_outlined, person.seeker.moveInLabel),
    ];
    final life = finderLifestyleChips(person);
    return Material(
      key: Key('roommate-open-${person.id}'),
      color: HomiziColors.ink,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.all(Radius.circular(28)),
      child: InkWell(
        onTap: widget.quiet ? null : widget.onOpen,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (portrait == null)
              ColoredBox(
                color: HomiziColors.accentWash,
                child: Center(
                  child: Text(
                    person.name.trim().isEmpty
                        ? '?'
                        : person.name.trim().substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      color: HomiziColors.accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 72,
                    ),
                  ),
                ),
              )
            else
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: ListingPhoto(
                  key: ValueKey('roommate-photo-${person.id}-$_index'),
                  asset: portrait,
                  semanticLabel: person.name,
                  alignment: Alignment.topCenter,
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    HomiziColors.clear,
                    HomiziColors.clear,
                    HomiziColors.inkPressed,
                  ],
                  stops: [0.28, 0.48, 1],
                ),
              ),
            ),
            // The match light runs round the card to the score (Glow edge,
            // Deep's pick on Dec 19).
            if (!widget.quiet)
              Positioned.fill(
                child: IgnorePointer(
                  child: widget.percent != null
                      ? MatchGlowEdge(
                          key: Key('roommate-glow-${person.id}'),
                          score: widget.percent!,
                          radius: 28,
                        )
                      : FlatmateFitGlow(
                          key: Key('roommate-glow-${person.id}'),
                          userId: person.id,
                          radius: 28,
                        ),
                ),
              ),
            if (!widget.quiet && _pages > 1)
              Positioned.fill(
                bottom: 260,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    key: Key('roommate-photo-tap-${person.id}'),
                    behavior: HitTestBehavior.translucent,
                    onTapUp: (details) => _step(details, box.maxWidth),
                  ),
                ),
              ),
            if (_pages > 1)
              Positioned(
                top: 10,
                left: 12,
                right: 12,
                child: Row(
                  key: Key('roommate-photo-bars-${person.id}'),
                  children: [
                    for (var i = 0; i < _pages; i++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i == _index
                                ? HomiziColors.white
                                : const Color(0x66FFFFFF),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (prompt != null && !widget.quiet)
              Positioned(
                left: 16,
                right: 16,
                top: 28,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: DecoratedBox(
                    key: ValueKey('roommate-prompt-${person.id}-${prompt.key}'),
                    decoration: BoxDecoration(
                      color: HomiziColors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33172033),
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(context, prompt.question),
                            style: const TextStyle(
                              color: HomiziColors.muted,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            prompt.answer,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              color: HomiziColors.ink,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: widget.quiet ? 12 : 112,
              child: GlassSurface(
                key: Key('roommate-glass-${person.id}'),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 28,
                      ),
                    ),
                    if (widget.activity != null) ...[
                      const SizedBox(height: 6),
                      widget.activity!,
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        widget.matchBadge ??
                            CompatibilityRing(
                              percent: widget.percent,
                              size: 44,
                            ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (place.isNotEmpty)
                                Text(
                                  place,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: HomiziColors.inkSoft,
                                    fontSize: 13,
                                  ),
                                ),
                              if (budget.isNotEmpty)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    budget,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      color: HomiziColors.ink,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 19,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (who.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        who,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: HomiziColors.inkSoft,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (otherCity != null)
                          _EnterChip(
                            motion: _enter,
                            index: 0,
                            child: KeyedSubtree(
                              key: Key('different-city-${person.id}'),
                              child: _FactChip(
                                icon: Icons.location_city_outlined,
                                label: otherCity,
                              ),
                            ),
                          ),
                        for (var i = 0; i < facts.length; i++)
                          _EnterChip(
                            motion: _enter,
                            index: i,
                            child: _FactChip(
                              icon: facts[i].$1,
                              label: facts[i].$2,
                            ),
                          ),
                        if (life.any((l) => choicePhotoAsset(l) != null))
                          const _LivesLikeYou(),
                        for (var i = 0; i < life.length; i++)
                          _EnterChip(
                            motion: _enter,
                            index: facts.length + i,
                            child: _LifeChip(label: life[i]),
                          ),
                      ],
                    ),
                    if (!widget.quiet) ...[
                      const SizedBox(height: 10),
                      _Reasons(reasons: widget.reasons, motion: _enter),
                    ],
                  ],
                ),
              ),
            ),
            if (!widget.quiet)
              Positioned(
                left: 12,
                right: 12,
                bottom: 14,
                // Text buttons only (UI kit, Dec 2026): no round icons on
                // cards. Swipe up still saves for later.
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _DeckButton(
                        actionKey: const Key('roommate-skip'),
                        label: 'Skip',
                        fill: HomiziColors.white,
                        text: HomiziColors.ink,
                        onPressed: widget.onSkip,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: _DeckButton(
                        actionKey: const Key('roommate-interested'),
                        label: "I'm Interested",
                        fill: HomiziColors.primary,
                        text: HomiziColors.onPrimary,
                        onPressed: widget.onInterested,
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
}

class _Reasons extends StatelessWidget {
  const _Reasons({required this.reasons, required this.motion});

  final List<String> reasons;
  final Animation<double> motion;

  @override
  Widget build(BuildContext context) {
    final lines = reasons.take(3).toList();
    if (lines.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Why this match'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < lines.length; i++)
          FadeTransition(
            opacity: CurvedAnimation(
              parent: motion,
              curve: Interval(0.15 + i * 0.2, 1, curve: Curves.easeOut),
            ),
            child: SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0.08, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: motion,
                      curve: Interval(0.15 + i * 0.2, 1, curve: Curves.easeOut),
                    ),
                  ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome,
                      size: 16,
                      color: HomiziColors.logoOrange,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        lines[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HomiziColors.inkSoft),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EnterChip extends StatelessWidget {
  const _EnterChip({
    required this.motion,
    required this.index,
    required this.child,
  });

  final Animation<double> motion;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = (0.08 * index).clamp(0.0, 0.7);
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: motion,
        curve: Interval(start, 1, curve: Curves.easeOut),
      ),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
            .animate(
              CurvedAnimation(
                parent: motion,
                curve: Interval(start, 1, curve: Curves.easeOut),
              ),
            ),
        child: child,
      ),
    );
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.soft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: HomiziColors.logoOrange),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small orange label in front of the lifestyle pictures.
class _LivesLikeYou extends StatelessWidget {
  const _LivesLikeYou();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      alignment: Alignment.center,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: HomiziColors.logoOrange,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          homiziText(context, 'LIVES LIKE YOU'),
          style: const TextStyle(
            color: HomiziColors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

class _LifeChip extends StatelessWidget {
  const _LifeChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final photo = choicePhotoAsset(label);
    if (photo != null) {
      // Pictures, not words, for how they live (Deep, Dec 19).
      return Semantics(
        label: label,
        excludeSemantics: true,
        child: SizedBox(
          key: Key('roommate-life-picture-$label'),
          width: 48,
          height: 48,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: HomiziColors.accentWash,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0x59F75620),
                    width: 1.5,
                  ),
                ),
                child: Image.asset(
                  photo,
                  width: 34,
                  height: 32,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      Icon(_icon(label), size: 18, color: HomiziColors.inkSoft),
                ),
              ),
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 17,
                  height: 17,
                  decoration: BoxDecoration(
                    color: HomiziColors.logoOrange,
                    shape: BoxShape.circle,
                    border: Border.all(color: HomiziColors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.check,
                    size: 10,
                    color: HomiziColors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.soft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon(label), size: 16, color: HomiziColors.inkSoft),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _icon(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('pet')) {
      return Icons.pets;
    }
    if (lower.contains('smok')) {
      return Icons.smoke_free;
    }
    if (lower.contains('drink')) {
      return Icons.local_bar_outlined;
    }
    if (lower.contains('veg')) {
      return Icons.restaurant_outlined;
    }
    return Icons.favorite_border;
  }
}

class _DeckButton extends StatelessWidget {
  const _DeckButton({
    required this.actionKey,
    required this.label,
    required this.fill,
    required this.text,
    required this.onPressed,
  });

  final Key actionKey;
  final String label;
  final Color fill;
  final Color text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      key: actionKey,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: text,
        minimumSize: const Size.fromHeight(54),
        elevation: 4,
        shadowColor: HomiziColors.glassShadow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Text(homiziText(context, label)),
    );
  }
}
