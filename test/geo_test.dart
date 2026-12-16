import 'package:flutter_test/flutter_test.dart';
import 'package:photogps/services/geo.dart';
import 'package:photogps/services/plus_code.dart';

void main() {
  test('plus code sesuai Google', () {
    // nilai acuan dari library resmi open-location-code: 6P86XP5P+259
    expect(shortPlusCode(-3.042463, 104.73548), 'XP5P+259');
    expect(encodePlusCode(-3.042463, 104.73548), '6P86XP5P+259');
  });

  test('alamat lengkap', () {
    final a = {
      'road': 'Jalan Putri Dayang Rindu',
      'house_number': '1017',
      'village': 'Keramasan',
      'city_district': 'Kertapati',
      'city': 'Palembang',
      'state': 'Sumatera Selatan',
      'postcode': '30259',
      'country': 'Indonesia',
      'country_code': 'id',
    };
    expect(
      formatAddr(a),
      'Jl. Putri Dayang Rindu No.1017, Keramasan, Kec. Kertapati, Kota Palembang, Sumatera Selatan 30259, Indonesia',
    );
    a.remove('road');
    expect(formatAddr(a, lat: -3.042463, lng: 104.73548), startsWith('XP5P+259, Keramasan'));
  });
}
