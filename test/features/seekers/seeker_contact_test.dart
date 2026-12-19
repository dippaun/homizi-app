import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';
import 'package:homizi/features/seekers/seeker_contact.dart';

void main() {
  const profile = SeekerPublicProfile(
    id: 's1',
    name: 'Pooja Joshi',
    city: 'Pune',
    localities: ['Viman Nagar'],
    budgetMinInr: 10000,
    budgetMaxInr: 16000,
    roomType: '1 BHK',
    furnishing: 'Semi-furnished',
    amenities: [],
    seekerKind: 'tenant',
    about: '',
    profession: '',
  );

  testWidgets('seeker card offers HOMIZI chat only, never WhatsApp or Call', (
    tester,
  ) async {
    var chats = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeekerContactButtons(
            profile: profile,
            keyPrefix: 'seeker',
            onChat: () => chats++,
          ),
        ),
      ),
    );

    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Call'), findsNothing);
    expect(find.byKey(const Key('seeker-whatsapp-s1')), findsNothing);
    expect(find.byKey(const Key('seeker-call-s1')), findsNothing);
    expect(find.textContaining('+91'), findsNothing);
    expect(
      find.text(
        "Pooja's number stays hidden until you match and Pooja shares it.",
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('seeker-message-s1')));
    expect(chats, 1);
  });
}
