import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/maps/domain/geo.dart';

void main() {
  test('a Pune area typed by an Ahmedabad account becomes Pune', () {
    expect(cityForLocality('Kothrud', 'Ahmedabad'), 'Pune');
    expect(cityForLocality('  kothrud ', ''), 'Pune');
  });

  test('a matching or unknown area keeps the city', () {
    expect(cityForLocality('Kothrud', 'Pune'), 'Pune');
    expect(cityForLocality('Satellite', 'Ahmedabad'), 'Ahmedabad');
    expect(cityForLocality('Some new lane', 'Ahmedabad'), 'Ahmedabad');
    expect(cityForLocality('', 'Ahmedabad'), 'Ahmedabad');
  });
}
