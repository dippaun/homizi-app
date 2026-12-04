import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/registration/registration_plan.dart';

void main() {
  group('PG listing details', () {
    test('reads sharing prices, meals, gender, curfew and rules', () {
      final pg = parseListingPg(
        '{"single":"11000","double":"8500","triple":"6500","meals":true,'
        '"gender":"girls","curfew":"10:30 PM","rules":"No smoking."}',
      );
      expect(pg, isNotNull);
      expect(pg!.single, 11000);
      expect(pg.double, 8500);
      expect(pg.triple, 6500);
      expect(pg.lowest, 6500);
      expect(pg.mealsLabel, 'Meals included');
      expect(pg.genderLabel, 'Girls only');
      expect(pg.curfew, '10:30 PM');
      expect(pg.rules, 'No smoking.');
    });

    test('blank or broken JSON gives no PG block', () {
      expect(parseListingPg(''), isNull);
      expect(parseListingPg('not json'), isNull);
      expect(parseListingPg('{}'), isNull);
    });

    test('a PG card reads PG, not a BHK', () {
      const listing = Listing(
        id: 'pg-1',
        hostUserId: 'h',
        title: 'Shanti Ladies PG',
        city: 'Ahmedabad',
        locality: 'Navrangpura',
        rentInr: 6500,
        depositInr: 22000,
        furnishing: 'furnished',
        propertyType: 'pg',
        hostDisplayName: 'Shanti Ladies PG',
        amenities: [],
        summary: '',
        bedrooms: 4,
        photoAssets: [],
      );
      expect(listing.bhkLabel, 'PG');
    });
  });

  test('"I run a PG" registers a PG owner, not a plain owner', () {
    final stored = rolesForGoals({'pg'});
    expect(registrationRoleForGoals({'pg', ...stored}, pg: true), 'pg_owner');
  });

  test('PG wizard does not ask BHK, who it suits, or open-for', () {
    const draft = ListingDraft(listingIntent: 'pg', posterKind: 'pg');
    final gaps = wizardGaps(draft);
    expect(gaps, isNot(contains('Choose a configuration.')));
    expect(gaps, isNot(contains('Choose who the home suits.')));
    expect(gaps, isNot(contains('Choose who the home is open for.')));
    const flat = ListingDraft(listingIntent: 'whole_flat');
    expect(wizardGaps(flat), contains('Choose a configuration.'));
  });

  test('a posted listing can be deleted (archived); a draft is not', () {
    expect(canRemoveListing('published'), isTrue);
    expect(canRemoveListing('paused'), isTrue);
    expect(canRemoveListing('draft'), isFalse);
    expect(canRemoveListing('removed'), isFalse);
    expect(ownerActionMessage('remove'), contains('Listing deleted'));
  });
}
