import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/roles/role_flow.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch4.dart';
import 'package:homizi/ui/design/hz_batch7.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Short seeker preferences. Role, language, and appearance live elsewhere.
class PersonalizeScreen extends ConsumerStatefulWidget {
  const PersonalizeScreen({super.key});

  @override
  ConsumerState<PersonalizeScreen> createState() => _PersonalizeScreenState();
}

class _PersonalizeScreenState extends ConsumerState<PersonalizeScreen> {
  final _city = TextEditingController();
  var _locating = false;
  var _accepted = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    final city = ref.read(personalizationProvider).city;
    if (city.isNotEmpty) {
      _city.text = city;
      _accepted = city;
    }
  }

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    var message = 'Location permission was not granted. Type your city.';
    try {
      final service = ref.read(locationServiceProvider);
      final fix = await service.currentPosition();
      if (!mounted) {
        return;
      }
      if (fix != null && !service.mapsEnabled) {
        message =
            'Location permission was granted. HOMIZI has no maps key, so it cannot name the city. Type it below. The coordinates were not saved.';
      } else if (fix != null) {
        final place = await service.reverseGeocode(fix);
        if (!mounted) {
          return;
        }
        final name = (place?.city ?? '').trim();
        if (name.isNotEmpty) {
          _acceptCity(name);
          message = 'Location set from maps. You can edit the city.';
        } else {
          message =
              'Location was shared, but maps did not name the city. Type it below. The coordinates were not saved.';
        }
      }
    } on Object {
      message = 'Location could not be read. Type your city.';
    } finally {
      if (mounted) {
        ref.read(personalizationProvider.notifier).setLocationNote(message);
        setState(() => _locating = false);
      }
    }
  }

  void _acceptCity(String name) {
    final city = name.trim();
    if (city.length < 2) {
      return;
    }
    _accepted = city;
    if (_city.text != city) {
      _city.value = TextEditingValue(
        text: city,
        selection: TextSelection.collapsed(offset: city.length),
      );
    }
    ref.read(personalizationProvider.notifier).setCity(city);
    setState(() => _error = null);
  }

  String? _knownCity(String typed) {
    final needle = typed.trim().toLowerCase();
    for (final city in personalCities) {
      if (city.toLowerCase() == needle) {
        return city;
      }
    }
    return null;
  }

  void _onCityTyped(String value) {
    final known = _knownCity(value);
    if (known != null) {
      _accepted = known;
      ref.read(personalizationProvider.notifier).setCity(known);
      setState(() => _error = null);
      return;
    }
    if (value.trim() != _accepted) {
      _accepted = '';
      ref.read(personalizationProvider.notifier).setCity('');
    }
  }

  void _save() {
    final notifier = ref.read(personalizationProvider.notifier);
    final known = _knownCity(_city.text);
    if (known != null) {
      _accepted = known;
      notifier.setCity(known);
    }
    if (_accepted.trim().length < 2 ||
        ref.read(personalizationProvider).city.trim().length < 2) {
      setState(() => _error = 'Choose a city from the suggestions.');
      return;
    }
    if (ref.read(personalizationProvider).roleWire != 'tenant') {
      notifier.setRole('tenant');
    }
    setState(() => _error = null);
    unawaited(notifier.save());
    unawaited(context.push(readyLocation('tenant')));
  }

  Widget _question(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
      child: Text(
        homiziText(context, title),
        style: Hz.display.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _errorLine(String text, Key key) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        homiziText(context, text),
        key: key,
        style: const TextStyle(color: Hz.danger, fontSize: 13),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(personalizationProvider);
    final notifier = ref.read(personalizationProvider.notifier);
    return HzPage(
      scaffoldKey: const Key('personalize-screen'),
      plain: 'Almost',
      italic: 'done',
      subtitle: 'You can change these anytime in Settings.',
      onBack: () => HomiziBackButton.leave(context),
      bottom: HzCta(
        buttonKey: const Key('personalize-save'),
        label: 'Continue',
        onPressed: _save,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (_accepted.isNotEmpty)
            HzCardList(
              children: [
                HzRow(
                  art: 'step_areas',
                  title: _accepted,
                  subtitle: 'City from sign-up',
                  trailing: const Icon(
                    Icons.verified_rounded,
                    size: 20,
                    color: Color(0xFF1E6B3A),
                  ),
                ),
              ],
            )
          else ...[
            _question('Preferred city'),
            PlaceAutocompleteField(
              controller: _city,
              fieldKey: const Key('personalize-city'),
              hintText: homiziText(context, 'Search a city'),
              labelText: homiziText(context, 'City'),
              stackedLabel: true,
              prefixIcon: const Icon(Icons.search_rounded),
              includedPrimaryTypes: const ['locality'],
              nearbyLocalities: catalogCitySuggestions(),
              helperText: homiziText(
                context,
                'Choose a city from the suggestions.',
              ),
              onChanged: _onCityTyped,
              onSelected: (place) {
                final name = pickedCityName(place);
                if (name.isEmpty) {
                  return;
                }
                _acceptCity(name);
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final city in personalCities)
                  HzChip(
                    chipKey: Key('personalize-city-$city'),
                    label: city,
                    selected: _accepted == city,
                    onTap: () => _acceptCity(city),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            HzOutlineButton(
              buttonKey: const Key('personalize-locate'),
              icon: Icons.my_location_rounded,
              label: _locating ? 'Finding you…' : 'Use my location',
              onPressed: _locating ? null : () => unawaited(_locate()),
            ),
            if (prefs.locationNote.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                key: const Key('personalize-location-note'),
                homiziText(context, prefs.locationNote),
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: Hz.muted,
                ),
              ),
            ],
          ],
          _question('Language'),
          Wrap(
            spacing: 8,
            children: [
              HzChip(
                chipKey: const Key('personalize-language-en'),
                label: 'English',
                selected: prefs.language != 'hi',
                onTap: () => notifier.setLanguage('en'),
              ),
              HzChip(
                chipKey: const Key('personalize-language-hi'),
                label: 'हिन्दी',
                selected: prefs.language == 'hi',
                onTap: () => notifier.setLanguage('hi'),
              ),
            ],
          ),
          const SizedBox(height: 22),
          HzArtChoices(
            title: 'What are you looking for?',
            options: [
              for (final entry in tenantLookingFor.entries)
                HzArtOption(
                  key: Key('personalize-looking-${entry.key}'),
                  asset: _choice(_lookingArt(entry.key)),
                  label: entry.value,
                  selected: prefs.lookingFor == entry.key,
                  onTap: () => notifier.setLookingFor(entry.key),
                ),
            ],
          ),
          _question('Indicative budget'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final band in personalBudgets)
                HzChip(
                  chipKey: Key('personalize-budget-${band.id}'),
                  label: band.label,
                  selected:
                      prefs.budgetMin == band.min &&
                      prefs.budgetMax == band.max,
                  onTap: () => notifier.setBudget(band.min, band.max),
                ),
            ],
          ),
          _question('When do you move?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in personalMoveIns.entries)
                HzChip(
                  chipKey: Key('personalize-move-${entry.key}'),
                  label: entry.value,
                  selected: prefs.moveIn == entry.key,
                  onTap: () => notifier.setMoveIn(entry.key),
                ),
            ],
          ),
          const SizedBox(height: 22),
          HzArtChoices(
            title: 'Optional preferences',
            options: [
              for (final entry in personalPreferenceChoices.entries)
                HzArtOption(
                  key: Key('personalize-pref-${entry.key}'),
                  asset: _choice(_preferenceArt(entry.key)),
                  label: entry.value,
                  selected: prefs.preferences.contains(entry.key),
                  onTap: () => notifier.togglePreference(entry.key),
                ),
            ],
          ),
          if (_error != null)
            _errorLine(_error!, const Key('personalize-error')),
        ],
      ),
    );
  }
}

String _choice(String name) => 'assets/images/choice/$name.webp';

String _lookingArt(String id) => switch (id) {
  'home' => 'home_flat',
  'room' => 'home_room',
  'flatmate' => 'home_flatmate',
  _ => 'home_shared_room',
};

String _preferenceArt(String id) => switch (id) {
  'furnished' => 'furnished',
  'pets_ok' => 'pets_ok',
  'non_smoker' => 'smoke_no',
  'wfh' => 'work_home',
  'couple_friendly' => 'who_couple',
  _ => 'live_any',
};
