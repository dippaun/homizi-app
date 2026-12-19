import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/ui/kit/choice_photo_files.dart';
import 'package:homizi/ui/kit/choice_photos.dart';

void main() {
  test('bundled choice photos match the list in choice_photo_files.dart', () {
    final onDisk = Directory('assets/images/choice')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.webp'))
        .map((name) => name.substring(0, name.length - '.webp'.length))
        .toSet();
    expect(onDisk, choicePhotoFiles);
    for (final slug in choicePhotoFiles) {
      expect(choicePhotoSlugs, contains(slug));
    }
  });

  test('every slug has a picture brief in tool/images/choice_photos.json', () {
    final spec =
        jsonDecode(File('tool/images/choice_photos.json').readAsStringSync())
            as Map<String, Object?>;
    final photos = spec['photos']! as Map<String, Object?>;
    expect(photos.keys.toSet(), choicePhotoSlugs.toSet());
  });

  test('sign-up and search labels find the right photo', () {
    expect(choicePhotoSlug('2 BHK'), 'bhk_2');
    expect(choicePhotoSlug('4+ BHK'), 'bhk_4');
    expect(choicePhotoSlug('1 RK'), 'bhk_1rk');
    expect(choicePhotoSlug('Yes', group: 'Smoking'), 'smoke_yes');
    expect(choicePhotoSlug('No', group: 'Smoking'), 'smoke_no');
    expect(choicePhotoSlug('I have pets', group: 'Pets'), 'pets_dog');
    expect(choicePhotoSlug('Pets are fine', group: 'Pets'), 'pets_ok');
    expect(
      choicePhotoSlug('Occasional', group: 'Drinking'),
      'drink_occasional',
    );
    expect(choicePhotoSlug('Non-veg', group: 'Food'), 'food_non_veg');
    expect(choicePhotoSlug('Veg', group: 'Food'), 'food_veg');
    expect(choicePhotoSlug('Hire a cook', group: 'Cooking'), 'cook_hired');
    expect(choicePhotoSlug('Tidy', group: 'How tidy are you?'), 'tidy_very');
    expect(choicePhotoSlug('4+', group: 'Cleanliness'), 'tidy_very');
    expect(
      choicePhotoSlug('Night owl', group: 'Sleep schedule'),
      'sleep_night',
    );
    expect(choicePhotoSlug('Semi Furnished'), 'semi_furnished');
    expect(choicePhotoSlug('A shared room'), 'home_shared_room');
    expect(choicePhotoSlug('A whole home'), 'home_flat');
    expect(choicePhotoSlug('Yes', group: 'Cook service'), 'am_cook');
    expect(choicePhotoSlug('Woman', group: 'Gender'), isNull);
    expect(choicePhotoSlug('Women only', group: 'PG for'), 'live_women');
    expect(choicePhotoSlug('Men only', group: 'Live with'), 'live_men');
    expect(choicePhotoSlug('Anyone', group: 'Live with'), 'live_any');
    expect(
      choicePhotoSlug('Tamil', group: 'Languages you speak'),
      'lang_tamil',
    );
    expect(choicePhotoSlug('11 PM', group: 'Gate closes'), 'curfew_11');
    expect(choicePhotoSlug('No curfew', group: 'Gate closes'), 'curfew_none');
    expect(choicePhotoSlug('Not allowed', group: 'Visitors'), 'visit_no');
    expect(
      choicePhotoSlug('Common area only', group: 'Visitors'),
      'visit_common',
    );
    expect(choicePhotoSlug('Yes', group: 'Gated society'), isNot('curfew_10'));
    expect(choicePhotoSlug('No Preference', group: 'Smoking'), isNull);
    expect(choicePhotoSlug('Agency', group: 'You work as'), 'broker_agency');
    expect(
      choicePhotoSlug('A percent of rent', group: 'How you charge'),
      'fee_percent',
    );
    expect(
      choicePhotoSlug('One month of rent', group: 'How you charge'),
      'fee_one_month',
    );
    expect(
      choicePhotoSlug('Days of rent', group: 'How you charge'),
      'fee_days',
    );
    expect(choicePhotoSlug('Both', group: 'Fee is paid by'), 'paid_both');
    expect(choicePhotoSlug('Owner', group: 'Fee is paid by'), 'paid_owner');
    expect(choicePhotoSlug('PG', group: 'You deal in'), 'home_pg');
    expect(choicePhotoSlug('New projects', group: 'You deal in'), isNull);
  });

  test('home types reuse the Home tile pictures before new files exist', () {
    expect(choicePhotoAsset('A PG'), 'assets/images/category/pgs.webp');
    expect(choicePhotoAsset('Villa'), 'assets/images/category/villas.webp');
    expect(
      choicePhotoAsset('2 BHK'),
      choicePhotoFiles.contains('bhk_2')
          ? 'assets/images/choice/bhk_2.webp'
          : isNull,
    );
  });
}
