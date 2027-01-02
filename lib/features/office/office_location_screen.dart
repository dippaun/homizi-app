import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/location.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/office/commute_reask.dart';
import 'package:homizi/features/office/office_location.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch4.dart';
import 'package:homizi/ui/design/hz_batch7.dart';
import 'package:homizi/ui/design/hz_batch8.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// First page after someone picks Tenant. `/office`.
class OfficeLocationScreen extends ConsumerStatefulWidget {
  const OfficeLocationScreen({super.key});

  @override
  ConsumerState<OfficeLocationScreen> createState() =>
      _OfficeLocationScreenState();
}

class _OfficeLocationScreenState extends ConsumerState<OfficeLocationScreen> {
  final _search = TextEditingController();
  final _nearby = TextEditingController();
  PlaceSuggestion? _place;
  TransportMode _mode = TransportMode.car;
  int _minutes = 30;
  var _status = ViewStatus.loading;
  var _saving = false;
  String? _editingId;
  var _hasSaved = false;
  var _searching = false;
  String? _error;
  String? _locationNote;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(maybeAskCommuteAgain(context, ref));
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _nearby.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final repository = ref.read(officeRepositoryProvider);
      await repository.load();
      if (!mounted) {
        return;
      }
      final saved = repository.primary;
      if (saved != null) {
        _applySaved(saved);
      }
      setState(() {
        _status = ViewStatus.ready;
        _error = null;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() => _status = ViewStatus.error);
    }
  }

  void _applySaved(OfficeLocation office) {
    _editingId = office.id;
    _hasSaved = true;
    _search.text = office.label;
    _place = PlaceSuggestion(
      label: office.label,
      placeId: office.placeId,
      latitude: office.latitude,
      longitude: office.longitude,
    );
    _mode = office.transport;
    _minutes = office.maxCommuteMinutes;
    _nearby.text = office.nearbyNotes.join(', ');
  }

  void _onQuery(String value) {
    setState(() {
      _place = PlaceSuggestion(label: value.trim(), manual: true);
      _error = null;
    });
  }

  void _choose(PlaceSuggestion place) {
    setState(() {
      _place = place;
      _error = null;
    });
  }

  /// One location request. The office is named from the reverse-geocoded
  /// address and keeps the device coordinates.
  Future<void> _useMyLocation() async {
    setState(() {
      _searching = true;
      _locationNote = null;
      _error = null;
    });
    try {
      final service = ref.read(locationServiceProvider);
      final fix = await service.currentPosition();
      if (!mounted) {
        return;
      }
      if (fix == null) {
        setState(() {
          _locationNote =
              'Location permission was denied or is unavailable. Type the address instead.';
        });
        return;
      }
      final results = await Future.wait<Object?>([
        service.reverseGeocode(fix),
        service.nearbyPlaces(fix),
      ]);
      if (!mounted) {
        return;
      }
      final place = results[0] as PlaceSuggestion?;
      final nearby = results[1]! as NearbyResult;
      final address = (place?.address ?? '').trim();
      final label = address.isNotEmpty
          ? address
          : [
              if ((place?.locality ?? '').isNotEmpty) place!.locality!,
              if ((place?.city ?? '').isNotEmpty) place!.city!,
            ].join(', ');
      final finalLabel = label.isEmpty ? 'Current location' : label;
      _search.value = TextEditingValue(
        text: finalLabel,
        selection: TextSelection.collapsed(offset: finalLabel.length),
      );
      final landmarks = [
        for (final hit in nearby.places)
          if (officeLandmarkTypes.contains(hit.category)) hit.name,
      ];
      if (landmarks.isNotEmpty) {
        _nearby.text = landmarks.join(', ');
      }
      setState(() {
        _place = PlaceSuggestion(
          label: finalLabel,
          latitude: fix.latitude,
          longitude: fix.longitude,
          locality: place?.locality,
          city: place?.city,
          address: place?.address,
        );
        if (label.isEmpty && service.mapsEnabled) {
          _locationNote =
              'Location found, but maps did not name the address. You can type it.';
        }
      });
    } finally {
      if (mounted) {
        setState(() => _searching = false);
      }
    }
  }

  Future<void> _save() async {
    final label = (_place?.label ?? _search.text).trim();
    if (label.length < 2) {
      setState(() => _error = 'Enter your office, company, or area.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final notes = [
      for (final part in _nearby.text.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    var latitude = _place?.latitude;
    var longitude = _place?.longitude;
    if (latitude == null || longitude == null) {
      final savedCity = ref.read(personalizationProvider).city.trim().isEmpty
          ? ref.read(profileCreateStoreProvider).draft.city
          : ref.read(personalizationProvider).city;
      final centre = cityCentreFor(savedCity);
      if (centre != null) {
        latitude = centre.latitude;
        longitude = centre.longitude;
        notes.insert(0, 'Approximate: city centre');
      }
    }
    final office = OfficeLocation(
      id: _editingId ?? newOfficeId(),
      label: label,
      placeId: _place?.placeId,
      latitude: latitude,
      longitude: longitude,
      transport: _mode,
      maxCommuteMinutes: _minutes,
      primary: true,
      nearbyNotes: notes,
    );
    final saved = await ref.read(officeRepositoryProvider).save(office);
    ref.read(officeRevisionProvider.notifier).bump();
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    await context.push(
      Uri(
        path: RoutePaths.officeSaved,
        queryParameters: {
          'label': office.label,
          'mode': office.transport.label,
          'minutes': '${office.maxCommuteMinutes}',
          'remote': saved.remote ? '1' : '0',
          'maps': ref.read(locationServiceProvider).mapsEnabled ? '1' : '0',
        },
      ).toString(),
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    reloadWhenUserChanges(ref, () => unawaited(_load()));
    final maps = ref.watch(locationServiceProvider);
    final offices = ref.watch(officeRepositoryProvider).offices;
    final ready = _status == ViewStatus.ready;
    return HzPage(
      scaffoldKey: const Key('office-location-screen'),
      plain: 'Where do you',
      italic: 'work or study?',
      subtitle: _hasSaved
          ? 'Your saved office is filled in'
          : 'Shorter commute, happier life',
      onBack: () => HomiziBackButton.leave(context),
      bottom: ready
          ? HzMainButton(
              buttonKey: const Key('office-save'),
              label: _saving ? 'Saving…' : 'Save office',
              busy: _saving,
              onPressed: _saving ? null : () => unawaited(_save()),
            )
          : null,
      body: _status == ViewStatus.loading
          ? const LoadingState(message: 'Loading your offices')
          : _status == ViewStatus.error
          ? ErrorState(
              title: 'Offices',
              message: 'Offices could not be loaded.',
              onRetry: _load,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
              children: [
                Row(
                  children: [
                    const HzArt('work_office', size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        homiziText(
                          context,
                          _hasSaved
                              ? 'Change a field only if it is wrong. Save one or more offices.'
                              : 'Homes show the commute to the office or college you save here.',
                        ),
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: Hz.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PlaceAutocompleteField(
                  fieldKey: const Key('office-search'),
                  controller: _search,
                  labelText: homiziText(context, 'Office or college address'),
                  stackedLabel: true,
                  hintText: 'Office, company or area',
                  prefixIcon: const Icon(
                    Icons.location_on_outlined,
                    color: Hz.orange,
                  ),
                  busy: _searching,
                  selected: _place,
                  manualOption: true,
                  manualSubtitle: maps.mapsEnabled
                      ? 'No place match. This address is saved as typed.'
                      : 'Saved as typed. Distance unavailable until a maps key is set.',
                  onChanged: _onQuery,
                  onSelected: _choose,
                ),
                const SizedBox(height: 10),
                HzOutlineButton(
                  buttonKey: const Key('office-use-location'),
                  icon: Icons.my_location_rounded,
                  label: _searching ? 'Finding you…' : 'Use my location',
                  onPressed: _searching
                      ? null
                      : () => unawaited(_useMyLocation()),
                ),
                if (_locationNote != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    homiziText(context, _locationNote!),
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: Hz.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: HomiziMapView(
                    mapsEnabled: maps.mapsEnabled,
                    apiKey: ref.watch(appConfigProvider).mapsApiKey,
                    latitude: _place?.latitude,
                    longitude: _place?.longitude,
                    label: (_place?.label ?? '').trim().isEmpty
                        ? 'My Office'
                        : _place!.label,
                  ),
                ),
                const SizedBox(height: 22),
                HzArtChoices(
                  title: 'How do you usually travel?',
                  options: [
                    for (final mode in TransportMode.values)
                      HzArtOption(
                        key: Key('office-mode-${mode.wire}'),
                        asset: 'assets/images/choice/${_modeArt(mode)}.webp',
                        label: mode.label,
                        selected: _mode == mode,
                        onTap: () => setState(() => _mode = mode),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  homiziText(context, "Longest trip you're happy with"),
                  style: Hz.display.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final minutes in commuteMinuteChoices)
                      HzChip(
                        chipKey: Key('office-minutes-$minutes'),
                        label: '$minutes min',
                        selected: _minutes == minutes,
                        onTap: () => setState(() => _minutes = minutes),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                HzField(
                  fieldKey: const Key('office-nearby'),
                  controller: _nearby,
                  label: maps.mapsEnabled
                      ? 'Nearby places'
                      : 'Nearby places (type them)',
                  hint: 'Metro, market, park',
                ),
                if (!maps.mapsEnabled)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      distanceUnavailableLabel,
                      key: Key('office-distance-unavailable'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Hz.muted,
                      ),
                    ),
                  ),
                const HzSectionLabel('Saved offices'),
                if (offices.isEmpty)
                  const HzEmptyLine(
                    'No office saved yet.',
                    art: 'work_office',
                    key: Key('office-empty'),
                  )
                else
                  HzCardList(
                    children: [
                      for (final office in offices)
                        HzRow(
                          art: office.primary ? 'work_office' : 'work_hybrid',
                          title: office.label,
                          subtitle:
                              '${office.transport.label} · ${office.maxCommuteMinutes} min',
                          trailing: IconButton(
                            tooltip: homiziText(context, 'Remove office'),
                            onPressed: () async {
                              await ref
                                  .read(officeRepositoryProvider)
                                  .remove(office.id);
                              if (mounted) {
                                setState(() {});
                              }
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Hz.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    homiziText(context, _error!),
                    key: const Key('office-error'),
                    style: const TextStyle(fontSize: 13, color: Hz.danger),
                  ),
                ],
              ],
            ),
    );
  }
}

String _modeArt(TransportMode mode) => switch (mode) {
  TransportMode.car => 'park_car',
  TransportMode.twoWheeler => 'park_bike',
  TransportMode.publicTransport => 'hero_glass_city',
  TransportMode.walk => 'step_areas',
};

/// Nearby hits worth naming next to an office: transit, malls, hospitals,
/// groceries. Gyms, cinemas, and the airport stay off this list.
const officeLandmarkTypes = <String>{
  'subway_station',
  'train_station',
  'bus_station',
  'hospital',
  'shopping_mall',
  'supermarket',
};

/// The office is saved: the canvas confirmation (a picture with a tick,
/// the place, the trip and the next step).
class OfficeSavedScreen extends StatelessWidget {
  const OfficeSavedScreen({
    required this.label,
    required this.mode,
    required this.minutes,
    required this.remote,
    required this.mapsEnabled,
    super.key,
  });

  final String label;
  final String mode;
  final String minutes;
  final bool remote;
  final bool mapsEnabled;

  @override
  Widget build(BuildContext context) {
    final where = remote
        ? 'Saved on your profile.'
        : 'Saved on this device. It syncs to your profile when the office table is applied.';
    return HzPage(
      scaffoldKey: const Key('office-saved-screen'),
      plain: 'Office',
      italic: 'saved',
      onBack: () => HomiziBackButton.leave(context),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          HzMainButton(
            buttonKey: const Key('office-continue'),
            label: 'See homes near it',
            onPressed: () => context.go(RoutePaths.explore),
          ),
          const SizedBox(height: 8),
          HzOutlineButton(
            buttonKey: const Key('office-add-another'),
            label: 'Add another office',
            onPressed: () => context.pop(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          const HzBadgeArt(art: 'work_office', size: 140),
          const SizedBox(height: 22),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Hz.display.copyWith(fontSize: 22, height: 1.25),
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(context, '$mode · $minutes min one way'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: Hz.ink,
            ),
          ),
          const SizedBox(height: 18),
          HzBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, where),
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: Hz.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  homiziText(
                    context,
                    mapsEnabled
                        ? 'Commute is shown after search, from Google Routes.'
                        : distanceUnavailableLabel,
                  ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: Hz.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
