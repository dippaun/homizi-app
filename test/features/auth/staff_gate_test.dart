import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/admin/admin_access.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

void main() {
  group('registration gate', () {
    Future<bool> gate({required bool staff, String? wire}) async {
      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              environment: AppEnvironment.dev,
              supabaseUrl: '',
              supabaseAnonKey: '',
              policyVersion: '2026-10-11-draft',
              demoSkipLogin: true,
            ),
          ),
          sessionProvider.overrideWith(() => _Session(wire)),
          adminAccessProvider.overrideWith((ref) async => staff),
        ],
      );
      addTearDown(container.dispose);
      return container.read(registrationGateProvider.future);
    }

    test('a member with no name or role is sent to finish', () async {
      expect(await gate(staff: false), isTrue);
    });

    test('staff are never sent to finish, even with no role', () async {
      expect(await gate(staff: true), isFalse);
    });

    test('staff with a role are not sent either', () async {
      expect(await gate(staff: true, wire: 'tenant'), isFalse);
    });
  });

  group('the server account row', () {
    test('an active role and a name count as registered', () {
      expect(
        accountIsRegistered({
          'next': 'home',
          'identity': {'public_name': 'Preet Patel'},
        }),
        isTrue,
      );
    });

    test('no role yet, no name, or no row is not registered', () {
      expect(
        accountIsRegistered({
          'next': 'choose_role',
          'identity': {'public_name': 'Preet Patel'},
        }),
        isFalse,
      );
      expect(
        accountIsRegistered({
          'next': 'home',
          'identity': {'public_name': ' '},
        }),
        isFalse,
      );
      expect(accountIsRegistered({'next': 'home'}), isFalse);
      expect(accountIsRegistered(null), isFalse);
    });
  });
}

class _Session extends SessionController {
  _Session(this.wire);

  final String? wire;

  @override
  SessionState build() {
    return SessionState(
      phase: wire == null ? SessionPhase.needsRole : SessionPhase.ready,
      contact: 'deeppaun123@gmail.com',
      homiziWire: wire,
      policyVersion: '2026-10-11-draft',
      userId: '11111111-1111-4111-8111-111111111111',
    );
  }
}
