import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/features/listings/domain/room_share_plan.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/ui/kit/icon_choice_chip.dart';
import 'package:homizi/ui/kit/real_life_icons.dart';

void main() {
  test('Pune City is stored as Pune', () {
    expect(canonicalCityName('Pune City'), 'Pune');
    expect(canonicalCityName('pune city'), 'pune');
    expect(canonicalCityName('Pune'), 'Pune');
    expect(canonicalCityName('City'), 'City');
  });

  test('a new room share has no rooms or occupancy chosen', () {
    const plan = RoomSharePlan();
    expect(plan.roomsForRent, 0);
    expect(plan.offerChosen, isFalse);
    final decoded = RoomSharePlan.decode('');
    expect(decoded.offerChosen, isFalse);
    final picked = const RoomSharePlan(
      roomsForRent: 1,
      occupancy: [2],
    ).clamped('');
    expect(picked.offerChosen, isTrue);
    final noSeats = const RoomSharePlan(roomsForRent: 1).clamped('');
    expect(noSeats.occupancy, [0]);
    expect(noSeats.offerChosen, isFalse);
  });

  test('the listed rent comes from what the person typed', () {
    expect(const RoomSharePlan().listedRent, isNull);
    expect(const RoomSharePlan(perPersonRent: 9000).listedRent, 9000);
  });

  test('car and two-wheeler get their own icons', () {
    expect(iconForChoice('Car'), RealLifeIcons.car);
    expect(iconForChoice('Two-wheeler'), isNot(RealLifeIcons.parking));
    expect(iconForChoice('Car or two-wheeler'), RealLifeIcons.car);
    expect(iconForChoice('No parking'), isNot(RealLifeIcons.parking));
  });

  test('viewers show once, latest first, with a readable date', () {
    final viewers = listingViewersFromPayload({
      'viewers': [
        {'user_id': 'a', 'display_name': 'Asha', 'viewed_on': '2026-12-05'},
        {'user_id': 'a', 'display_name': 'Asha', 'viewed_on': '2026-12-07'},
        {'user_id': 'b', 'display_name': 'Ben', 'viewed_on': '2026-12-06'},
      ],
    });
    expect(viewers.map((v) => v.userId), ['a', 'b']);
    expect(viewers.first.viewedLabel, '7 Dec 2026');
  });
}
