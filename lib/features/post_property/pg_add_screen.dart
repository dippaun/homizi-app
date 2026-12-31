import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/listings/listing_wizard_steps.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/post_property/pg_listing.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_desk.dart';
import 'package:homizi/ui/design/hz_final_pg.dart';
import 'package:homizi/ui/design/hz_final_pgadd.dart';
import 'package:homizi/ui/design/hz_listing_data.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// "Add another PG" on the canvas: one page with the PG's name, area,
/// address, who it is for, sharing prices, meals and what is included.
/// "Add PG" saves the PG through [InventoryGateway.saveListing], the same
/// call the PG listing wizard saves with, so the row lands on the server
/// as a draft. Photos are then added in the wizard's photos step, which
/// publishes it.
class PgAddScreen extends ConsumerStatefulWidget {
  const PgAddScreen({super.key});

  @override
  ConsumerState<PgAddScreen> createState() => _PgAddScreenState();
}

class _PgAddScreenState extends ConsumerState<PgAddScreen> {
  final _name = TextEditingController();
  final _area = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _single = TextEditingController();
  final _double = TextEditingController();
  final _triple = TextEditingController();

  var _gender = '';
  bool? _meals;
  int? _rooms;
  int? _bedsPerRoom;
  final _amenities = <String>{};
  var _busy = false;
  String? _error;
  ListingDraft? _saved;

  static const _genders = [
    ('girls', 'Women', 'live_women', 'Women only'),
    ('boys', 'Men', 'live_men', 'Men only'),
    ('coliving', 'Co-living', 'live_any', 'Co-living'),
  ];

  static const _included = [
    ('wifi', 'Wi‑Fi', 'am_wifi'),
    ('washing_machine', 'Washer', 'am_washing'),
    ('power_backup', 'Power backup', 'am_power'),
    ('security', 'Security', 'am_security'),
    ('ac', 'AC rooms', 'am_ac'),
  ];

  @override
  void initState() {
    super.initState();
    for (final field in [
      _name,
      _area,
      _city,
      _address,
      _single,
      _double,
      _triple,
    ]) {
      field.addListener(_changed);
    }
    unawaited(_prefillCity());
  }

  /// The city saved at sign-up, as the wizard does. Nothing is invented.
  Future<void> _prefillCity() async {
    try {
      final stored = (await ref.read(ownCityProvider.future)).trim();
      if (mounted && stored.isNotEmpty && _city.text.trim().isEmpty) {
        _city.text = stored;
      }
    } on Object {
      // No saved city: the field stays empty.
    }
  }

