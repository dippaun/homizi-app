import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/tenant_name.dart';

OwnerLead _lead(String id, String name) => OwnerLead(
  id: 'lead-$id',
  propertyId: 'p1',
  kind: 'interest',
  status: 'new',
  personUserId: id,
  displayName: name,
  createdAt: DateTime.utc(2026, 12, 9),
);

void main() {
  test('a blank lead name takes the tenant public name', () {
    final out = withPublicNames(
      [_lead('a', ''), _lead('b', 'Rohan Desai'), _lead('c', '')],
      {'a': 'Ananya Iyer', 'b': 'Someone Else'},
    );
    expect(out[0].nameLabel, 'Ananya Iyer');
    // A name from the lead row is kept.
    expect(out[1].nameLabel, 'Rohan Desai');
    // No public name either: the existing fallback stays.
    expect(out[2].nameLabel, newTenantLabel);
    expect(out[0].status, 'new');
    expect(out[0].personUserId, 'a');
  });
}
