/// Open Location Code (Plus Code) - algoritma publik Google, tanpa API.
/// Menghasilkan kode 11 digit, mis. "6P5GXP5Q+247".
const _alphabet = '23456789CFGHJMPQRVWX';

String encodePlusCode(double lat, double lng) {
  lat = lat.clamp(-90.0, 90.0 - 1e-10);
  lng = ((lng + 180) % 360 + 360) % 360 - 180;
  // presisi akhir: 0.000025 derajat lat, 0.00003125 derajat lng
  var latInt = ((lat + 90) * 40000).floor();
  var lngInt = ((lng + 180) * 32000).floor();
  // digit ke-11 (grid 4x5)
  final grid = _alphabet[(latInt % 5) * 4 + (lngInt % 4)];
  latInt ~/= 5;
  lngInt ~/= 4;
  final pairs = List.filled(10, '');
  for (var i = 4; i >= 0; i--) {
    pairs[i * 2] = _alphabet[latInt % 20];
    pairs[i * 2 + 1] = _alphabet[lngInt % 20];
    latInt ~/= 20;
    lngInt ~/= 20;
  }
  final code = pairs.join();
  return '${code.substring(0, 8)}+${code.substring(8)}$grid';
}

/// Versi pendek seperti di Google Maps (tanpa 4 digit wilayah), mis. "XP5Q+247".
String shortPlusCode(double lat, double lng) => encodePlusCode(lat, lng).substring(4);
