import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/broker/broker_briefs_screen.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/roles/seeker_providers.dart';

SeekerMatch _seeker(String id, {int? percent}) {
  return SeekerMatch(
    requirementId: id,
    displayName: 'Seeker $id',
    city: 'Pune',
    localities: const ['Baner'],
    budgetMinInr: 15000,
    budgetMaxInr: 25000,
    roomType: '1bhk',
    seekerKind: 'tenant',
    aboutMe: '',
    profession: '',
    matchPercent: percent,
  );
}

class _Fixed implements SeekerMatchGateway {
  const _Fixed(this.page);

  final SeekerMatchPage page;

  @override
  Future<SeekerMatchPage> load() async => page;
}

void main() {
  testWidgets('a brief shows the database score, or no percent at all', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          seekerMatchGatewayProvider.overrideWithValue(
            _Fixed(
              SeekerMatchPage(
                seekers: [_seeker('scored', percent: 40), _seeker('none')],
                basis: '',
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const BrokerBriefsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('broker-brief-fit-scored')), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.byKey(const Key('broker-brief-fit-none')), findsNothing);
    expect(find.text('0%'), findsNothing);
  });

  testWidgets('a fresh broker with no briefs sees the canvas empty page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          seekerMatchGatewayProvider.overrideWithValue(
            const _Fixed(SeekerMatchPage(seekers: [], basis: '')),
          ),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const BrokerBriefsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('broker-briefs-empty')), findsOneWidget);
    expect(find.text('Add my areas'), findsOneWidget);
    expect(find.text('Manage listings'), findsNothing);
    expect(find.byKey(const Key('broker-briefs-listings')), findsNothing);
  });
}
