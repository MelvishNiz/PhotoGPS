import 'dart:convert';

import 'package:http/http.dart' as http;

/// Nominatim (OpenStreetMap) - tanpa API key. Wajib kirim User-Agent.
const userAgent = 'PhotoGPS/1.0 (Android; github.com/MelvishNiz/PhotoGPS)';
const _base = 'nominatim.openstreetmap.org';

class Place {
  final String name;
  final double lat;
  final double lng;
  const Place(this.name, this.lat, this.lng);
}

String formatAddr(Map<String, dynamic> a) {
  String pick(List<String> keys) {
    for (final k in keys) {
      final v = a[k];
      if (v is String && v.isNotEmpty) return v;
    }
    return '';
  }

  final area = pick(['neighbourhood', 'quarter', 'suburb', 'village', 'hamlet', 'road']);
  var kec = pick(['city_district', 'district', 'subdistrict']);
  if (kec.isNotEmpty && !RegExp(r'^(kec|kecamatan)', caseSensitive: false).hasMatch(kec)) {
    kec = 'Kec. $kec';
  }
  var city = pick(['city', 'town', 'municipality', 'county', 'regency']);
  if (city.isNotEmpty && a['country_code'] == 'id' && !RegExp(r'^(kota|kab)', caseSensitive: false).hasMatch(city)) {
    city = (a['city'] != null ? 'Kota ' : 'Kab. ') + city;
  }
  final prov = [a['state'], a['postcode']].whereType<String>().where((s) => s.isNotEmpty).join(' ');
  final parts = <String>[];
  for (final p in [area, kec, city, prov, (a['country'] ?? '') as String]) {
    if (p.isNotEmpty && !parts.contains(p)) parts.add(p);
  }
  return parts.join(', ');
}

Future<String> reverseGeocode(double lat, double lng) async {
  final uri = Uri.https(_base, '/reverse', {
    'format': 'jsonv2',
    'addressdetails': '1',
    'accept-language': 'id',
    'lat': '$lat',
    'lon': '$lng',
  });
  final r = await http.get(uri, headers: {'User-Agent': userAgent}).timeout(const Duration(seconds: 15));
  final j = jsonDecode(r.body) as Map<String, dynamic>;
  final addr = j['address'];
  if (addr is Map<String, dynamic>) return formatAddr(addr);
  return (j['display_name'] ?? '') as String;
}

Future<List<Place>> searchPlace(String q) async {
  final uri = Uri.https(_base, '/search', {
    'format': 'jsonv2',
    'limit': '6',
    'accept-language': 'id',
    'q': q,
  });
  final r = await http.get(uri, headers: {'User-Agent': userAgent}).timeout(const Duration(seconds: 15));
  final list = jsonDecode(r.body) as List;
  return [
    for (final it in list)
      Place(it['display_name'] as String, double.parse(it['lat'] as String), double.parse(it['lon'] as String)),
  ];
}
