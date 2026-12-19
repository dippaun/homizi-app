import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/interest/tenant_card.dart';

TenantCard _card(String? moveIn) => TenantCard(
  userId: 'u1',
  name: 'Priya',
  occupation: 'Engineer',
  about: '',
  city: 'Pune',
  moveInIso: moveIn,
);

void main() {
  test('Interested tenants show a readable move-in day, never YYYY-MM-DD', () {
    expect(moveInDayLabel('2026-12-01'), 'Move-in 1 Dec 2026');
    expect(moveInDayLabel('2026-11-15T00:00:00Z'), 'Move-in 15 Nov 2026');
    expect(moveInDayLabel('soon'), 'Move-in flexible');
    expect(moveInDayLabel('2026-13-40'), 'Move-in flexible');
    expect(moveInDayLabel(''), 'Move-in flexible');
    expect(moveInDayLabel(null), 'Move-in flexible');
    expect(_card('2026-12-01').moveInLabel, 'Move-in 1 Dec 2026');
    expect(_card(null).moveInLabel, 'Move-in flexible');
  });
}
