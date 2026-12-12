import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/location/city_from_location.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/location_service.dart';
import 'package:homizi/core/location/maps_transport.dart';

void main() {
  group('cityFromNominatim', () {
    Map<String, Object?> address(Map<String, String> parts) => {
      'address': parts,
    };

    test('Ahmedabad comes from the district when no city is given', () {
      expect(
        cityFromNominatim(
          address({
            'county': 'SabarmatiTaluka',
            'state_district': 'Ahmedabad',
            'state': 'Gujarat',
          }),
        ),
        'Ahmedabad',
      );
    });

    test('a suburb town does not beat the district city', () {
      expect(
        cityFromNominatim(
          address({
            'town': 'Khadki',
            'county': 'Pune City Subdistrict',
            'state_district': 'Pune',
          }),
        ),
        'Pune',
      );
    });

    test('a named city wins, and New Delhi is the catalogue Delhi', () {
      expect(
        cityFromNominatim(
          address({'city': 'Gandhinagar', 'state_district': 'Gandhinagar'}),
        ),
        'Gandhinagar',
      );
      expect(
        cityFromNominatim(
          address({'city': 'New Delhi', 'state_district': 'New Delhi'}),
        ),
        'Delhi',
      );
    });

    test('a district suffix is dropped, and Navi Mumbai stays itself', () {
      expect(
        cityFromNominatim(address({'state_district': 'Bengaluru Urban'})),
        'Bengaluru',
      );
      expect(
        cityFromNominatim(address({'city': 'Navi Mumbai'})),
        'Navi Mumbai',
      );
      expect(
        cityFromNominatim(address({'state_district': 'Nashik District'})),
        'Nashik',
      );
    });

    test('nothing usable gives an empty name', () {
      expect(cityFromNominatim(const {}), '');
      expect(cityFromNominatim(address({'state': 'Gujarat'})), '');
    });
  });

  group('readCityFromLocation', () {
    const fix = GeoFix(latitude: 23.0225, longitude: 72.5714);

    test('a refused location is notAllowed and nothing is looked up', () async {
      final transport = _Transport();
      final result = await readCityFromLocation(
        _Location(fix: null),
        fallbackTransport: transport,
      );
      expect(result.status, CityFromLocationStatus.notAllowed);
      expect(transport.calls, isEmpty);
    });

    test('Google names the city when the key works', () async {
      final transport = _Transport();
      final result = await readCityFromLocation(
        _Location(
          fix: fix,
          mapsEnabled: true,
          place: const PlaceSuggestion(label: 'Navrangpura', city: 'Ahmedabad'),
        ),
        fallbackTransport: transport,
      );
      expect(result.status, CityFromLocationStatus.found);
      expect(result.city, 'Ahmedabad');
      expect(transport.calls, isEmpty);
    });

    test('without a key the no-key lookup names the city', () async {
      final transport = _Transport(
        body: '{"address":{"state_district":"Ahmedabad","county":"X Taluka"}}',
      );
      final result = await readCityFromLocation(
        _Location(fix: fix),
        fallbackTransport: transport,
      );
      expect(result.status, CityFromLocationStatus.found);
      expect(result.city, 'Ahmedabad');
      expect(transport.calls, hasLength(1));
      final query = transport.calls.single.queryParameters;
      // About a kilometre is sent, never the exact point.
      expect(query['lat'], '23.02');
      expect(query['lon'], '72.57');
    });

    test('when Google cannot name it the no-key lookup is tried', () async {
      final transport = _Transport(body: '{"address":{"city":"Surat"}}');
      final result = await readCityFromLocation(
        _Location(fix: fix, mapsEnabled: true),
        fallbackTransport: transport,
      );
      expect(result.city, 'Surat');
    });

    test('a failed lookup is notNamed, not a crash', () async {
      final result = await readCityFromLocation(
        _Location(fix: fix),
        fallbackTransport: _Transport(status: 503),
      );
      expect(result.status, CityFromLocationStatus.notNamed);
      expect(result.city, isEmpty);
    });
  });
}

class _Transport implements MapsTransport {
  _Transport({this.status = 200, this.body = '{}'});

  final int status;
  final String body;
  final calls = <Uri>[];

  @override
  Future<MapsHttpResponse> send({
    required String method,
    required Uri uri,
    Map<String, String> headers = const {},
    String? body,
  }) async {
    calls.add(uri);
    return MapsHttpResponse(status: status, body: this.body);
  }
}

class _Location implements LocationService {
  _Location({required this.fix, this.mapsEnabled = false, this.place});

  final GeoFix? fix;
  final PlaceSuggestion? place;

  @override
  final bool mapsEnabled;

  @override
  Future<GeoFix?> currentPosition() async => fix;

  @override
  Future<PlaceSuggestion?> reverseGeocode(GeoFix point) async => place;

  @override
  Never noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
