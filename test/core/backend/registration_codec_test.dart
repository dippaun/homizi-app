import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/backend/registration_codec.dart';

void main() {
  test('lifestyle words match the registration checks', () {
    expect(RegistrationCodec.smoke('never'), 'no');
    expect(RegistrationCodec.smoke('Yes'), 'yes');
    expect(RegistrationCodec.smoke('sometimes'), 'occasional');
    expect(RegistrationCodec.food('vegetarian'), 'veg');
    expect(RegistrationCodec.food('Non-Veg'), 'non_veg');
    expect(RegistrationCodec.sleep('night'), 'night_owl');
    expect(RegistrationCodec.guests('rare'), 'rarely');
    expect(RegistrationCodec.cooking('Cook myself'), 'cook_myself');
    expect(RegistrationCodec.workFromHome('office'), 'never');
    expect(RegistrationCodec.lookingFor('flat'), 'entire_home');
    expect(RegistrationCodec.transport('metro'), 'public_transport');
    expect(RegistrationCodec.commuteMinutesFor(20), 30);
    expect(RegistrationCodec.factor('gender'), 'flatmate_gender');
    expect(RegistrationCodec.factor('bathroom'), isNull);
    expect(RegistrationCodec.registrationRole('sharer'), 'tenant');
    expect(RegistrationCodec.registrationRole('broker'), 'broker');
    expect(RegistrationCodec.genderLabel('woman'), 'Woman');
    expect(RegistrationCodec.smokeLabel('no'), 'No');
    expect(RegistrationCodec.seekerGender('non_binary'), 'nonbinary');
    expect(RegistrationCodec.smokeChipLabel('no'), 'Non-Smoker');
    expect(RegistrationCodec.smokeChipLabel('never'), 'Non-Smoker');
    expect(RegistrationCodec.smokeShortChip('occasional'), 'Occasional');
    expect(RegistrationCodec.foodChipLabel('veg'), 'Veg');
    expect(RegistrationCodec.drinkChipLabel('no'), 'Non-Drinker');
    expect(RegistrationCodec.sameSmoke('never', 'no'), isTrue);
    expect(RegistrationCodec.sameSleep('early', 'early_riser'), isTrue);
    expect(RegistrationCodec.occupation('Student'), 'student');
    expect(RegistrationCodec.occupation('Salaried'), 'working_professional');
    expect(RegistrationCodec.occupation('Other'), 'other');
    expect(RegistrationCodec.occupation('Illustrator'), 'other');
    expect(RegistrationCodec.occupation(''), isNull);
  });
}
