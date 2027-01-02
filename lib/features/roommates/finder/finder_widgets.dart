import 'dart:async';

import 'package:flutter/material.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/matching/match_bands.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/match_score.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/shared/widgets/homizi_full_photo_card.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_filters.dart';
import 'package:homizi/ui/design/hz_signup.dart';

String finderHeadline(int? percent) {
  if (percent == null) {
    return 'Set preferences to see your match';
  }
  if (matchStrength(percent) == MatchStrength.strong && percent >= 85) {
    return 'Great Match!';
  }
  return matchStrengthLabel(matchStrength(percent));
}

class CompatibilityRing extends StatelessWidget {
  const CompatibilityRing({required this.percent, this.size = 72, super.key});

  final int? percent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AnimatedMatchRing(
      percent: percent,
      size: size,
      labelKey: const Key('roommate-percent'),
    );
  }
}

class RoommateActionBar extends StatelessWidget {
  const RoommateActionBar({
    required this.onSkip,
    required this.onMaybe,
    required this.onInterested,
    this.interestedLabel = '',
    this.keyPrefix = 'roommate',
    super.key,
  });

  final VoidCallback onSkip;
  final VoidCallback onMaybe;
  final VoidCallback onInterested;
  final String interestedLabel;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _RoundAction(
          actionKey: Key('$keyPrefix-skip'),
          tooltip: 'Skip',
          color: HomiziColors.white,
          border: HomiziColors.line,
          icon: Icons.close,
          iconColor: HomiziColors.error,
          label: interestedLabel.isEmpty ? null : 'Skip',
          onPressed: onSkip,
        ),
        _RoundAction(
          actionKey: Key('$keyPrefix-maybe'),
          tooltip: 'Maybe',
          color: HomiziColors.accentWash,
          border: HomiziColors.brandGolden,
          icon: Icons.star_rounded,
          iconColor: HomiziColors.ink,
          label: interestedLabel.isEmpty ? null : 'Maybe',
          onPressed: onMaybe,
        ),
        _RoundAction(
          actionKey: Key('$keyPrefix-interested'),
          tooltip: "I'm Interested",
          color: HomiziColors.logoOrange,
          border: HomiziColors.logoOrange,
          icon: Icons.favorite,
          iconColor: HomiziColors.ink,
          label: interestedLabel.isEmpty ? null : interestedLabel,
          onPressed: onInterested,
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.actionKey,
    required this.tooltip,
    required this.color,
    required this.border,
    required this.icon,
    required this.iconColor,
    required this.onPressed,
    this.label,
  });

  final Key actionKey;
  final String tooltip;
  final Color color;
  final Color border;
  final IconData icon;
  final Color iconColor;
  final String? label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: color,
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: HomiziColors.shadow,
      child: InkWell(
        key: label == null ? actionKey : null,
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: border),
          ),
          child: Icon(icon, color: iconColor),
        ),
      ),
    );
    if (label == null) {
      return Tooltip(message: homiziText(context, tooltip), child: button);
    }
    // The label under the circle is part of the same tap target, so a tap on
    // "I'm Interested" (not only on the heart) records the like.
    return Tooltip(
      message: homiziText(context, tooltip),
      child: GestureDetector(
        key: actionKey,
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              button,
              const SizedBox(height: 6),
              Text(
                homiziText(context, label!),
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "26 · Student", with whichever part is missing left out.
String _ageGroupLine(FinderPerson person) {
  final age = person.seeker.age;
  return [
    if (age > 0) '$age',
    if (person.group.trim().isNotEmpty) person.group.trim(),
  ].join(' · ');
}

class RoommateStackCard extends StatelessWidget {
  const RoommateStackCard({
    required this.person,
    required this.index,
    required this.total,
    required this.onOpen,
    this.percent,
    this.onMatch,
    super.key,
  });

  final FinderPerson person;
  final int index;
  final int total;
  final VoidCallback onOpen;
  final VoidCallback? onMatch;

  /// Same [scoreMatch] percent the preview screen shows.
  final int? percent;

  @override
  Widget build(BuildContext context) {
    final photos = [
      personPortrait(
        personId: person.id,
        photoRef: person.seeker.photoRef,
        gallery: person.gallery,
      ),
    ];
    return HomiziFullPhotoCard(
      cardKey: const Key('roommate-card'),
      tapKey: Key('roommate-open-${person.id}'),
      photoHeight: 380,
      title: person.name,
      price: person.seeker.budgetLabel,
      locality: person.traits.city,
      person: true,
      photos: photos,
      verified: person.seeker.trust.anyIdentity,
      onTap: onOpen,
      match: percent == null
          ? null
          : HomiziPhotoMatch(
              percent: percent!,
              matchKey: Key('roommate-card-match-${person.id}'),
              onTap: onMatch,
            ),
      chips: [
        HomiziPhotoChip('${index + 1}/$total'),
        if (_ageGroupLine(person).isNotEmpty)
          HomiziPhotoChip(_ageGroupLine(person)),
        if (person.field.trim().isNotEmpty) HomiziPhotoChip(person.field),
        if (finderLifestyleChips(person).isNotEmpty)
          HomiziPhotoChip(
            finderLifestyleChips(person).first,
            tint: HomiziPhotoChipTint.wash,
          ),
      ],
      lines: [
        if (person.seeker.traits.thoughts.trim().isNotEmpty)
          '“${person.seeker.traits.thoughts.trim()}”',
      ],
    );
  }
}

class RoommateFilterSheet extends StatefulWidget {
  const RoommateFilterSheet({required this.initial, this.city = '', super.key});

  final FinderFilters initial;
  final String city;

  @override
  State<RoommateFilterSheet> createState() => _RoommateFilterSheetState();
}

/// One lifestyle answer as a picture: its wire value, art and label.
typedef _FilterArt = (String value, String art, String label);

/// The Roommate filter sheet in the canvas Filters look (Filters.dc.html):
/// a close button, "Filters" and "Clear all", picture picks that lift when
/// chosen (tap again for any), the budget card, and "Show flatmates".
class _RoommateFilterSheetState extends State<RoommateFilterSheet> {
  late FinderFilters _draft;
  late final TextEditingController _locality;
  late final TextEditingController _language;

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
    _locality = TextEditingController(text: widget.initial.locality);
    _language = TextEditingController(text: widget.initial.language);
  }

  @override
  void dispose() {
    _locality.dispose();
    _language.dispose();
    super.dispose();
  }

  void _clear() {
    setState(() {
      _draft = FinderFilters(groups: widget.initial.groups);
      _locality.clear();
      _language.clear();
    });
  }

  Future<void> _pickMoveIn() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _draft.moveIn ?? DateTime.utc(2026, 11, 30),
      firstDate: DateTime.utc(2026),
      lastDate: DateTime.utc(2027, 12, 31),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _draft = _draft.copyWith(
        moveIn: DateTime.utc(picked.year, picked.month, picked.day),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: RepaintBoundary(
        key: const Key('roommate-filter-shot'),
        child: Material(
          key: const Key('roommate-filter-sheet'),
          color: HomiziColors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height * 0.92),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2DCD6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                _header(context),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    children: _sections(context),
                  ),
                ),
                Container(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottom),
                  decoration: const BoxDecoration(
                    color: HomiziColors.white,
                    border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
                  ),
                  child: HzSignupButton(
                    buttonKey: const Key('roommate-apply-filters'),
                    label: 'Show flatmates',
                    onPressed: () => Navigator.pop(context, _draft),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: homiziText(context, 'Close'),
            excludeSemantics: true,
            child: GestureDetector(
              key: const Key('roommate-filters-close'),
              onTap: () => Navigator.pop(context),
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
              key: const Key('roommate-filters-title'),
              style: Hz.display.copyWith(fontSize: 19),
            ),
          ),
          GestureDetector(
            key: const Key('roommate-filters-clear'),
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
    );
  }

  List<Widget> _sections(BuildContext context) {
    return [
      _arts('Gender', 'gender', _draft.gender, const [
        ('man', 'live_men', 'Male'),
        ('woman', 'live_women', 'Female'),
      ], (v) => _draft = _draft.copyWith(gender: v)),
      const HzFilterHead('Budget per person'),
      _RangeCard(
        rangeKey: const Key('roommate-budget'),
        title:
            '${formatInr(_draft.budgetMin)} – ${formatInr(_draft.budgetMax)}',
        min: 5000,
        max: 30000,
        divisions: 25,
        start: _draft.budgetMin.toDouble().clamp(5000, 30000),
        end: _draft.budgetMax.toDouble().clamp(5000, 30000),
        lowLabel: formatInr(5000),
        highLabel: '${formatInrCompact(30000)}+',
        onChanged: (value) => setState(() {
          _draft = _draft.copyWith(
            budgetMin: (value.start / 1000).round() * 1000,
            budgetMax: (value.end / 1000).round() * 1000,
          );
        }),
      ),
      _arts(
        'Food',
        'diet',
        _draft.diet,
        const [
          ('veg', 'food_veg', 'Veg'),
          ('non_veg', 'food_non_veg', 'Non-veg'),
        ],
        (v) => _draft = _draft.copyWith(diet: v, vegetarian: false),
      ),
      _arts(
        'Smoking',
        'smoking',
        _draft.smoking,
        const [
          ('never', 'smoke_no', 'Non-smoker'),
          ('sometimes', 'smoke_occasional', 'Occasionally'),
          ('regularly', 'smoke_yes', 'Regularly'),
        ],
        (v) => _draft = _draft.copyWith(smoking: v, nonSmoker: false),
      ),
      _arts(
        'Drinking',
        'drinking',
        _draft.drinking,
        const [
          ('no', 'drink_no', 'No'),
          ('occasional', 'drink_occasional', 'Occasional'),
          ('yes', 'drink_yes', 'Yes'),
        ],
        (v) => _draft = _draft.copyWith(drinking: v, occasionalDrinking: false),
      ),
      _arts('Sleep', 'sleep', _draft.sleep, const [
        ('early', 'sleep_early', 'Early'),
        ('flexible', 'sleep_flexible', 'Flexible'),
        ('night', 'sleep_night', 'Night'),
      ], (v) => _draft = _draft.copyWith(sleep: v)),
      _arts(
        'Cleanliness',
        'clean',
        '${_draft.cleanliness}',
        const [
          ('3', 'tidy_relaxed', '3+'),
          ('4', 'tidy_average', '4+'),
          ('5', 'tidy_very', '5'),
        ],
        (v) => _draft = _draft.copyWith(
          cleanliness: v == 'any' ? 0 : int.parse(v),
        ),
      ),
      _arts('Guests', 'guests', _draft.guests, const [
        ('rare', 'guests_rare', 'Rare'),
        ('sometimes', 'guests_sometimes', 'Sometimes'),
        ('often', 'guests_often', 'Often'),
      ], (v) => _draft = _draft.copyWith(guests: v)),
      _arts('Work from home', 'wfh', _draft.wfh, const [
        ('home', 'work_home', 'Home'),
        ('hybrid', 'work_hybrid', 'Hybrid'),
        ('office', 'work_office', 'Office'),
      ], (v) => _draft = _draft.copyWith(wfh: v)),
      _arts(
        'Pets',
        'pets',
        _draft.petFriendly ? 'ok' : 'any',
        const [('ok', 'pets_ok', 'Pet friendly')],
        (v) => _draft = _draft.copyWith(petFriendly: v == 'ok'),
      ),
      const HzFilterHead('Age'),
      _RangeCard(
        rangeKey: const Key('roommate-age'),
        title: _draft.ageMin == 0 && _draft.ageMax == 0
            ? homiziText(context, 'Any age')
            : '${_draft.ageMin}–${_draft.ageMax} ${homiziText(context, 'years')}',
        min: 18,
        max: 60,
        divisions: 42,
        start: (_draft.ageMin == 0 ? 21 : _draft.ageMin).toDouble(),
        end: (_draft.ageMax == 0 ? 35 : _draft.ageMax).toDouble(),
        lowLabel: '18',
        highLabel: '60',
        onChanged: (value) => setState(() {
          _draft = _draft.copyWith(
            ageMin: value.start.round(),
            ageMax: value.end.round(),
          );
        }),
      ),
      const HzFilterHead('Language'),
      TextField(
        key: const Key('roommate-language'),
        controller: _language,
        decoration: _fieldDecoration(context, 'Any language'),
        onChanged: (value) => _draft = _draft.copyWith(language: value.trim()),
      ),
      const HzFilterHead('Preferred location'),
      PlaceAutocompleteField(
        fieldKey: const Key('roommate-preferred-location'),
        controller: _locality,
        labelText: homiziText(context, 'Preferred location'),
        hintText: homiziText(context, 'Search a locality'),
        includedPrimaryTypes: const ['sublocality', 'neighborhood'],
        nearbyLocalities: catalogLocalitySuggestions(widget.city),
        biasPoint: cityCentreFor(widget.city),
        onSelected: (place) {
          final name = pickedLocalityName(place, widget.city);
          if (name.isEmpty) {
            return;
          }
          _locality.text = name;
          setState(() => _draft = _draft.copyWith(locality: name));
        },
      ),
      const HzFilterHead('Move-in date'),
      Semantics(
        button: true,
        child: GestureDetector(
          key: const Key('roommate-move-in'),
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(_pickMoveIn()),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            decoration: Hz.card(radius: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _draft.moveIn == null
                        ? homiziText(context, 'Any date')
                        : finderMoveInLabel(_draft.moveIn),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Hz.ink,
                    ),
                  ),
                ),
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 18,
                  color: Hz.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  InputDecoration _fieldDecoration(BuildContext context, String hint) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide(color: Color(0xFFE2DCD6)),
    );
    return InputDecoration(
      hintText: homiziText(context, hint),
      hintStyle: const TextStyle(color: Hz.muted),
      filled: true,
      fillColor: HomiziColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: Hz.orange, width: 1.6),
      ),
    );
  }

  /// A row of picture picks. The picked one lifts; tapping it again means
  /// any, as on the canvas Filters board.
  Widget _arts(
    String title,
    String keyName,
    String selected,
    List<_FilterArt> options,
    ValueChanged<String> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HzFilterHead(title),
        Row(
          children: [
            for (final (value, art, label) in options)
              Expanded(
                child: HzArtPick(
                  pickKey: Key('roommate-filter-$keyName-$value'),
                  art: art,
                  label: label,
                  selected: selected == value,
                  onTap: () => setState(
                    () => onChanged(selected == value ? 'any' : value),
                  ),
                ),
              ),
            for (var i = options.length; i < 4; i++)
              const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ],
    );
  }
}

