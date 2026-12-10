import 'package:flutter/material.dart';
import 'package:homizi/core/format/occupation_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/finder/finder_widgets.dart';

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
    super.key,
  });

  final FinderPerson person;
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

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 640),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant RoommateDeckCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.person.id != widget.person.id) {
      _enter.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final portrait = savedPersonPhoto(
      photoRef: person.seeker.photoRef,
      gallery: person.gallery,
    );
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
              ListingPhoto(
                asset: portrait,
                semanticLabel: person.name,
                alignment: Alignment.topCenter,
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
                left: 0,
                right: 0,
                bottom: 18,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _DeckButton(
                      actionKey: const Key('roommate-skip'),
                      tooltip: 'Skip',
                      icon: Icons.close,
                      size: 60,
                      fill: HomiziColors.glassStrong,
                      border: HomiziColors.glassEdge,
                      iconColor: HomiziColors.ink,
                      onPressed: widget.onSkip,
                    ),
                    const SizedBox(width: 18),
                    _DeckButton(
                      actionKey: const Key('roommate-interested'),
                      tooltip: "I'm Interested",
                      icon: Icons.favorite,
                      size: 76,
                      fill: HomiziColors.logoOrange,
                      border: HomiziColors.logoOrange,
                      iconColor: HomiziColors.white,
                      onPressed: widget.onInterested,
                    ),
                    if (widget.onSave != null) ...[
                      const SizedBox(width: 18),
                      _DeckButton(
                        actionKey: const Key('roommate-save'),
                        tooltip: 'Save for later',
                        icon: Icons.bookmark_border,
                        size: 60,
                        fill: HomiziColors.glassStrong,
                        border: HomiziColors.glassEdge,
                        iconColor: HomiziColors.ink,
                        onPressed: widget.onSave!,
                      ),
                    ],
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

class _LifeChip extends StatelessWidget {
  const _LifeChip({required this.label});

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
    required this.tooltip,
    required this.icon,
    required this.fill,
    required this.border,
    required this.iconColor,
    required this.onPressed,
    this.size = 64,
  });

  final double size;

  final Key actionKey;
  final String tooltip;
  final IconData icon;
  final Color fill;
  final Color border;
  final Color iconColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: actionKey,
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: iconColor,
        fixedSize: Size(size, size),
        side: BorderSide(color: border, width: 1.5),
      ),
      icon: Icon(icon, size: size * 0.42),
    );
  }
}
