import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// Sign-up never asks for a city: it comes from the phone's location.
///
/// Shown before the sign-up questions when the account has no city yet.
/// Location is required, so there is no way to type a city instead: when
/// the browser refuses or cannot find a position, the page explains how to
/// allow it and offers Try again. [builder] gets the saved city.
class LocationCityGate extends ConsumerStatefulWidget {
  const LocationCityGate({required this.builder, this.role, super.key});

  /// The registration role being started, so its rows exist before saving.
  final String? role;
  final Widget Function(BuildContext context, String city) builder;

  @override
  ConsumerState<LocationCityGate> createState() => _LocationCityGateState();
}

enum _Gate { checking, needed, locating, ready }

class _LocationCityGateState extends ConsumerState<LocationCityGate> {
  var _state = _Gate.checking;
  var _city = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (!RegistrationRepository.isLive) {
      // Tests and demo builds have no account to save to.
      setState(() => _state = _Gate.ready);
      return;
    }
    final identity = await RegistrationRepository.ownIdentity();
    final saved = (identity?['current_city'] as String? ?? '').trim();
    if (!mounted) {
      return;
    }
    setState(() {
      _city = saved;
      _state = saved.isEmpty ? _Gate.needed : _Gate.ready;
    });
  }

  Future<void> _locate() async {
    setState(() {
      _state = _Gate.locating;
      _error = null;
    });
    final service = ref.read(locationServiceProvider);
    final fix = await service.currentPosition();
    if (!mounted) {
      return;
    }
    if (fix == null) {
      setState(() {
        _state = _Gate.needed;
        _error =
            'Location is off or blocked. Allow location for this site in '
            'your browser or phone settings, then tap Try again.';
      });
      return;
    }
    final place = await service.reverseGeocode(fix);
    final city = (place?.city ?? '').trim();
    if (!mounted) {
      return;
    }
    if (city.isEmpty) {
      setState(() {
        _state = _Gate.needed;
        _error =
            'We could not read your city. Check your connection and '
            'tap Try again.';
      });
      return;
    }
    final saved = await RegistrationRepository.saveLocationCity(
      city,
      role: widget.role,
    );
    if (!mounted) {
      return;
    }
    if (!saved) {
      setState(() {
        _state = _Gate.needed;
        _error = 'Your city could not be saved. Tap Try again.';
      });
      return;
    }
    setState(() {
      _city = city;
      _state = _Gate.ready;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_state == _Gate.ready) {
      return widget.builder(context, _city);
    }
    if (_state == _Gate.checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final busy = _state == _Gate.locating;
    final error = _error;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const Key('location-gate'),
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: HomiziColors.primaryTint,
                shape: BoxShape.circle,
              ),
              child: SizedBox(
                width: 72,
                height: 72,
                child: Icon(
                  Icons.my_location,
                  color: HomiziColors.primary,
                  size: 34,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              homiziText(context, 'Turn on location to continue'),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 28,
                height: 1.12,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              homiziText(
                context,
                'HOMIZI sets your city from your location, so we never ask '
                'you to type it. It is needed to sign up. Only the city is '
                'saved, never your exact position.',
              ),
              style: const TextStyle(
                color: HomiziColors.muted,
                fontSize: 15,
                height: 1.45,
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              DecoratedBox(
                key: const Key('location-gate-error'),
                decoration: BoxDecoration(
                  color: HomiziColors.warningWash,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    homiziText(context, error),
                    style: const TextStyle(
                      color: HomiziColors.ink,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 28),
            FilledButton(
              key: const Key('location-gate-allow'),
              onPressed: busy ? null : _locate,
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: HomiziColors.white,
                      ),
                    )
                  : Text(
                      homiziText(
                        context,
                        error == null ? 'Allow location' : 'Try again',
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
