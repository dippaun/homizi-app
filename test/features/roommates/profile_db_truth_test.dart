import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/features/interest/tenant_card.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';

void main() {
  test('a person with nothing saved gets no invented name, group or role', () {
    const seeker = RoommateSeeker(
      id: 'u1',
      name: '',
      age: 0,
      profession: '',
      seekingRole: '',
      traits: RoommateTraits(city: ''),
    );
    final person = finderPersonFromSeeker(seeker);
    expect(person.group, isEmpty);
    expect(person.field, isEmpty);
    expect(person.lookingFor, isEmpty);
    expect(person.drinking, isEmpty);
    expect(finderHabitLabels(person), isEmpty);
  });

  test('drinking, work and tidiness chips show the saved answers', () {
    const seeker = RoommateSeeker(
      id: 'u2',
      name: 'Tia',
      age: 26,
      profession: 'Designer',
      traits: RoommateTraits(
        city: 'Pune',
        drinking: 'no',
        wfh: 'hybrid',
        cleanliness: 3,
      ),
    );
    final person = finderPersonFromSeeker(seeker);
    expect(person.drinking, 'no');
    expect(finderLifestyleChips(person), contains('Non-Drinker'));
    final labels = finderHabitLabels(person);
    expect(labels, contains('Work: Hybrid'));
    expect(labels, contains('Tidiness 3 of 5'));
    expect(labels, isNot(contains('Clean & Organized')));
  });

  test('the people swipe card reads the member_profile columns', () {
    final card = tenantCardFromRows(
      profile: {
        'user_id': 'u3',
        'public_name': 'Tara Tenant',
        'occupation_type': 'working_professional',
        'about': 'Quiet on weeknights.',
      },
      requirement: {'city': 'Pune'},
    );
    expect(card.name, 'Tara Tenant');
    expect(card.occupation, 'Working professional');
    expect(card.about, 'Quiet on weeknights.');
    final empty = tenantCardFromRows(
      profile: {'user_id': 'u4'},
      requirement: {},
    );
    expect(empty.name, isEmpty);
  });

  test('no stock face for a person without a saved photo', () {
    expect(personPortrait(personId: 'u5'), isEmpty);
    expect(
      personPortrait(personId: 'u5', photoRef: 'https://cdn.example/a.jpg'),
      'https://cdn.example/a.jpg',
    );
  });
}
