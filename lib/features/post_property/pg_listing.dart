import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/listing_wizard_steps.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_desk.dart';
import 'package:homizi/ui/design/hz_listing_data.dart';

/// Paying-guest answers stored as one JSON value on the existing
/// `wizard:pg` feature row. No new database column.
class PgListingDetails {
  const PgListingDetails({
    this.singlePrice = '',
    this.doublePrice = '',
    this.triplePrice = '',
    this.meals,
    this.gender = '',
    this.curfew = '',
    this.rules = '',
    this.visitors = '',
    this.rooms,
    this.bedsPerRoom,
  });

  final String singlePrice;
  final String doublePrice;
  final String triplePrice;

  /// Null until the PG owner answers. Never assumed.
  final bool? meals;

  /// `boys`, `girls`, or `coliving`.
  final String gender;
  final String curfew;
  final String rules;

  /// `not_allowed`, `common_area`, or `allowed`. Empty until answered.
  final String visitors;

  /// Rooms in the PG and beds in each room. Null until answered.
  final int? rooms;
  final int? bedsPerRoom;

  bool get isEmpty =>
      singlePrice.trim().isEmpty &&
      doublePrice.trim().isEmpty &&
      triplePrice.trim().isEmpty &&
      meals == null &&
      gender.trim().isEmpty &&
      curfew.trim().isEmpty &&
      rules.trim().isEmpty &&
      visitors.trim().isEmpty &&
      rooms == null &&
      bedsPerRoom == null;

  String encode() {
    if (isEmpty) {
      return '';
    }
    return jsonEncode({
      'single': singlePrice.trim(),
      'double': doublePrice.trim(),
      'triple': triplePrice.trim(),
      if (meals != null) 'meals': meals,
      'gender': gender.trim(),
      'curfew': curfew.trim(),
      'rules': rules.trim(),
      if (visitors.trim().isNotEmpty) 'visitors': visitors.trim(),
      'rooms': ?rooms,
      'beds_per_room': ?bedsPerRoom,
    });
  }

  static PgListingDetails decode(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return const PgListingDetails();
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) {
        return const PgListingDetails();
      }
      String read(String key) {
        final value = decoded[key];
        return value is String ? value : '';
      }

      int? count(String key, int max) {
        final value = decoded[key];
        final parsed = value is num
            ? value.toInt()
            : int.tryParse(value is String ? value : '');
        return parsed != null && parsed > 0 && parsed <= max ? parsed : null;
      }

      final gender = read('gender');
      final visitors = read('visitors');
      return PgListingDetails(
        singlePrice: read('single'),
        doublePrice: read('double'),
        triplePrice: read('triple'),
        meals: decoded['meals'] is bool ? decoded['meals'] as bool : null,
        gender: gender == 'boys' || gender == 'girls' || gender == 'coliving'
            ? gender
            : '',
        curfew: read('curfew'),
        rules: read('rules'),
        visitors: _visitorKeys.contains(visitors) ? visitors : '',
        rooms: count('rooms', 500),
        bedsPerRoom: count('beds_per_room', 12),
      );
    } on FormatException {
      return const PgListingDetails();
    }
  }

  PgListingDetails copyWith({
    String? singlePrice,
    String? doublePrice,
    String? triplePrice,
    bool? meals,
    String? gender,
    String? curfew,
    String? rules,
    String? visitors,
    int? rooms,
    int? bedsPerRoom,
  }) {
    return PgListingDetails(
      singlePrice: singlePrice ?? this.singlePrice,
      doublePrice: doublePrice ?? this.doublePrice,
      triplePrice: triplePrice ?? this.triplePrice,
      meals: meals ?? this.meals,
      gender: gender ?? this.gender,
      curfew: curfew ?? this.curfew,
      rules: rules ?? this.rules,
      visitors: visitors ?? this.visitors,
      rooms: rooms ?? this.rooms,
      bedsPerRoom: bedsPerRoom ?? this.bedsPerRoom,
    );
  }
}

const _visitorKeys = {'not_allowed', 'common_area', 'allowed'};

