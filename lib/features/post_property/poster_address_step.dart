import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/homizi_map_view.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch8.dart';
import 'package:homizi/ui/design/hz_desk.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// First page of a PG, broker, or room-sharer listing.
///
/// Building, flat, street, locality, and city come from Google Places.
/// The map pin follows the chosen place. A PG also picks rooms available.
class PosterAddressStep extends ConsumerStatefulWidget {
  const PosterAddressStep({
    required this.draft,
    required this.onChanged,
    this.rooms = false,
    super.key,
  });

  final ListingDraft draft;
  final ValueChanged<ListingDraft> onChanged;

  /// PG owners count beds that are free, with a sharing type.
  final bool rooms;

  @override
  ConsumerState<PosterAddressStep> createState() => _PosterAddressStepState();
}

class _PosterAddressStepState extends ConsumerState<PosterAddressStep> {
  late final TextEditingController _building;
  late final TextEditingController _flat;
  late final TextEditingController _street;
  late final TextEditingController _locality;
  late final TextEditingController _city;
  late final TextEditingController _pin;

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    _building = TextEditingController(text: draft.buildingName);
    _flat = TextEditingController(text: draft.flatNo);
    _street = TextEditingController(text: draft.addressLine);
    _locality = TextEditingController(text: draft.locality);
    _city = TextEditingController(text: draft.city);
    _pin = TextEditingController(text: draft.pincode);
    // A new PG has not said how many rooms are free. The draft's built-in
    // count of 1 is not an answer, so the tiles start empty and the page
    // asks for it.
    if (widget.rooms && draft.id == null && draft.occupancy == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.draft.id == null) {
          _emit(rooms: 0);
        }
      });
    }
  }

  @override
  void didUpdateWidget(PosterAddressStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    _assign(_flat, widget.draft.flatNo);
    if (oldWidget.draft.buildingName != widget.draft.buildingName &&
        (_building.text == oldWidget.draft.buildingName ||
            _building.text.isEmpty)) {
      _assign(_building, widget.draft.buildingName);
    }
    _assign(_street, widget.draft.addressLine);
    _assign(_locality, widget.draft.locality);
    _assign(_city, widget.draft.city);
    _assign(_pin, widget.draft.pincode);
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
    _building.dispose();
    _flat.dispose();
    _street.dispose();
    _city.dispose();
    _locality.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _emit({
    String? building,
    String? flat,
    String? street,
    String? locality,
    String? city,
    String? pin,
    double? latitude,
    double? longitude,
    bool clearPoint = false,
    int? rooms,
    String? sharing,
  }) {
    final streetLine = street ?? _street.text;
    final cappedStreet = streetLine.trim().length <= 160
        ? streetLine.trim()
        : streetLine.trim().substring(0, 160).trimRight();
    widget.onChanged(
      widget.draft.copyWith(
        buildingName: shortBuildingName(building ?? _building.text),
        flatNo: flat ?? _flat.text,
        addressLine: cappedStreet,
        locality: locality ?? _locality.text,
        city: city ?? _city.text,
        pincode: pin ?? _pin.text,
        latitude: latitude,
        longitude: longitude,
        clearPoint: clearPoint,
        occupancy: rooms ?? widget.draft.occupancy,
        rentableArea: sharing ?? widget.draft.rentableArea,
      ),
    );
  }

  void _place(PlaceSuggestion place) {
    final formatted = (place.address ?? '').trim();
    final label = place.label.trim();
    final city = (place.city ?? '').trim();
    final locality = (place.locality ?? '').trim();
    final route = formatted.isNotEmpty ? formatted : label;
    final pin = (place.postalCode ?? '').trim().isNotEmpty
        ? place.postalCode!.trim()
        : (RegExp(r'\b\d{6}\b').firstMatch(route)?.group(0) ?? '');
    _building.text = shortBuildingName(label.isEmpty ? route : label);
    if (route.isNotEmpty) {
      _street.text = route.length <= 160
          ? route
          : route.substring(0, 160).trimRight();
    }
    if (locality.isNotEmpty) {
      _locality.text = locality;
    }
    if (city.isNotEmpty) {
      _city.text = city;
    }
    if (pin.isNotEmpty) {
      _pin.text = pin;
    }
    _emit(
      latitude: place.latitude,
      longitude: place.longitude,
      clearPoint: place.latitude == null || place.longitude == null,
    );
  }

  /// A street picked from suggestions fills the pincode (and an empty
  /// locality or city). The pin on the map moves only when none is set yet.
  void _streetPicked(PlaceSuggestion place, ListingDraft draft) {
    final formatted = (place.address ?? '').trim();
    final route = formatted.isNotEmpty ? formatted : place.label.trim();
    final pin = (place.postalCode ?? '').trim().isNotEmpty
        ? place.postalCode!.trim()
        : (RegExp(r'\b\d{6}\b').firstMatch(route)?.group(0) ?? '');
    if (route.isNotEmpty) {
      _street.text = route.length <= 160
          ? route
          : route.substring(0, 160).trimRight();
    }
    final locality = (place.locality ?? '').trim();
    final city = (place.city ?? '').trim();
    if (_locality.text.trim().isEmpty && locality.isNotEmpty) {
      _locality.text = locality;
    }
    if (_city.text.trim().isEmpty && city.isNotEmpty) {
      _city.text = city;
    }
    if (pin.isNotEmpty) {
      _pin.text = pin;
    }
    final unpinned = draft.latitude == null || draft.longitude == null;
    _emit(
      latitude: unpinned ? place.latitude : draft.latitude,
      longitude: unpinned ? place.longitude : draft.longitude,
    );
  }

  String? _searchCity(ListingDraft draft) {
    final city = draft.city.trim().isNotEmpty
        ? draft.city.trim()
        : (ref.watch(ownCityProvider).asData?.value ?? '').trim();
    return city.isEmpty ? null : city;
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final draft = widget.draft;
    final bias = draft.latitude != null && draft.longitude != null
        ? GeoFix(latitude: draft.latitude!, longitude: draft.longitude!)
        : cityCentreFor(_searchCity(draft) ?? '');
    return Column(
      key: const Key('poster-address-step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: homiziText(
                            context,
                            widget.rooms ? 'Where is your ' : 'Where is this ',
                          ),
                        ),
                        TextSpan(
                          text: homiziText(
                            context,
                            widget.rooms ? 'PG?' : 'home?',
                          ),
                          style: Hz.serif.copyWith(fontSize: 25),
                        ),
                      ],
                    ),
                    style: Hz.display.copyWith(fontSize: 24),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    homiziText(
                      context,
                      'Pick the building from Places. Street, locality, city, and pincode fill in from that place. You can edit them.',
                    ),
                    style: const TextStyle(
                      color: Hz.muted,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            HzArt(widget.rooms ? 'home_pg' : 'role_home', size: 72),
          ],
        ),
        const SizedBox(height: 18),
        const HzGroupLabel('Name'),
        PlaceAutocompleteField(
          fieldKey: const Key('poster-building'),
          controller: _building,
          labelText: homiziText(context, 'Building / PG name'),
          hintText: homiziText(context, 'Narayan Exotica'),
          textCapitalization: TextCapitalization.words,
          includedPrimaryTypes: const ['establishment'],
          commitLabel: false,
          biasPoint: bias,
          // Same city only: the listing's city, else the poster's own city.
          restrictToCity: _searchCity(draft),
          prefixIcon: const Icon(Icons.apartment, color: Hz.orange),
          onSelected: (place) => _place(place),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: HomiziMapView(
            mapsEnabled: config.mapsEnabled,
            apiKey: config.mapsApiKey,
            latitude: draft.latitude,
            longitude: draft.longitude,
            pinned: draft.latitude != null && draft.longitude != null,
            label: _locality.text.trim().isEmpty
                ? 'Your home'
                : _locality.text.trim(),
          ),
        ),
        const SizedBox(height: 18),
        const HzGroupLabel('Area'),
        PlaceAutocompleteField(
          fieldKey: const Key('poster-street'),
          controller: _street,
          labelText: homiziText(context, 'Street'),
          textCapitalization: TextCapitalization.sentences,
          allowTyped: true,
          biasPoint: bias,
          restrictToCity: _searchCity(draft),
          prefixIcon: const Icon(Icons.signpost_outlined),
          onChanged: (value) => _emit(street: value),
          onSelected: (place) => _streetPicked(place, draft),
        ),
        const SizedBox(height: 12),
        CityLocalityField(
          cityKey: const Key('poster-city'),
          localityKey: const Key('poster-locality'),
          addKey: const Key('poster-add-locality'),
          maxLocalities: 1,
          city: _city.text,
          localities: [
            if (_locality.text.trim().isNotEmpty)
              PickedPlace(label: _locality.text.trim()),
          ],
          onChanged: (selection) {
            final place = selection.localities.isEmpty
                ? ''
                : selection.localities.first.label;
            _city.text = selection.city;
            _locality.text = place;
            _emit(city: selection.city, locality: place);
          },
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: HzField(
                fieldKey: const Key('poster-pincode'),
                label: 'Pincode',
                controller: _pin,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onChanged: (value) => _emit(pin: value),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: HzField(
                fieldKey: const Key('poster-flat'),
                label: 'House / flat no. (optional)',
                hint: 'B-1204',
                controller: _flat,
                textCapitalization: TextCapitalization.characters,
                onChanged: (value) => _emit(flat: value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const HzNote(
          'Private: never shown on your public listing or profile',
          art: 'scene_verified',
          key: Key('poster-flat-private'),
        ),
        if (widget.rooms) ...[
          const SizedBox(height: 18),
          const HzGroupLabel('Size'),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: hzBox(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HzStepper(
                  keyPrefix: 'poster-rooms',
                  label: 'Rooms available',
                  value: draft.occupancy,
                  max: 50,
                  onChanged: (count) => _emit(rooms: count),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(
                    context,
                    'How many rooms or beds are free, and how they are shared.',
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: Hz.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const HzGroupLabel('Sharing'),
          HzPickGrid(
            columns: 3,
            children: [
              for (final option in const [
                ('single', 'Single', 'share_single'),
                ('double', 'Double', 'share_double'),
                ('triple', 'Triple', 'share_triple'),
              ])
                HzPickTile(
                  key: Key('poster-sharing-${option.$1}'),
                  art: option.$3,
                  label: option.$2,
                  artSize: 54,
                  selected: draft.rentableArea == option.$1,
                  onTap: () => _emit(sharing: option.$1),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// What the address page still needs before the rest of the listing.
String? posterAddressGap(ListingDraft draft, {required bool rooms}) {
  if (draft.addressLine.trim().length < 3 && draft.locality.trim().length < 2) {
    return 'Pick the home from Places.';
  }
  if (draft.city.trim().length < 2 && draft.locality.trim().length < 2) {
    return 'Pick the home on the map.';
  }
  if (rooms && draft.occupancy < 1) {
    return 'Choose how many rooms are available.';
  }
  if (rooms &&
      draft.rentableArea != 'single' &&
      draft.rentableArea != 'double' &&
      draft.rentableArea != 'triple') {
    return 'Choose the sharing type for the rooms available.';
  }
  return null;
}
