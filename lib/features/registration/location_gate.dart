import 'dart:async';

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_from_location.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Sign-up starts here for every role: the device location is read once to
/// find the person's city. It cannot be skipped: a refused location can
/// be retried, or the city typed instead.
///
/// Allowed: only the city name is saved ([saveCity]); the point is dropped.
/// Refused or unavailable: a clear message and a retry. When a location was
/// shared but no city could be named, or the device has no location source
/// ([locationSupported] false), the person types the city instead, so the
/// page is never a dead end.
///
/// [savedCity] is the city already read for this account in this session.
/// The page then opens straight onto [builder].
class SignupLocationGate extends StatefulWidget {
  const SignupLocationGate({
    required this.readCity,
    required this.saveCity,
    required this.builder,
    required this.onBack,
    this.savedCity,
    this.locationSupported = true,
    super.key,
  });

  final Future<CityFromLocation> Function() readCity;
  final Future<void> Function(String city) saveCity;
  final Widget Function(BuildContext context, String city) builder;
  final VoidCallback onBack;
  final String? savedCity;
  final bool locationSupported;

  @override
  State<SignupLocationGate> createState() => _SignupLocationGateState();
}

class _SignupLocationGateState extends State<SignupLocationGate> {
  final _typed = TextEditingController();
  String? _city;
  String? _message;
  var _busy = false;
  late var _typeIt = !widget.locationSupported;

  @override
  void initState() {
    super.initState();
    final saved = widget.savedCity?.trim() ?? '';
    if (saved.isNotEmpty) {
      _city = saved;
    }
    if (_typeIt) {
      _message =
          'This device cannot share its location here. Type your city to '
          'continue.';
    }
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _allow() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final CityFromLocation result;
    try {
      result = await widget.readCity();
    } on Object {
      _stop(
        'Your location could not be read. Allow location for HOMIZI and '
        'try again.',
      );
      return;
    }
    if (!mounted) {
      return;
    }
    switch (result.status) {
      case CityFromLocationStatus.found:
        await _save(result.city);
      case CityFromLocationStatus.notAllowed:
        _stop(
          'HOMIZI needs your location to start. Allow location for this '
          'site in your browser or phone settings, then tap Try again.',
        );
      case CityFromLocationStatus.notNamed:
        setState(() {
          _busy = false;
          _typeIt = true;
          _message =
              'Your location was shared, but your city could not be named. '
              'Type your city to continue.';
        });
    }
  }

  void _stop(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  Future<void> _saveTyped() async {
    final raw = _typed.text.trim();
    if (raw.length < 2) {
      _stop('Type your city to continue.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    await _save(catalogCityName(raw.split(',').first));
  }

  Future<void> _save(String city) async {
    try {
      await widget.saveCity(city);
    } on Object catch (error) {
      _stop(registrationErrorText(error));
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _city = city;
    });
  }

  @override
  Widget build(BuildContext context) {
    final city = _city;
    if (city != null) {
      return widget.builder(context, city);
    }
    final retry = _message != null && !_typeIt;
    final label = _busy
        ? 'Checking your location'
        : _typeIt
        ? 'Save city'
        : retry
        ? 'Try again'
        : 'Allow location';
    return HandoffScaffold(
      scaffoldKey: const Key('signup-location'),
      bar: HandoffBar(
        title: homiziText(context, 'Your location'),
        subtitle: homiziText(context, 'Before your questions'),
        onBack: _busy ? null : widget.onBack,
        backKey: const Key('location-back'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          Row(
            children: [
              HomiziAnimation(
                HomiziAnim.locationPermission,
                repeat: true,
                width: 72,
                height: 72,
                fallback: IconTile(
                  icon: Icons.place_outlined,
                  meaning: IconTileMeaning.location,
                  label: homiziText(context, 'Your location'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  homiziText(context, 'Share your location'),
                  key: const Key('location-title'),
                  style: handoffHeadline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            homiziText(
              context,
              'HOMIZI reads your location once to find your city, so homes '
              'and people near you come first. Only the city name is saved. '
              'Your exact location is not stored.',
            ),
            key: const Key('location-why'),
            style: handoffLabel.copyWith(fontSize: 14, height: 1.45),
          ),
          if (_message != null) ...[
            const SizedBox(height: 16),
            Text(
              homiziText(context, _message!),
              key: const Key('location-message'),
              style: const TextStyle(color: HomiziColors.error, height: 1.4),
            ),
          ],
          if (_typeIt) ...[
            const SizedBox(height: 16),
            PlaceAutocompleteField(
              fieldKey: const Key('location-city-input'),
              labelText: homiziText(context, 'Your city'),
              controller: _typed,
              stackedLabel: true,
              pickOnly: true,
              allowTyped: true,
              textCapitalization: TextCapitalization.words,
              includedPrimaryTypes: const ['(cities)'],
              nearbyLocalities: catalogCitySuggestions(),
              prefixIcon: const Icon(Icons.location_city_outlined),
              onChanged: (_) {
                if (_message != null) {
                  setState(() => _message = null);
                }
              },
              onSelected: (place) {
                _typed.text = catalogCityName(pickedCityName(place));
                if (_message != null) {
                  setState(() => _message = null);
                }
              },
            ),
          ],
          // A refused location must not end sign-up: the city is still
          // required, but the person can type it instead.
          if (retry && !_busy) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('location-type-city'),
                onPressed: () => setState(() {
                  _typeIt = true;
                  _message = null;
                }),
                child: Text(homiziText(context, 'Type my city instead')),
              ),
            ),
          ],
        ],
      ),
      bottom: HandoffBottomBar(
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            key: const Key('location-allow'),
            style: FilledButton.styleFrom(
              backgroundColor: HomiziColors.accent,
              foregroundColor: HomiziColors.onPrimary,
              disabledBackgroundColor: HomiziColors.accent.withValues(
                alpha: 0.5,
              ),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(16)),
              ),
            ),
            onPressed: _busy
                ? null
                : () => unawaited(_typeIt ? _saveTyped() : _allow()),
            child: Text(homiziText(context, label)),
          ),
        ),
      ),
    );
  }
}
