import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/auth/demo_login.dart';
import 'package:homizi/features/auth/demo_persona.dart';

void main() {
  test('Jay and Harsh use the demo code and are not the fresh mailbox', () {
    expect(demoPersonas.length, 45);
    expect(isDemoPersonaAttempt('roommate-028@example.test', '123456'), isTrue);
    expect(
      isDemoPersonaAttempt('  Harsh.Agarwal@seed.homizi.test ', '123456'),
      isTrue,
    );
    expect(
      isDemoPersonaAttempt('roommate-028@example.test', '000000'),
      isFalse,
    );
    expect(isDemoLoginContact('roommate-028@example.test'), isFalse);
    expect(demoPersonaForContact('demo@homizi.in'), isNull);
    expect(demoPersonaForContact('ram@hcpwellness.in'), isNull);
    expect(demoPersonaForContact('qa+demo01@homizi.in'), isNull);
    expect(demoPersonaForContact('test@homizi.in'), isNull);
  });

  test('only the three stored broker phones match, and emails stay seed', () {
    expect(demoPersonaForContact('9812340011')?.name, 'Meenal Deshpande');
    expect(
      demoPersonaForContact('+91 98123 40022')?.email,
      'farhan.qureshi@seed.homizi.test',
    );
    expect(demoPersonaForContact('9812340033')?.name, 'Ritika Shah');
    expect(demoPersonaForContact('9979099873'), isNull);

    final emails = demoPersonas.map((persona) => persona.email).toSet();
    expect(emails.length, demoPersonas.length);
    expect(
      emails.every(
        (email) =>
            email.endsWith('@seed.homizi.test') ||
            email.endsWith('@example.test'),
      ),
      isTrue,
    );
    expect(
      demoPersonas.where((persona) => persona.phoneE164 != null).length,
      3,
    );
  });
}
