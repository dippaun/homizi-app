import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/tenant_name.dart';

void main() {
  test('a profile name wins and is trimmed', () {
    expect(tenantNameLabel('  Meera K. '), 'Meera K.');
    expect(tenantNameLabel('Meera K.', email: 'other@x.in'), 'Meera K.');
  });

  test('a blank name uses the first word of the email, capitalised', () {
    expect(tenantNameLabel('', email: 'ananya.sharma@x.in'), 'Ananya');
    expect(tenantNameLabel('  ', email: 'ROHAN_V@x.in'), 'Rohan');
    expect(tenantNameLabel('', email: ' priya+homes@x.in '), 'Priya');
    expect(tenantNameLabel('', email: '42.arjun@x.in'), 'Arjun');
  });

  test('no usable name or email reads New tenant', () {
    expect(tenantNameLabel(''), newTenantLabel);
    expect(tenantNameLabel('', email: ''), 'New tenant');
    expect(tenantNameLabel('', email: 'not-an-email'), 'New tenant');
    expect(tenantNameLabel('', email: '@x.in'), 'New tenant');
    expect(tenantNameLabel('', email: '1234@x.in'), 'New tenant');
    expect(tenantNameLabel('', email: 'a@x.in'), 'New tenant');
  });

  test('an owner lead with no name never reads "A tenant"', () {
    final lead = OwnerLead(
      id: 'l1',
      propertyId: 'p1',
      kind: 'interest',
      status: 'new',
      personUserId: 'tenant-1',
      displayName: '',
      createdAt: DateTime.utc(2026, 12),
    );
    expect(lead.nameLabel, 'New tenant');
    expect(lead.nameLabel, isNot('A tenant'));
  });
}