/// The canvas budget card, with a range: the chosen span large, the
/// orange range slider, and its two ends under it.
class _RangeCard extends StatelessWidget {
  const _RangeCard({
    required this.rangeKey,
    required this.title,
    required this.min,
    required this.max,
    required this.divisions,
    required this.start,
    required this.end,
    required this.lowLabel,
    required this.highLabel,
    required this.onChanged,
  });

  final Key rangeKey;
  final String title;
  final double min;
  final double max;
  final int divisions;
  final double start;
  final double end;
  final String lowLabel;
  final String highLabel;
  final ValueChanged<RangeValues> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Hz.display.copyWith(fontSize: 19)),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Hz.orange,
              inactiveTrackColor: const Color(0xFFEEE9E4),
              thumbColor: HomiziColors.white,
              overlayColor: const Color(0x22F75620),
              trackHeight: 4,
            ),
            child: RangeSlider(
              key: rangeKey,
              min: min,
              max: max,
              divisions: divisions,
              values: RangeValues(start, end),
              onChanged: onChanged,
            ),
          ),
          Row(
            children: [
              Text(
                lowLabel,
                style: const TextStyle(fontSize: 11.5, color: Hz.muted),
              ),
              const Spacer(),
              Text(
                highLabel,
                style: const TextStyle(fontSize: 11.5, color: Hz.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
