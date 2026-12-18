import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/role_nav.dart';

ProviderContainer _roommate({required bool sharer, List<String>? lookingFor}) {
  return ProviderContainer(
    overrides: [
      signedInProvider.overrideWithValue(true),
      currentRoleProvider.overrideWithValue(HomiziRole.roommate),
      ownHasPlaceToShareProvider.overrideWith((ref) async => sharer),
      ownLookingForProvider.overrideWith((ref) async => lookingFor),
    ],
  );
}

Future<bool> _flatmateMode(ProviderContainer container) async {
  container.listen(flatmateModeProvider, (_, _) {});
  await container.read(ownHasPlaceToShareProvider.future);
  await container.read(ownLookingForProvider.future);
  return container.read(flatmateModeProvider);
}

void main() {
  test('a home-sharer gets the sharer bar with flat search', () async {
    final container = _roommate(sharer: true, lookingFor: const ['flatmate']);
    addTearDown(container.dispose);
    final flatmate = await _flatmateMode(container);
    expect(flatmate, isFalse);
    final bar = destinationsFor(
      HomiziRole.roommate,
      signedIn: true,
      flatmate: flatmate,
    );
    expect(bar, sharerDestinations);
    expect(bar.map((d) => d.label), contains('Search'));
  });

  test('a flatmate-only seeker keeps the people-only bar', () async {
    final container = _roommate(sharer: false, lookingFor: const ['flatmate']);
    addTearDown(container.dispose);
    expect(await _flatmateMode(container), isTrue);
  });

  test('a roommate with no saved answer stays on the flatmate bar', () async {
    final container = _roommate(sharer: false);
    addTearDown(container.dispose);
    expect(await _flatmateMode(container), isTrue);
  });
}
