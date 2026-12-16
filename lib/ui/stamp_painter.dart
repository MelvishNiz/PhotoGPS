import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Data yang digambar ke foto.
class StampData {
  final ui.Image photo;
  final ui.Image? miniMap;
  final bool hasLocation;
  final double lat, lng;
  final String address;
  final String dateText;
  final String timeText;
  final double sizePct; // 60..140
  final double opacityPct; // 15..85
  final Size canvas; // ukuran output tetap
  final BoxFit fit; // fill | cover | contain

  const StampData({
    required this.photo,
    required this.miniMap,
    this.hasLocation = true,
    required this.lat,
    required this.lng,
    required this.address,
    required this.dateText,
    required this.timeText,
    required this.sizePct,
    required this.opacityPct,
    required this.canvas,
    required this.fit,
  });

  Size get outSize => canvas;
}

const _shadow = [Shadow(color: Color(0x73000000), blurRadius: 4, offset: Offset(0, 1))];

TextPainter _text(String s, double fs, {double? maxW, TextAlign align = TextAlign.left}) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(color: Colors.white, fontSize: fs, height: 1.2, shadows: _shadow.map((e) => e.scale(fs / 29)).toList()),
    ),
    textAlign: align,
    textDirection: TextDirection.ltr,
  );
  tp.layout(maxWidth: maxW ?? double.infinity);
  return tp;
}

void _calIcon(Canvas c, double x, double y, double s) {
  c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y + s * .12, s, s * .88), Radius.circular(s * .14)),
    Paint()..color = const Color(0xFFF2B632),
  );
  c.drawRRect(
    RRect.fromRectAndCorners(
      Rect.fromLTWH(x, y + s * .12, s, s * .28),
      topLeft: Radius.circular(s * .14),
      topRight: Radius.circular(s * .14),
    ),
    Paint()..color = const Color(0xFFE8452C),
  );
  final w = Paint()..color = Colors.white;
  for (var i = 0; i < 3; i++) {
    for (var j = 0; j < 2; j++) {
      c.drawRect(Rect.fromLTWH(x + s * (.16 + i * .26), y + s * (.5 + j * .2), s * .16, s * .12), w);
    }
  }
  final g = Paint()..color = const Color(0xFF555555);
  c.drawRect(Rect.fromLTWH(x + s * .22, y, s * .1, s * .24), g);
  c.drawRect(Rect.fromLTWH(x + s * .68, y, s * .1, s * .24), g);
}

void _clockIcon(Canvas c, Offset o, double r) {
  c.drawCircle(o, r, Paint()..color = const Color(0xFF3D8BFD));
  c.drawCircle(o, r * .74, Paint()..color = Colors.white);
  final p = Paint()
    ..color = const Color(0xFF222222)
    ..strokeWidth = r * .14
    ..strokeCap = StrokeCap.round;
  c.drawLine(o, o.translate(0, -r * .5), p);
  c.drawLine(o, o.translate(r * .38, r * .1), p);
}

void drawPin(Canvas c, Offset tip, double h) {
  final w = h * .62;
  c.save();
  c.translate(tip.dx, tip.dy - h);
  final path = Path()
    ..moveTo(0, h)
    ..cubicTo(-w * .1, h * .8, -w / 2, h * .55, -w / 2, w / 2)
    ..arcTo(Rect.fromCircle(center: Offset(0, w / 2), radius: w / 2), math.pi, math.pi, false)
    ..cubicTo(w / 2, h * .55, w * .1, h * .8, 0, h)
    ..close();
  c.drawPath(path, Paint()..color = const Color(0xFFE8452C));
  c.drawPath(
    path,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .07,
  );
  c.drawCircle(Offset(0, w / 2), w * .18, Paint()..color = Colors.white);
  c.restore();
}

