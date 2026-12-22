import 'dart:async';

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_from_location.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';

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
    return Scaffold(
      key: const Key('signup-location'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                children: [
                  HzOutlineBack(
                    buttonKey: const Key('location-back'),
                    onPressed: _busy ? null : widget.onBack,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
                children: [
                  // The map is a picture only: it steps aside for a
                  // message or the city field.
                  if (_message == null && !_typeIt)
                    const Center(child: _AroundMap())
                  else
                    const SizedBox(height: 24),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: homiziText(context, "See what's ")),
                        TextSpan(
                          text: homiziText(context, 'around you'),
                          style: Hz.serif.copyWith(fontSize: 31),
                        ),
                      ],
                    ),
                    key: const Key('location-title'),
                    textAlign: TextAlign.center,
                    style: Hz.display.copyWith(fontSize: 28, height: 1.12),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(
                      context,
                      "Turn on location and we'll show homes, PGs and "
                      'flatmates near you first.',
                    ),
                    key: const Key('location-why'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Hz.muted,
                      fontSize: 14.5,
                      height: 1.45,
                    ),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      homiziText(context, _message!),
                      key: const Key('location-message'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: HomiziColors.error,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (_typeIt) ...[
                    const SizedBox(height: 18),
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
                  const SizedBox(height: 18),
                  const _Why(
                    art: 'work_office',
                    text: 'Homes, PGs and flatmates near you come first',
                  ),
                  const _Why(
                    art: 'hero_glass_city',
                    text: 'Your city filled in for you',
                  ),
                  const _Why(
                    art: 'scene_verified',
                    text:
                        'Only your city name is saved. Your exact location '
                        'is never stored or shown.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HzSignupButton(
                    buttonKey: const Key('location-allow'),
                    label: label,
                    busy: _busy,
                    onPressed: () =>
                        unawaited(_typeIt ? _saveTyped() : _allow()),
                  ),
                  // A refused location must not end sign-up: the city is
                  // still required, but the person can type it instead.
                  if (!_typeIt && !_busy)
                    TextButton(
                      key: const Key('location-type-city'),
                      style: TextButton.styleFrom(
                        foregroundColor: Hz.ink,
                        minimumSize: const Size.fromHeight(50),
                        textStyle: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => setState(() {
                        _typeIt = true;
                        _message = null;
                      }),
                      child: Text(
                        homiziText(context, "I'll pick my city myself"),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One reason to share the location: a small picture and a line.
class _Why extends StatelessWidget {
  const _Why({required this.art, required this.text});

  final String art;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          HzArt(art, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              homiziText(context, text),
              style: const TextStyle(
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: Color(0xFF374151),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.lm`: a round street map around you, a pulsing dot in the middle and
/// pins for what is near. A picture only: no real places or prices.
class _AroundMap extends StatefulWidget {
  const _AroundMap();

  @override
  State<_AroundMap> createState() => _AroundMapState();
}

class _AroundMapState extends State<_AroundMap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (handoffMotionOff(context)) {
      _pulse
        ..stop()
        ..value = 0.5;
    } else if (!_pulse.isAnimating) {
      unawaited(_pulse.repeat());
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 300,
        height: 300,
        child: Stack(
          children: [
            Positioned.fill(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const RadialGradient(
                  colors: [Colors.black, Colors.black, Colors.transparent],
                  stops: [0, 0.62, 0.71],
                ).createShader(rect),
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, _) =>
                      CustomPaint(painter: _MapPainter(_pulse.value)),
                ),
              ),
            ),
            const Positioned(left: 62, top: 84, child: _Pin()),
            const Positioned(left: 214, top: 118, child: _Pin()),
            const Positioned(left: 118, top: 196, child: _Pin()),
            const Positioned(
              left: 24,
              top: 52,
              child: _Tag(art: 'bhk_2', text: 'Flats'),
            ),
            const Positioned(
              left: 176,
              top: 86,
              child: _Tag(art: 'glass_pg', text: 'PGs'),
            ),
            const Positioned(
              left: 96,
              top: 232,
              child: _Tag(art: 'glass_flatmates', text: 'Flatmates'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) {
    return const Icon(Icons.location_on_rounded, size: 34, color: Hz.orange);
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.art, required this.text});

  final String art;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 9, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24172033),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HzArt(art, size: 22),
          const SizedBox(width: 6),
          Text(
            homiziText(context, text),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  const _MapPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFF5F0),
    );
    final park = Paint()..color = const Color(0xFFD7EFD9);
    canvas
      ..drawCircle(Offset(w * 0.72, h * 0.22), 34, park)
      ..drawCircle(Offset(w * 0.16, h * 0.78), 26, park)
      ..drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.9, h * 0.86),
          width: 88,
          height: 70,
        ),
        Paint()..color = const Color(0xFFD6E9F7),
      );
    final street = Paint()..color = Colors.white;
    for (var y = 38.0; y < h; y += 44) {
      canvas.drawRect(Rect.fromLTWH(0, y, w, 6), street);
    }
    for (var x = 46.0; x < w; x += 52) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 6, h), street);
    }
    canvas
      ..drawLine(
        Offset(w * 0.28, h * 1.05),
        Offset(w * 0.78, -h * 0.05),
        Paint()
          ..color = const Color(0xFFFFD3C2)
          ..strokeWidth = 14,
      )
      ..drawLine(
        Offset(-w * 0.05, h * 0.7),
        Offset(w * 1.05, h * 0.18),
        Paint()
          ..color = const Color(0xFFFFE2D6)
          ..strokeWidth = 8,
      );
    final c = Offset(w / 2, h / 2);
    for (final shift in const [0.0, 1 / 3, 2 / 3]) {
      final p = (t + shift) % 1;
      canvas.drawCircle(
        c,
        90 * (0.15 + 0.85 * p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Hz.orange.withValues(alpha: 0.5 * (1 - p)),
      );
    }
    canvas
      ..drawCircle(c, 15, Paint()..color = const Color(0x2ED63E12))
      ..drawCircle(c, 9, Paint()..color = Colors.white)
      ..drawCircle(c, 6, Paint()..color = Hz.accent);
  }

  @override
  bool shouldRepaint(_MapPainter oldDelegate) => oldDelegate.t != t;
}