/// Beds, meals, gender, curfew, rules, and amenities for a PG listing.
class PgListingFields extends StatefulWidget {
  const PgListingFields({
    required this.details,
    required this.amenities,
    required this.onChanged,
    required this.onAmenity,
    super.key,
  });

  final PgListingDetails details;
  final List<String> amenities;
  final ValueChanged<PgListingDetails> onChanged;
  final void Function(String key, bool selected) onAmenity;

  @override
  State<PgListingFields> createState() => _PgListingFieldsState();
}

class _PgListingFieldsState extends State<PgListingFields> {
  late final TextEditingController _single;
  late final TextEditingController _double;
  late final TextEditingController _triple;
  late final TextEditingController _curfew;
  late final TextEditingController _rules;
  late bool? _meals;
  late String _gender;
  late String _visitors;
  int? _rooms;
  int? _bedsPerRoom;

  @override
  void initState() {
    super.initState();
    _meals = widget.details.meals;
    _gender = widget.details.gender;
    _visitors = widget.details.visitors;
    _rooms = widget.details.rooms;
    _bedsPerRoom = widget.details.bedsPerRoom;
    _single = TextEditingController(text: widget.details.singlePrice);
    _double = TextEditingController(text: widget.details.doublePrice);
    _triple = TextEditingController(text: widget.details.triplePrice);
    _curfew = TextEditingController(text: widget.details.curfew);
    _rules = TextEditingController(text: widget.details.rules);
  }

  @override
  void didUpdateWidget(PgListingFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    _meals = widget.details.meals;
    _gender = widget.details.gender;
    _visitors = widget.details.visitors;
    _rooms = widget.details.rooms;
    _bedsPerRoom = widget.details.bedsPerRoom;
    _assign(_single, widget.details.singlePrice);
    _assign(_double, widget.details.doublePrice);
    _assign(_triple, widget.details.triplePrice);
    _assign(_curfew, widget.details.curfew);
    _assign(_rules, widget.details.rules);
  }