  void _changed() {
    if (mounted) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    for (final field in [
      _name,
      _area,
      _city,
      _address,
      _single,
      _double,
      _triple,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  PgListingDetails get _details => PgListingDetails(
    singlePrice: _single.text.trim(),
    doublePrice: _double.text.trim(),
    triplePrice: _triple.text.trim(),
    meals: _meals,
    gender: _gender,
    rooms: _rooms,
    bedsPerRoom: _bedsPerRoom,
  );

  ListingDraft _draft() {
    final pgJson = _details.encode();
    final lowest = lowestPgSharingRent(pgJson);
    final locality = _area.text.trim();
    final address = _address.text.trim();
    return ListingDraft(
      title: _name.text.trim(),
      locality: locality,
      city: cityForLocality(locality, _city.text.trim()),
      rentText: lowest == null ? '' : '$lowest',
      propertyType: 'pg',
      listingIntent: 'pg',
      posterKind: posterPg,
      addressLine: address.length <= 160
          ? address
          : address.substring(0, 160).trimRight(),
      amenities: [
        for (final item in _included)
          if (_amenities.contains(item.$1)) item.$1,
      ],
      pgJson: pgJson,
    );
  }

  String? _firstGap() {
    if (_name.text.trim().length < 3) {
      return 'Add the PG name.';
    }
    if (_area.text.trim().isEmpty) {
      return 'Add the area or locality.';
    }
    if (_city.text.trim().isEmpty) {
      return 'Add the city.';
    }
    if (_gender.isEmpty) {
      return 'Choose who the PG is for.';
    }
    if (lowestPgSharingRent(_details.encode()) == null) {
      return 'Add a price for at least one sharing type.';
    }
    if (_meals == null) {
      return 'Choose whether meals are included.';
    }
    final blockers = _draft().persistBlockers();
    return blockers.isEmpty ? null : blockers.first;
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    final gap = _firstGap();
    if (gap != null) {
      setState(() => _error = gap);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(inventoryGatewayProvider)
          .saveListing(_draft());
      if (!mounted) {
        return;
      }
      ref.invalidate(ownerListingsProvider);
      setState(() {
        _busy = false;
        _saved = result.draft;
      });
    } on InventoryFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  void _addPhotos() {
    final id = _saved?.id;
    if (id == null || id.isEmpty) {
      context.pushReplacement('${RoutePaths.postPg}?list=1');
      return;
    }
    context.pushReplacement(
      Uri(
        path: RoutePaths.listingEditor,
        queryParameters: {'id': id, 'pg': '1', 'photos': '1'},
      ).toString(),
    );
  }

  String _previewLine() {
    final parts = <String>[
      if (_area.text.trim().isNotEmpty) _area.text.trim(),
      for (final item in _genders)
        if (item.$1 == _gender) homiziText(context, item.$4),
    ];
    final rooms = _rooms;
    final beds = _bedsPerRoom;
    if (rooms != null) {
      parts.add('$rooms ${homiziText(context, rooms == 1 ? 'room' : 'rooms')}');
    }
    if (rooms != null && beds != null) {
      final total = rooms * beds;
      parts.add('$total ${homiziText(context, total == 1 ? 'bed' : 'beds')}');
    }
    final lowest = lowestPgSharingRent(_details.encode());
    if (lowest != null) {
      parts.add('${homiziText(context, 'From')} ₹$lowest');
    }
    return parts.join(' · ');
  }

  /// "6 rooms and 18 beds are set up. " when the owner gave both.
  String _sizeLine() {
    final rooms = _rooms;
    final beds = _bedsPerRoom;
    if (rooms == null || beds == null) {
      return '';
    }
    return '$rooms ${homiziText(context, rooms == 1 ? 'room' : 'rooms')} '
        '${homiziText(context, 'and')} ${rooms * beds} '
        '${homiziText(context, rooms * beds == 1 ? 'bed' : 'beds')} '
        '${homiziText(context, 'are set up.')} ';
  }

  String _previewFootnote() {
    return [
      if (_meals == true) homiziText(context, 'Meals included'),
      if (_meals == false) homiziText(context, 'No meals'),
      for (final item in _included)
        if (_amenities.contains(item.$1)) homiziText(context, item.$2),
    ].join(' · ');
  }

  Widget _field(
    String key,
    TextEditingController controller,
    String hint, {
    TextInputType? keyboard,
    int maxLines = 1,
  }) {
    return TextField(
      key: Key(key),
      controller: controller,
      keyboardType: keyboard,
      maxLines: maxLines,
      textCapitalization: TextCapitalization.words,
      decoration: hzFieldDecoration(context, hint: hint),
    );
  }

  Widget _price(String key, TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, label),
              style: Hz.display.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(
            width: 150,
            child: TextField(
              key: Key(key),
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: const [WholeAmountFormatter()],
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

  Widget _section(String label, Widget child, {double top = 16}) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, top, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [HzPgLabel(label), child],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return Scaffold(
      key: const Key('pg-add-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: saved != null ? _done(saved) : _form(),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          HzBackButton(onPressed: () => HomiziBackButton.leave(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${homiziText(context, 'Add another')} ',
                        style: Hz.display.copyWith(fontSize: 21),
                      ),
                      TextSpan(
                        text: homiziText(context, 'PG'),
                        style: Hz.serif.copyWith(fontSize: 21),
                      ),
                    ],
                  ),
                ),
                Text(
                  homiziText(context, 'Run all your PGs from one place'),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _form() {
    final name = _name.text.trim();
    return Stack(
      children: [
        ListView(
          key: const Key('pg-add-list'),
          padding: const EdgeInsets.only(bottom: 130),
          children: [
            _header(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: HzPgPreview(
                title: name.isEmpty ? homiziText(context, 'Your new PG') : name,
                line: _previewLine(),
                footnote: _previewFootnote(),
              ),
            ),
            _section('Name', _field('pg-add-name', _name, 'PG name')),
            _section('Area', _field('pg-add-area', _area, 'Area or locality')),
            _section('City', _field('pg-add-city', _city, 'City')),
            _section(
              'Address',
              _field(
                'pg-add-address',
                _address,
                'Building, street and landmark',
                keyboard: TextInputType.streetAddress,
                maxLines: 2,
              ),
            ),
            _section(
              'Who is it for',
              Row(
                children: [
                  for (final item in _genders) ...[
                    if (item != _genders.first) const SizedBox(width: 8),
                    Expanded(
                      child: HzArtTile(
                        key: Key('pg-add-gender-${item.$1}'),
                        art: item.$3,
                        label: item.$2,
                        selected: _gender == item.$1,
                        onTap: () => setState(() {
                          _gender = item.$1;
                          _error = null;
                        }),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _section(
              'Size',
              Container(
                key: const Key('pg-add-size'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: Hz.card(),
                child: Column(
                  children: [
                    HzCountStepper(
                      keyPrefix: 'pg-add-rooms',
                      label: 'Rooms',
                      value: _rooms,
                      max: 500,
                      onChanged: (value) => setState(() => _rooms = value),
                    ),
                    HzCountStepper(
                      keyPrefix: 'pg-add-beds',
                      label: 'Beds per room',
                      value: _bedsPerRoom,
                      max: 12,
                      start: 2,
                      onChanged: (value) =>
                          setState(() => _bedsPerRoom = value),
                    ),
                  ],
                ),
              ),
            ),
            _section(
              'Sharing and price',
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: Hz.card(),
                child: Column(
                  children: [
                    _price('pg-add-single', _single, 'Single sharing'),
                    _price('pg-add-double', _double, 'Double sharing'),
                    _price('pg-add-triple', _triple, 'Triple sharing'),
                  ],
                ),
              ),
            ),
            _section(
              'Meals',
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in const [
                    (true, 'pg-add-meals-yes', 'Meals included', 'meal_three'),
                    (false, 'pg-add-meals-no', 'No meals', 'meal_none'),
                  ])
                    HzArtChip(
                      key: Key(item.$2),
                      art: item.$4,
                      label: item.$3,
                      filled: true,
                      selected: _meals == item.$1,
                      onTap: () => setState(() {
                        _meals = item.$1;
                        _error = null;
                      }),
                    ),
                ],
              ),
            ),
            _section(
              'Included',
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in _included)
                    HzArtChip(
                      key: Key('pg-add-amenity-${item.$1}'),
                      art: item.$3,
                      label: item.$2,
                      filled: true,
                      selected: _amenities.contains(item.$1),
                      onTap: () => setState(() {
                        if (!_amenities.remove(item.$1)) {
                          _amenities.add(item.$1);
                        }
                      }),
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Text(
                  homiziText(context, _error!),
                  key: const Key('pg-add-error'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB3330F),
                  ),
                ),
              ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00FFFFFF), Colors.white],
                stops: [0, 0.28],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
              child: Opacity(
                opacity: _busy ? 0.6 : 1,
                child: PgCtaButton(
                  buttonKey: const Key('pg-add-submit'),
                  label: _busy ? 'Saving…' : 'Create',
                  onPressed: () => unawaited(_submit()),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _done(ListingDraft saved) {
    final title = saved.title.trim().isNotEmpty
        ? saved.title.trim()
        : _name.text.trim();
    final area = saved.locality.trim().isNotEmpty
        ? saved.locality.trim()
        : _area.text.trim();
    return DecoratedBox(
      key: const Key('pg-add-done'),
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.24),
          radius: 0.9,
          colors: [Color(0xFFFFEBDD), Colors.white],
          stops: [0, 0.7],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const HzArt('role_pg', size: 190),
              const SizedBox(height: 18),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$title ${homiziText(context, 'is')} ',
                      style: Hz.display.copyWith(fontSize: 26),
                    ),
                    TextSpan(
                      text: homiziText(context, 'ready'),
                      style: Hz.serif.copyWith(fontSize: 26),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: Text(
                  '${_sizeLine()}${homiziText(context, 'Saved as a draft in')} $area. '
                  '${homiziText(context, 'Add photos so seekers can find it.')}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Hz.muted),
                ),
              ),
              const SizedBox(height: 26),
              HzCta(
                buttonKey: const Key('pg-add-photos'),
                label: 'Add photos',
                onPressed: _addPhotos,
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton(
                  key: const Key('pg-add-back'),
                  onPressed: () => HomiziBackButton.leave(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Hz.ink,
                    side: const BorderSide(
                      color: Color(0xFFE2DCD6),
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: Hz.display.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(homiziText(context, 'Back to my PGs')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