/// Gambar foto + panel GPS dalam koordinat piksel output.
void paintStamp(Canvas c, StampData d) {
  final out = d.outSize;
  final W = out.width, H = out.height;

  // latar (terlihat di mode contain)
  c.drawRect(Offset.zero & out, Paint()..color = const Color(0xFF111418));
  final imgSize = Size(d.photo.width.toDouble(), d.photo.height.toDouble());
  final fs0 = applyBoxFit(d.fit, imgSize, out);
  final src = Alignment.center.inscribe(fs0.source, Offset.zero & imgSize);
  final dst = Alignment.center.inscribe(fs0.destination, Offset.zero & out);
  c.drawImageRect(d.photo, src, dst, Paint()..filterQuality = FilterQuality.high);

  final s = math.min(W, H * 1.15) / 1000 * (d.sizePct / 100);
  final m = 26 * s;
  final pw = math.min(W - 2 * m, 1000 * s), ph = 250 * s;
  final px = (W - pw) / 2, py = H - m - ph;
  final D = ph - 36 * s;
  final mapX = px + 22 * s, mapY = py + (ph - D) / 2;

  // panel
  c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(px, py, pw, ph), Radius.circular(30 * s)),
    Paint()..color = Color.fromRGBO(20, 22, 26, d.opacityPct / 100),
  );

  // peta mini bulat
  final center = Offset(mapX + D / 2, mapY + D / 2);
  c.save();
  c.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: D / 2)));
  final mapRect = Rect.fromLTWH(mapX, mapY, D, D);
  if (d.miniMap != null && d.hasLocation) {
    final mm = d.miniMap!;
    c.drawImageRect(
      mm,
      Rect.fromLTWH(0, 0, mm.width.toDouble(), mm.height.toDouble()),
      mapRect,
      Paint()..filterQuality = FilterQuality.medium,
    );
  } else {
    c.drawRect(mapRect, Paint()..color = const Color(0xFFE8E4DC));
  }
  c.restore();
  c.drawCircle(
    center,
    D / 2,
    Paint()
      ..color = const Color(0xD9FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * s,
  );
  if (d.hasLocation) drawPin(c, center, D * .26);

  // teks
  final tx = mapX + D + 22 * s, tw = px + pw - 22 * s - tx;
  final row2 = py + ph - 28 * s, row1 = row2 - 54 * s;
  final addrTop = py + 20 * s, addrBot = row1 - 40 * s;

  // alamat: kecilkan font sampai muat
  var fs = 29 * s;
  late TextPainter tp;
  while (true) {
    tp = _text(d.hasLocation ? d.address.trim() : 'Lokasi belum dipilih', fs, maxW: tw, align: TextAlign.center);
    if (tp.height <= addrBot - addrTop + fs * .25 || fs < 14 * s) break;
    fs *= .92;
  }
  // baseline baris pertama di tengah area (meniru versi web)
  final block = tp.height;
  tp.paint(c, Offset(tx + (tw - tp.width) / 2, addrTop + (addrBot - addrTop - block) / 2));

  void centered(String t, double fsz, double cx, double baseline) {
    final p = _text(t, fsz);
    final asc = p.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    p.paint(c, Offset(cx - p.width / 2, baseline - asc));
  }

  centered(d.hasLocation ? 'Lat: ${d.lat.toStringAsFixed(6)}' : 'Lat: -', 28 * s, tx + tw * .25, row1);
  centered(d.hasLocation ? 'Long: ${d.lng.toStringAsFixed(6)}' : 'Long: -', 28 * s, tx + tw * .75, row1);

  final ic = 26 * s;
  void withIcon(double cx, String t, void Function(double x, double y) icon) {
    final p = _text(t, 25 * s);
    final total = ic + 8 * s + p.width, x0 = cx - total / 2;
    final asc = p.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    p.paint(c, Offset(x0 + ic + 8 * s, row2 - asc));
    icon(x0, row2 - ic * .85);
  }

  if (d.dateText.isNotEmpty) withIcon(tx + tw * .25, d.dateText, (x, y) => _calIcon(c, x, y, ic));
  if (d.timeText.isNotEmpty) withIcon(tx + tw * .75, d.timeText, (x, y) => _clockIcon(c, Offset(x + ic / 2, y + ic / 2), ic / 2));
}

/// Pratinjau: stempel yang sama, diskalakan ke ukuran widget.
class StampPainter extends CustomPainter {
  final StampData data;
  StampPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final out = data.outSize;
    canvas.save();
    canvas.scale(size.width / out.width, size.height / out.height);
    paintStamp(canvas, data);
    canvas.restore();
  }

  @override
  bool shouldRepaint(StampPainter old) => true;
}
