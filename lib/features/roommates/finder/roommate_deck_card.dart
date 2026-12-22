import 'package:flutter/material.dart';
import 'package:homizi/core/format/occupation_label.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/profile/profile_extras.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/finder/finder_widgets.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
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
    final moves = person.traits.moveIn != null
        ? person.seeker.moveInLabel
        : '';
    final firstLine = [
      if (who.isNotEmpty) who,
      if (place.isNotEmpty) 'Looking in $place',
    ].join(' · ');
    final secondLine = [
      if (budget.isNotEmpty) budget,
      if (moves.isNotEmpty) moves,
    ].join(' · ');
    final life = finderLifestyleChips(person);
    final pictured = [
      for (final label in life)
        if (choicePhotoAsset(label) != null) label,
    ];
    final worded = [
      for (final label in life)
        if (choicePhotoAsset(label) == null) label,
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // Short screens keep the photo big and drop the lifestyle row.
        final roomy = box.maxHeight >= 560;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _photo(context, person, portrait, prompt),
            ),
            // White behind the details, so a card waiting behind never
            // shows through.
            ColoredBox(
              color: Colors.white,
              child: Padding(
                key: Key('roommate-glass-${person.id}'),
                padding: EdgeInsets.fromLTRB(4, roomy ? 18 : 12, 4, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 28,
                        letterSpacing: -0.56,
                      ),
                    ),
                    if (firstLine.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          firstLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Hz.muted,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ),
                    if (secondLine.isNotEmpty)
                      Text(
                        secondLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Hz.muted,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    if (widget.activity != null || otherCity != null) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ?widget.activity,
                          if (otherCity != null)
                            KeyedSubtree(
                              key: Key('different-city-${person.id}'),
                              child: _FactChip(
                                icon: Icons.location_city_outlined,
                                label: otherCity,
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (roomy && life.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      if (pictured.isNotEmpty) const _LivesLikeYou(),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(
                          children: [
                            for (var i = 0; i < pictured.length; i++)
                              _EnterChip(
                                motion: _enter,
                                index: i,
                                child: _LifeChip(label: pictured[i]),
                              ),
                            for (var i = 0; i < worded.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: _EnterChip(
                                  motion: _enter,
                                  index: pictured.length + i,
                                  child: _LifeChip(label: worded[i]),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (roomy && !widget.quiet) ...[
                      const SizedBox(height: 8),
                      _Reasons(reasons: widget.reasons, motion: _enter),
                    ],
                    if (!widget.quiet) ...[
                      SizedBox(height: roomy ? 12 : 8),
                      // Swipe works too; the buttons are for one tap.
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: _SkipButton(onPressed: widget.onSkip),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: HzCta(
                              buttonKey: const Key('roommate-interested'),
                              label: "I'm Interested",
                              onPressed: widget.onInterested,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _photo(
    BuildContext context,
    FinderPerson person,
    String? portrait,
    ProfilePromptAnswer? prompt,
  ) {
    const radius = BorderRadius.all(Radius.circular(26));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: widget.quiet
            ? Border.all(color: const Color(0xFFF0E6DE))
            : null,
        boxShadow: [
          BoxShadow(
            color: widget.quiet
                ? const Color(0x0F172033)
                : const Color(0x29172033),
            blurRadius: widget.quiet ? 24 : 44,
            offset: Offset(0, widget.quiet ? 10 : 22),
          ),
        ],
      ),
      child: Material(
        key: Key('roommate-open-${person.id}'),
        color: Hz.wash,
        clipBehavior: Clip.antiAlias,
        borderRadius: radius,
        child: InkWell(
          onTap: widget.quiet ? null : widget.onOpen,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (portrait == null)
                Center(
                  child: Text(
                    person.name.trim().isEmpty
                        ? '?'
                        : person.name.trim().substring(0, 1).toUpperCase(),
                    style: Hz.display.copyWith(
                      color: Hz.accent,
                      fontSize: 72,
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
              if (!widget.quiet && _pages > 1)
                Positioned.fill(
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
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: Row(
                    key: Key('roommate-photo-bars-${person.id}'),
                    children: [
                      for (var i = 0; i < _pages; i++)
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: i == _index
                                  ? Hz.orange
                                  : const Color(0xB3FFFFFF),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (prompt != null && !widget.quiet)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: _pages > 1 ? 28 : 14,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: DecoratedBox(
                      key: ValueKey(
                        'roommate-prompt-${person.id}-${prompt.key}',
                      ),
                      decoration: Hz.card(radius: 18),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, prompt.question),
                              style: const TextStyle(
                                color: Hz.muted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              prompt.answer,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: Hz.display.copyWith(
                                fontSize: 18,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (!widget.quiet)
                Positioned(
                  left: 14,
                  top: 14,
                  child:
                      widget.matchBadge ??
                      CompatibilityRing(percent: widget.percent, size: 44),
                ),
            ],
          ),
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
            color: Hz.ink,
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
                      color: Hz.orange,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        lines[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Hz.muted),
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
        color: Hz.wash,
        border: Border.all(color: const Color(0xFFF5DDD0)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Hz.orange),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Hz.ink,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.fitlbl`: the orange "Lives like you" tag over the lifestyle pictures.
class _LivesLikeYou extends StatelessWidget {
  const _LivesLikeYou();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xEBF75620),
          borderRadius: BorderRadius.circular(99),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33D63E12),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_border_rounded, size: 13, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              homiziText(context, 'LIVES LIKE YOU'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.66,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.fc`: a lifestyle picture on a soft peach disc with a tick and its name.
class _LifeChip extends StatelessWidget {
  const _LifeChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final photo = choicePhotoAsset(label);
    if (photo != null) {
      return Semantics(
        label: label,
        excludeSemantics: true,
        child: SizedBox(
          key: Key('roommate-life-picture-$label'),
          width: 64,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Hz.wash,
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFF5DDD0)),
                      ),
                      child: Image.asset(
                        photo,
                        width: 38,
                        height: 36,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) =>
                            Icon(_icon(label), size: 18, color: Hz.muted),
                      ),
                    ),
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: Hz.orange,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.check,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                homiziText(context, label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Hz.ink,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Hz.wash,
        border: Border.all(color: const Color(0xFFF5DDD0)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon(label), size: 15, color: Hz.orange),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Hz.ink,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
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

/// `.btn.sec`: the white Skip button with a thin warm border.
class _SkipButton extends StatelessWidget {
  const _SkipButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const Key('roommate-skip'),
        onTap: onPressed,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Hz.line, width: 1.5),
          ),
          child: Text(
            homiziText(context, 'Skip'),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              color: Hz.ink,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
