import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_rules.dart';

void main() {
  test('only leads still marked new are counted', () {
    expect(newLeadCount(const []), 0);
    expect(
      newLeadCount([
        _lead('a', 'new'),
        _lead('b', 'replied'),
        _lead('c', 'closed'),
        _lead('d', 'new'),
      ]),
      2,
    );
  });
}

OwnerLead _lead(String id, String status) {
  return OwnerLead(
    id: id,
    propertyId: 'p',
    kind: 'interest',
    status: status,
    personUserId: 'tenant-$id',
    displayName: '',
    createdAt: DateTime.utc(2026, 12),
  );
}
