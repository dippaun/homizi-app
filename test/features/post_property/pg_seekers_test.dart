import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/features/auth/login_screen.dart';
import 'package:homizi/features/post_property/pg_seekers.dart';
import 'package:homizi/features/shell/role_nav.dart';

void main() {
  test('PG seekers are people who asked for a PG or a shared room', () {
    expect(
      requirementWantsPg({
        'property_types': ['apartment'],
        'room_type': ['2bhk'],
      }),
      isFalse,
    );
    expect(
      requirementWantsPg({
        'property_types': ['pg', 'apartment'],
      }),
      isTrue,
    );
    expect(
      requirementWantsPg({
        'room_type': ['shared'],
      }),
      isTrue,
    );
    final seeker = pgSeekerFromRows(
      requirement: {
        'city': 'Pune',
        'budget_min_inr': 8000,
        'budget_max_inr': 12000,
        'property_types': ['pg'],
      },
      profile: {
        'user_id': '11111111-1111-4111-8111-111111111111',
        'display_name': 'Meera N.',
      },
    );
    expect(seeker?.name, 'Meera N.');
    expect(seeker?.city, 'Pune');
    expect(seeker?.looking, contains('PG'));
  });

  test('PG seekers come from the server list, PG and shared room only', () {
    const me = '99999999-9999-4999-8999-999999999999';
    const meera = '11111111-1111-4111-8111-111111111111';
    const arjun = '22222222-2222-4222-8222-222222222222';
    final rows = <dynamic>[
      {
        'user_id': meera,
        'display_name': 'Meera N.',
        'city': 'Pune',
        'budget_max_inr': 12000,
        'property_types': ['pg'],
        'room_type': <String>[],
      },
      // The same person twice shows once.
      {
        'user_id': meera,
        'display_name': 'Meera N.',
        'city': 'Pune',
        'property_types': ['pg'],
      },
      // A whole-flat seeker is not a PG seeker.
      {
        'user_id': arjun,
        'display_name': 'Arjun K.',
        'city': 'Pune',
        'property_types': ['entire_home'],
      },
      // Never the signed-in person, never a row without a real id.
      {
        'user_id': me,
        'display_name': 'Me',
        'property_types': ['shared_room'],
      },
      {
        'user_id': 'not-an-id',
        'display_name': 'X',
        'property_types': ['pg'],
      },
      'not a row',
    ];
    final seekers = pgSeekersFromHostRows(rows, self: me);
    expect(seekers.map((s) => s.userId), [meera]);
    expect(seekers.single.name, 'Meera N.');
    expect(seekers.single.city, 'Pune');
    expect(seekers.single.budget, contains('12,000'));
  });

  test('the PG seekers screen never reads the seeker table directly', () {
    final source = File(
      'lib/features/post_property/pg_seekers.dart',
    ).readAsStringSync();
    expect(source, isNot(contains("from('tenant_brief')")));
    expect(source, contains("'host_live_seekers'"));
  });

  test('a PG owner has five tabs', () {
    final tabs = pgOwnerDestinations.map((item) => item.label).toList();
    expect(tabs, ['Home', 'My PG', 'Enquiries', 'Chats', 'Profile']);
    expect(pgOwnerDestinations.last.path, '/profile');
  });

  test('staging tools stay off a release build', () {
    const staging = AppConfig(
      environment: AppEnvironment.staging,
      supabaseUrl: 'https://example.supabase.co',
      supabaseAnonKey: 'public',
      policyVersion: '2026-10-11-draft',
    );
    const production = AppConfig(
      environment: AppEnvironment.prod,
      supabaseUrl: 'https://example.supabase.co',
      supabaseAnonKey: 'public',
      policyVersion: '2026-10-11-draft',
    );
    expect(showStagingTools(staging, release: true), isFalse);
    expect(showStagingTools(production), isFalse);
    expect(showStagingTools(staging), isTrue);
  });
}
