import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show NavigationDestination, BoxFit;
import 'package:photogps/main.dart';
import 'package:photogps/ui/stamp_painter.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('app starts', (tester) async {
    tester.view.physicalSize = const ui.Size(412 * 2.625, 915 * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PhotoGpsApp());
    await tester.pump();
    expect(find.text('PhotoGPS'), findsOneWidget);
    expect(find.text('Stempel lokasi ke foto'), findsOneWidget);
    await tester.tap(find.text('Ketuk untuk ubah tanggal & jam'));
    await settle(tester);
    expect(find.text('Tanggal & jam'), findsOneWidget);
    await tester.tap(find.text('Selesai'));
    await settle(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Galeri'));
    await settle(tester);
    // judul AppBar Galeri + label navigasi (path_provider tidak tersedia di test)
    expect(find.text('Galeri'), findsNWidgets(2));
  });

  testWidgets('render stamp', (tester) async {
    await tester.runAsync(() async {
      // foto sintetis 1080x1920
      final pr = ui.PictureRecorder();
      ui.Canvas(pr).drawRect(const ui.Rect.fromLTWH(0, 0, 1080, 1920), ui.Paint()..color = const ui.Color(0xFF6A8CAF));
      final photo = await pr.endRecording().toImage(1080, 1920);
      // peta mini sintetis: kotak-kotak
      final mr = ui.PictureRecorder();
      final mc = ui.Canvas(mr);
      for (var i = 0; i < 6; i++) {
        for (var j = 0; j < 6; j++) {
          mc.drawRect(
            ui.Rect.fromLTWH(i * 100.0, j * 100.0, 100, 100),
            ui.Paint()..color = (i + j).isEven ? const ui.Color(0xFF4CAF50) : const ui.Color(0xFFFFEB3B),
          );
        }
      }
      final mini = await mr.endRecording().toImage(600, 600);
      final d = StampData(
        photo: photo,
        miniMap: mini,
        lat: -3.042463,
        lng: 104.73548,
        address: 'Pakjo Ujung, Kec. Ilir Barat I, Kota Palembang, Sumatera Selatan 30259, Indonesia',
        dateText: '15/12/2026',
        timeText: '16:03',
        sizePct: 100,
        opacityPct: 45,
        canvas: const ui.Size(1536, 2048),
        fit: BoxFit.contain,
      );
      final rec = ui.PictureRecorder();
      paintStamp(ui.Canvas(rec), d);
      final out = d.outSize;
      final im = await rec.endRecording().toImage(out.width.toInt(), out.height.toInt());
      expect(im.width, 1536);
      expect(im.height, 2048);
      final png = await im.toByteData(format: ui.ImageByteFormat.png);
      expect(png!.lengthInBytes, greaterThan(0));
      final outPath = Platform.environment['STAMP_OUT'];
      if (outPath != null) {
        File(outPath).writeAsBytesSync(png.buffer.asUint8List());
      }
    });
  });
}
