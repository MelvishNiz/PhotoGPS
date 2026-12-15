import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;

import 'geo.dart' show userAgent;

const osmUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const satUrl = 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

final _cache = <String, Future<ui.Image?>>{};

Future<ui.Image?> _tile(String style, int z, int x, int y) {
  final n = 1 << z;
  x = ((x % n) + n) % n;
  if (y < 0 || y >= n) return Future.value(null);
  final key = '$style/$z/$x/$y';
  return _cache.putIfAbsent(key, () async {
    try {
      final url = (style == 'sat' ? satUrl : osmUrl)
          .replaceAll('{z}', '$z')
          .replaceAll('{x}', '$x')
          .replaceAll('{y}', '$y');
      final r = await http.get(Uri.parse(url), headers: {'User-Agent': userAgent}).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) throw Exception('tile ${r.statusCode}');
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(r.bodyBytes));
      return (await codec.getNextFrame()).image;
    } catch (_) {
      _cache.remove(key); // coba lagi lain kali
      return null;
    }
  });
}

class MiniMap {
  final ui.Image image;
  final bool missing;
  MiniMap(this.image, this.missing);
}

/// Peta persegi berpusat di lat/lng. 300 px tile terlihat, dirender [size] px.
Future<MiniMap> renderMiniMap({
  required double lat,
  required double lng,
  required int zoom,
  required String style,
  int size = 600,
}) async {
  const span = 300.0;
  final k = size / span;
  final n = math.pow(2, zoom).toDouble();
  final wx = (lng + 180) / 360 * 256 * n;
  final sr = math.sin(lat * math.pi / 180);
  final wy = (0.5 - math.log((1 + sr) / (1 - sr)) / (4 * math.pi)) * 256 * n;
  final x0 = wx - span / 2, y0 = wy - span / 2;

  final jobs = <Future<(ui.Image?, int, int)>>[];
  for (var tx = (x0 / 256).floor(); tx <= ((x0 + span) / 256).floor(); tx++) {
    for (var ty = (y0 / 256).floor(); ty <= ((y0 + span) / 256).floor(); ty++) {
      jobs.add(_tile(style, zoom, tx, ty).then((im) => (im, tx, ty)));
    }
  }
  final tiles = await Future.wait(jobs);

  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  c.drawRect(ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      ui.Paint()..color = style == 'sat' ? const ui.Color(0xFF2D3A2A) : const ui.Color(0xFFE8E4DC));
  var missing = false;
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
  for (final (im, tx, ty) in tiles) {
    if (im == null) {
      missing = true;
      continue;
    }
    c.drawImageRect(
      im,
      const ui.Rect.fromLTWH(0, 0, 256, 256),
      ui.Rect.fromLTWH((tx * 256 - x0) * k, (ty * 256 - y0) * k, 256 * k + 0.5, 256 * k + 0.5),
      paint,
    );
  }
  final img = await rec.endRecording().toImage(size, size);
  return MiniMap(img, missing);
}
