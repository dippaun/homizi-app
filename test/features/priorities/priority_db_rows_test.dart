import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';

void main() {
  test('the saved row keeps the real must-haves and never overlaps', () {
    final row = priorityRowFromJson({
      'order': ['gender', 'budget', 'location', 'occupancy'],
      'active': ['gender', 'budget', 'location'],
      'must_have': ['budget', 'occupancy'],
      'flexible': ['budget', 'location'],
    });
    expect(row.ranked, ['gender', 'budget', 'location']);
    // occupancy is not ranked, so it cannot be a must-have.
    expect(row.mustHave, ['budget']);
    expect(row.flexible, ['location']);
    expect(row.order, ['gender', 'budget', 'location', 'occupancy']);
  });

  test('a priority_preferences row restores the same order', () {
    final json = priorityJsonFromRow({
      'ranked': ['location', 'lifestyle'],
      'must_have': ['lifestyle'],
      'order_all': ['location', 'lifestyle', 'budget'],
    });
    final p = tenantPrioritiesFromJson(json)!;
    expect(p.saved, isTrue);
    expect(p.activeOrdered.map(criterionWire), ['location', 'lifestyle']);
    expect(p.mustHave.map(criterionWire), ['lifestyle']);
  });

  test('older engine rows map back without adding rows', () {
    final json = tenantPriorityJsonFromEngine(
      tenant: {
        'ranked': ['budget', 'commute', 'amenities'],
        'must_have': ['budget'],
      },
      flatmate: {
        'ranked': ['flatmate_gender', 'smoking', 'drinking'],
        'must_have': ['smoking'],
      },
    );
    expect(json['active'], ['budget', 'location', 'gender', 'lifestyle']);
    expect(json['must_have'], ['budget', 'lifestyle']);
  });
}
