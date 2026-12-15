import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:photogps/main.dart';
import 'package:photogps/ui/stamp_painter.dart';

void main() {
  testWidgets('app starts', (tester) async {
    await tester.pumpWidget(const PhotoGpsApp());
    expect(find.text('GPS Stamp Foto'), findsOneWidget);
    expect(find.text('Lokasi'), findsOneWidget);
    await tester.tap(find.text('Waktu'));
    await tester.pumpAndSettle();
    expect(find.text('Tanggal & jam'), findsOneWidget);
  });

  testWidgets('render stamp', (tester) async {
    await tester.runAsync(() async {
      // foto sintetis 1080x1920
      final pr = ui.PictureRecorder();
      ui.Canvas(pr).drawRect(const ui.Rect.fromLTWH(0, 0, 1080, 1920), ui.Paint()..color = const ui.Color(0xFF6A8CAF));
      final photo = await pr.endRecording().toImage(1080, 1920);
      final d = StampData(
        photo: photo,
        miniMap: null,
        lat: -3.042463,
        lng: 104.73548,
        address: 'Pakjo Ujung, Kec. Ilir Barat I, Kota Palembang, Sumatera Selatan 30259, Indonesia',
        dateText: '15/12/2026',
        timeText: '16:03',
        sizePct: 100,
        opacityPct: 45,
      );
      final rec = ui.PictureRecorder();
      paintStamp(ui.Canvas(rec), d);
      final out = d.outSize;
      final im = await rec.endRecording().toImage(out.width.toInt(), out.height.toInt());
      expect(im.width, 1080);
      expect(im.height, 1920);
      final png = await im.toByteData(format: ui.ImageByteFormat.png);
      expect(png!.lengthInBytes, greaterThan(0));
    });
  });
}
