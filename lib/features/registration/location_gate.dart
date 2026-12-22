import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_from_location.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch2.dart';
import 'package:homizi/ui/design/hz_signup.dart';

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
        : 'Use my location';
    final sheet = Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x1F172033),
            blurRadius: 30,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2DCD0),
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Center(child: HzArt('step_areas', size: 140)),
            const SizedBox(height: 14),
            const KeyedSubtree(
              key: Key('location-title'),
              child: HzHeadline(
                plain: 'Show homes',
                italic: 'near you',
                tail: '?',
                size: 22,
                center: true,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              homiziText(
                context,
                'We read your location once to find your city, so homes and '
                'people near you come first. Only the city name is saved.',
              ),
              key: const Key('location-why'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                height: 1.45,
                color: Hz.muted,
              ),
            ),
            if (_message != null) ...[
              const SizedBox(height: 14),
              Text(
                homiziText(context, _message!),
                key: const Key('location-message'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  height: 1.4,
                  color: Hz.danger,
                  fontWeight: FontWeight.w600,
                ),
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
            const SizedBox(height: 22),
            HzSignupButton(
              buttonKey: const Key('location-allow'),
              label: label,
              busy: _busy,
              onPressed: () => unawaited(_typeIt ? _saveTyped() : _allow()),
            ),
            // The city is still required, but the person can type it
            // instead of sharing the location.
            if (!_typeIt && !_busy) ...[
              const SizedBox(height: 8),
              HzTextButton(
                buttonKey: const Key('location-type-city'),
                label: 'Pick my city instead',
                onPressed: () => setState(() {
                  _typeIt = true;
                  _message = null;
                }),
              ),
            ],
          ],
        ),
      ),
    );
    return Scaffold(
      key: const Key('signup-location'),
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned.fill(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Image.asset(
                'assets/images/real/exterior.webp',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: Color(0xFFF6F2EE)),
              ),
            ),
          ),
          const Positioned.fill(
            child: ColoredBox(color: Color(0x14172033)),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: KeyedSubtree(
                key: const Key('location-back'),
                child: HzBackButton(
                  onPressed: () {
                    if (!_busy) {
                      widget.onBack();
                    }
                  },
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.86,
              ),
              child: sheet,
            ),
          ),
        ],
      ),
    );
  }
}