  void _assign(TextEditingController controller, String value) {
    // The draft keeps trimmed text. Writing it back while the person types
    // ate every space at the end of a word ("Swastik Society" became
    // "SwastikSociety"), so only replace text that really differs.
    if (controller.text == value || controller.text.trim() == value.trim()) {
      return;
    }
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  @override
  void dispose() {
    _single.dispose();
    _double.dispose();
    _triple.dispose();
    _curfew.dispose();
    _rules.dispose();
    super.dispose();
  }

  void _emit(PgListingDetails next) => widget.onChanged(next);

  PgListingDetails _current() {
    return PgListingDetails(
      singlePrice: _single.text,
      doublePrice: _double.text,
      triplePrice: _triple.text,
      meals: _meals,
      gender: _gender,
      curfew: _curfew.text,
      rules: _rules.text,
      visitors: _visitors,
      rooms: _rooms,
      bedsPerRoom: _bedsPerRoom,
    );
  }

  static const _curfews = [
    ('Any time', 'curfew_none', 'No curfew'),
    ('10 PM', 'curfew_10', 'Early'),
    ('11 PM', 'curfew_11', 'Standard'),
    ('Midnight', 'curfew_12', 'Late'),
  ];

  @override
  Widget build(BuildContext context) {
    final curfew = _curfew.text.trim();
    final customCurfew =
        curfew.isNotEmpty && !_curfews.any((item) => item.$1 == curfew);
    return Column(
      key: const Key('pg-listing-fields'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PgAmenityLabel(),
        const HzFormLabel(
          'Inside the flat',
          trailing: 'Tick all that apply',
          small: true,
        ),
        HzPickGrid(
          children: [
            for (final key in inFlatAmenityKeys)
              HzPickTile(
                key: Key('pg-amenity-$key'),
                art: hzAmenityArt(key),
                label: listingAmenityLabel(key),
                selected: widget.amenities.contains(key),
                onTap: () =>
                    widget.onAmenity(key, !widget.amenities.contains(key)),
              ),
          ],
        ),
        const HzFormLabel('Gate closes'),
        HzPickGrid(
          children: [
            for (final item in _curfews)
              HzPickTile(
                key: Key('pg-curfew-${item.$2}'),
                art: item.$2,
                label: item.$1,
                sub: item.$3,
                underline: true,
                selected: curfew == item.$1,
                onTap: () {
                  setState(() => _curfew.text = item.$1);
                  _emit(_current());
                },
              ),
          ],
        ),
        if (customCurfew)
          Text(
            '${homiziText(context, 'Now')}: $curfew',
            key: const Key('pg-curfew'),
            style: const TextStyle(fontSize: 12, color: Hz.muted),
          ),
        const HzFormLabel('Visitors'),
        HzPickGrid(
          columns: 3,
          children: [
            for (final item in const [
              ('not_allowed', 'Not allowed', 'guests_rare'),
              ('common_area', 'Common area only', 'guests_sometimes'),
              ('allowed', 'Allowed', 'guests_often'),
            ])
              HzPickTile(
                key: Key('pg-visitors-${item.$1}'),
                art: item.$3,
                label: item.$2,
                underline: true,
                selected: _visitors == item.$1,
                onTap: () {
                  setState(() => _visitors = item.$1);
                  _emit(_current());
                },
              ),
          ],
        ),
        const HzFormLabel('Size'),
        HzCountStepper(
          key: const Key('pg-rooms'),
          keyPrefix: 'pg-rooms',
          label: 'Rooms',
          value: _rooms,
          max: 500,
          onChanged: (value) {
            setState(() => _rooms = value);
            _emit(_current());
          },
        ),
        HzCountStepper(
          key: const Key('pg-beds-per-room'),
          keyPrefix: 'pg-beds-per-room',
          label: 'Beds per room',
          value: _bedsPerRoom,
          max: 12,
          onChanged: (value) {
            setState(() => _bedsPerRoom = value);
            _emit(_current());
          },
        ),
        const HzFormLabel('Who can stay'),
        HzPickGrid(
          columns: 3,
          children: [
            for (final item in const [
              ('boys', 'Boys', 'live_men'),
              ('girls', 'Girls', 'live_women'),
              ('coliving', 'Co-living', 'live_any'),
            ])
              HzPickTile(
                key: Key('pg-gender-${item.$1}'),
                art: item.$3,
                artSize: 56,
                label: item.$2,
                underline: true,
                selected: _gender == item.$1,
                onTap: () {
                  setState(() => _gender = item.$1);
                  _emit(_current());
                },
              ),
          ],
        ),
        const HzFormLabel('Meals'),
        HzPickGrid(
          columns: 3,
          children: [
            for (final item in const [
              (true, 'pg-meals-yes', 'Meals included', 'meal_three'),
              (false, 'pg-meals-no', 'No meals', 'meal_none'),
            ])
              HzPickTile(
                key: Key(item.$2),
                art: item.$4,
                label: item.$3,
                underline: true,
                selected: _meals == item.$1,
                onTap: () {
                  setState(() => _meals = item.$1);
                  _emit(_current());
                },
              ),
          ],
        ),
        const HzFormLabel('Beds & sharing'),
        _price('pg-single-price', _single, 'Single sharing (₹)'),
        _price('pg-double-price', _double, 'Double sharing (₹)'),
        _price('pg-triple-price', _triple, 'Triple sharing (₹)'),
        const HzFormLabel('House rules'),
        TextField(
          key: const Key('pg-rules'),
          controller: _rules,
          maxLines: 3,
          maxLength: 280,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => _emit(_current()),
          decoration: hzFieldDecoration(
            context,
            hint: 'No loud music after 10. Visitors leave by 9.',
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _price(String key, TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, label),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Hz.ink,
              ),
            ),
          ),
          SizedBox(
            width: 170,
            child: TextField(
              key: Key(key),
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: const [WholeAmountFormatter()],
              onChanged: (_) => _emit(_current()),
              decoration: hzFieldDecoration(
                context,
                hint: 'A bed a month',
                prefix: '₹ ',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PgAmenityLabel extends StatelessWidget {
  const _PgAmenityLabel();

  @override
  Widget build(BuildContext context) {
    return const HzFormLabel('Amenities');
  }
}
