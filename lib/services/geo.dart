import 'dart:convert';

import 'package:http/http.dart' as http;

import 'plus_code.dart';

/// Nominatim (OpenStreetMap) - tanpa API key. Wajib kirim User-Agent.
const userAgent = 'PhotoGPS/1.0 (Android; github.com/MelvishNiz/PhotoGPS)';
const _base = 'nominatim.openstreetmap.org';

class Place {
  final String name;
  final double lat;
  final double lng;
  const Place(this.name, this.lat, this.lng);
}

/// Alamat lengkap ala Google Maps:
/// "Jl. X No.1, Kelurahan, Kec. Y, Kota Z, Provinsi 12345, Indonesia".
/// Kalau tidak ada nama jalan, diawali Plus Code (mis. "XP5Q+247").
String formatAddr(Map<String, dynamic> a, {String? name, double? lat, double? lng}) {
  String pick(List<String> keys) {
    for (final k in keys) {
      final v = a[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return '';
  }

  // jalan + nomor
  var road = pick(['road', 'pedestrian', 'footway', 'path', 'residential']);
  road = road.replaceFirst(RegExp(r'^Jalan\s+', caseSensitive: false), 'Jl. ');
  final no = pick(['house_number']);
  if (road.isNotEmpty && no.isNotEmpty) road = '$road No.$no';

  final rt = pick(['neighbourhood', 'hamlet', 'quarter']);
  final kel = pick(['village', 'suburb', 'town_district']);
  var kec = pick(['city_district', 'district', 'subdistrict', 'municipality']);
  if (kec.isNotEmpty && !RegExp(r'^(kec|kecamatan)', caseSensitive: false).hasMatch(kec)) {
    kec = 'Kec. $kec';
  }
  kec = kec.replaceFirst(RegExp(r'^Kecamatan\s+', caseSensitive: false), 'Kec. ');
  var city = pick(['city', 'town', 'county', 'regency']);
  if (city.isNotEmpty && a['country_code'] == 'id' && !RegExp(r'^(kota|kab)', caseSensitive: false).hasMatch(city)) {
    city = (a['city'] != null ? 'Kota ' : 'Kab. ') + city;
  }
  city = city.replaceFirst(RegExp(r'^Kabupaten\s+', caseSensitive: false), 'Kab. ');
  final prov = [a['state'], a['postcode']].whereType<String>().where((s) => s.isNotEmpty).join(' ');

  final parts = <String>[];
  void add(String p) {
    if (p.isNotEmpty && !parts.any((x) => x.toLowerCase() == p.toLowerCase())) parts.add(p);
  }

  if (name != null && name.trim().isNotEmpty && name.trim() != road) add(name.trim());
  if (road.isNotEmpty) {
    add(road);
  } else if (lat != null && lng != null) {
    add(shortPlusCode(lat, lng));
  }
  for (final p in [
    rt,
    kel,
    kec,
    city,
    prov,
    pick(['country']),
  ]) {
    add(p);
  }
  return parts.join(', ');
}

Future<String> reverseGeocode(double lat, double lng) async {
  final uri = Uri.https(_base, '/reverse', {
    'format': 'jsonv2',
    'addressdetails': '1',
    'zoom': '18', // sedetail mungkin (bangunan/jalan)
    'accept-language': 'id',
    'lat': '$lat',
    'lon': '$lng',
  });
  final r = await http.get(uri, headers: {'User-Agent': userAgent}).timeout(const Duration(seconds: 15));
  final j = jsonDecode(r.body) as Map<String, dynamic>;
  final addr = j['address'];
  if (addr is Map<String, dynamic>) {
    // nama tempat hanya untuk fasilitas (sekolah, kantor, toko, dll.)
    final cat = j['category'] ?? j['class'];
    final named = const {'amenity', 'building', 'shop', 'office', 'tourism', 'leisure', 'healthcare'}.contains(cat);
    return formatAddr(addr, name: named ? j['name'] as String? : null, lat: lat, lng: lng);
  }
  return (j['display_name'] ?? shortPlusCode(lat, lng)) as String;
}

Future<List<Place>> searchPlace(String q) async {
  final uri = Uri.https(_base, '/search', {'format': 'jsonv2', 'limit': '6', 'accept-language': 'id', 'q': q});
  final r = await http.get(uri, headers: {'User-Agent': userAgent}).timeout(const Duration(seconds: 15));
  final list = jsonDecode(r.body) as List;
  return [
    for (final it in list)
      Place(it['display_name'] as String, double.parse(it['lat'] as String), double.parse(it['lon'] as String)),
  ];
}
