import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/fit/gender_tie_order.dart';

class _Row {
  const _Row(this.id, this.gender);
  final String id;
  final String gender;
}

void main() {
  test(
    'equal engine scores put the preferred gender first and stay stable',
    () {
      const rows = [
        _Row('man-1', 'man'),
        _Row('woman-1', 'woman'),
        _Row('man-2', 'man'),
        _Row('woman-2', 'woman'),
      ];
      final ordered = stableEngineGenderOrder(
        items: rows,
        engineScore: (_) => 80,
        genderRank: (row) => genderTieRank(
          preference: 'women',
          ownGender: 'man',
          personGender: row.gender,
        ),
      );
      expect(ordered.map((row) => row.id), [
        'woman-1',
        'woman-2',
        'man-1',
        'man-2',
      ]);
    },
  );

  test('preference any uses the viewer own gender on ties', () {
    const rows = [_Row('man', 'man'), _Row('woman', 'woman')];
    final ordered = stableEngineGenderOrder(
      items: rows,
      engineScore: (_) => 70,
      genderRank: (row) => genderTieRank(
        preference: 'any',
        ownGender: 'woman',
        personGender: row.gender,
      ),
    );
    expect(ordered.map((row) => row.id), ['woman', 'man']);
  });

  test('different engine scores keep score order ahead of gender', () {
    const rows = [_Row('woman', 'woman'), _Row('man', 'man')];
    final scores = {'woman': 60, 'man': 90};
    final ordered = stableEngineGenderOrder(
      items: rows,
      engineScore: (row) => scores[row.id],
      genderRank: (row) => genderTieRank(
        preference: 'women',
        ownGender: 'woman',
        personGender: row.gender,
      ),
    );
    expect(ordered.map((row) => row.id), ['man', 'woman']);
  });

  test('missing engine scores on both sides keep the original order', () {
    const rows = [_Row('man', 'man'), _Row('woman', 'woman')];
    final ordered = stableEngineGenderOrder(
      items: rows,
      engineScore: (_) => null,
      genderRank: (row) => genderTieRank(
        preference: 'women',
        ownGender: 'woman',
        personGender: row.gender,
      ),
    );
    expect(ordered.map((row) => row.id), ['man', 'woman']);
  });
}
