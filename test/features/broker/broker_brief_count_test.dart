import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/broker/broker_brief_count.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/roles/seeker_providers.dart';

SeekerMatch _seeker(String id) {
  return SeekerMatch(
    requirementId: id,
    displayName: 'Seeker $id',
    city: 'Ahmedabad',
    localities: const ['Gurukul'],
    budgetMinInr: 10000,
    budgetMaxInr: 16000,
    roomType: '1bhk',
    seekerKind: 'tenant',
    aboutMe: '',
    profession: '',
    matchPercent: null,
  );
}

class _Fixed implements SeekerMatchGateway {
  const _Fixed(this.page);

  final SeekerMatchPage page;

  @override
  Future<SeekerMatchPage> load() async => page;
}

class _Broken implements SeekerMatchGateway {
  @override
  Future<SeekerMatchPage> load() async => throw StateError('offline');
}

void main() {
  test('the desk briefs count equals the briefs list length', () async {
    final container = ProviderContainer(
      overrides: [
        seekerMatchGatewayProvider.overrideWithValue(
          _Fixed(SeekerMatchPage(seekers: [_seeker('a')], basis: '')),
        ),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(brokerBriefCountProvider, (_, _) {});
    addTearDown(sub.close);

    expect(await container.read(brokerBriefCountProvider.future), 1);
  });

  test('no number when the briefs cannot load', () async {
    final container = ProviderContainer(
      overrides: [seekerMatchGatewayProvider.overrideWithValue(_Broken())],
    );
    addTearDown(container.dispose);
    final sub = container.listen(brokerBriefCountProvider, (_, _) {});
    addTearDown(sub.close);

    expect(await container.read(brokerBriefCountProvider.future), isNull);
  });
}
