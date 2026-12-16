import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exif/exif.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show BoxFit;

import 'dart:ui' show Size;

import 'package:gal/gal.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import 'services/gallery.dart';
import 'services/geo.dart';
import 'services/tiles.dart';
import 'ui/stamp_painter.dart';

/// Semua state aplikasi di satu tempat.
class StampState extends ChangeNotifier {
  ui.Image? photo;
  String fileName = 'foto';

  // Lokasi default bawaan, dipakai selama pengguna belum menyimpan default
  // sendiri. GPS tidak dipakai otomatis; ganti lewat peta, tombol GPS, atau
  // EXIF foto.
  static const fallbackLat = -3.042463;
  static const fallbackLng = 104.735480;
  static const fallbackAddress =
      'Jl. Putri Dayang Rindu No.1017, Keramasan, Kec. Kertapati, Kota Palembang, Sumatera Selatan 30259, Indonesia, '
      'Kecamatan Kertapati, Sumatera Selatan 30259, Indonesia';

  double lat = fallbackLat;
  double lng = fallbackLng;
  String address = fallbackAddress;

  /// Lokasi default yang sedang berlaku (simpanan pengguna atau bawaan).
  double defLat = fallbackLat;
  double defLng = fallbackLng;
  String defAddress = fallbackAddress;
  bool hasCustomDefault = false;
  bool _touched = false;

  bool get isAtDefault =>
      (lat - defLat).abs() < 1e-7 && (lng - defLng).abs() < 1e-7 && address == defAddress;

  /// true kalau ada lokasi (default sudah terisi).
  bool hasLocation = true;

  /// Sedang mencari lokasi GPS saat aplikasi dibuka.
  bool locating = false;
  DateTime dateTime = DateTime.now();
  String dateFormat = 'dd/MM/yyyy';
  String mapStyle = 'osm'; // osm | sat
  int zoom = 16;
  double sizePct = 100;
  double opacityPct = 45;

  /// Kanvas output tetap; foto menyesuaikan dengan [fit].
  String ratio = '3:4';
  BoxFit fit = BoxFit.cover;
  static const ratios = ['3:4', '9:16', '1:1', '4:3'];
  static const fits = {BoxFit.cover: 'Cover', BoxFit.contain: 'Contain', BoxFit.fill: 'Fill'};

  Size get canvasSize {
    const long = 3072.0;
    final p = ratio.split(':').map(double.parse).toList();
    final w = p[0], h = p[1];
    return w >= h ? Size(long, (long * h / w).roundToDouble()) : Size((long * w / h).roundToDouble(), long);
  }

  ui.Image? miniMap;

  /// Panel tampilan inline terbuka.
  bool styleOpen = false;
  bool busy = false;

  /// Pesan singkat untuk SnackBar.
  final messages = StreamController<String>.broadcast();
  void toast(String m) => messages.add(m);

  /// Dipanggil saat titik berubah dari luar peta (cari, GPS, EXIF, manual),
  /// supaya peta di sheet ikut pindah.
  final moveRequests = StreamController<(double, double)>.broadcast();

  static const dateFormats = {'dd/MM/yyyy': '05/10/2026', 'MM/dd/yyyy': '10/05/2026', 'yyyy-MM-dd': '2026-10-05'};

  String get dateText => DateFormat(dateFormat).format(dateTime);
  String get timeText => DateFormat('HH:mm').format(dateTime);

  StampData? get stampData => photo == null
      ? null
      : StampData(
          photo: photo!,
          miniMap: miniMap,
          hasLocation: hasLocation,
          lat: lat,
          lng: lng,
          address: address,
          dateText: dateText,
          timeText: timeText,
          sizePct: sizePct,
          opacityPct: opacityPct,
          canvas: canvasSize,
          fit: fit,
        );

  final gallery = GalleryStore();

  StampState() {
    _refreshMiniMap();
    gallery.load();
    _loadDefault();
  }

  /* ---------- lokasi default ---------- */
  Future<File> _defFile() async {
    final base = await getApplicationDocumentsDirectory();
    return File('${base.path}/default_location.json');
  }

  Future<void> _loadDefault() async {
    try {
      final f = await _defFile();
      if (!await f.exists()) return;
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      defLat = (m['lat'] as num).toDouble();
      defLng = (m['lng'] as num).toDouble();
      defAddress = m['address'] as String;
      hasCustomDefault = true;
      // Jangan timpa lokasi yang sudah dipilih / diambil dari foto.
      if (!_touched) _applyDefault();
      notifyListeners();
    } catch (_) {
      // file rusak atau penyimpanan tidak tersedia: tetap pakai bawaan
    }
  }

  void _applyDefault() {
    _geoTimer?.cancel();
    _geoSeq++;
    lat = defLat;
    lng = defLng;
    address = defAddress;
    hasLocation = true;
    moveRequests.add((lat, lng));
    _scheduleMiniMap();
  }

  /// Simpan lokasi sekarang sebagai default saat aplikasi dibuka.
  Future<void> saveAsDefault() async {
    defLat = lat;
    defLng = lng;
    defAddress = address;
    hasCustomDefault = true;
    notifyListeners();
    try {
      final f = await _defFile();
      await f.writeAsString(jsonEncode({'lat': lat, 'lng': lng, 'address': address}));
      toast('Lokasi ini jadi default');
    } catch (_) {
      toast('Gagal menyimpan lokasi default');
    }
  }

  /// Pindah ke lokasi default.
  void useDefault() {
    _touched = true;
    _applyDefault();
    notifyListeners();
  }

  /// Hapus default simpanan, kembali ke alamat bawaan.
  Future<void> resetDefault() async {
    defLat = fallbackLat;
    defLng = fallbackLng;
    defAddress = fallbackAddress;
    hasCustomDefault = false;
    _touched = true;
    _applyDefault();
    notifyListeners();
    try {
      final f = await _defFile();
      if (await f.exists()) await f.delete();
      toast('Default dikembalikan ke alamat bawaan');
    } catch (_) {}
  }

  void update(VoidCallback fn) {
    fn();
    notifyListeners();
  }

  /* ---------- lokasi ---------- */
  Timer? _geoTimer, _mapTimer;
  int _geoSeq = 0;

  void setPos(double a, double b, {bool fromMap = false, bool geocode = true}) {
    lat = a;
    lng = b;
    hasLocation = true;
    _touched = true;
    if (!fromMap) moveRequests.add((a, b));
    notifyListeners();
    _scheduleMiniMap();
    if (geocode) {
      _geoTimer?.cancel();
      _geoTimer = Timer(const Duration(milliseconds: 600), fetchAddress);
    }
  }

  Future<void> fetchAddress() async {
    final my = ++_geoSeq;
    try {
      final a = await reverseGeocode(lat, lng);
      if (my != _geoSeq) return;
      address = a;
      notifyListeners();
    } catch (_) {
      if (my == _geoSeq) toast('Gagal mengambil alamat. Isi alamat manual.');
    }
  }

  /// Ambil posisi GPS. [quiet] = tanpa pesan (dipakai saat aplikasi dibuka).
  Future<bool> _gps({bool quiet = false, bool askPermission = true}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!quiet) toast('GPS mati. Nyalakan lokasi di HP.');
        return false;
      }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied && askPermission) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
        if (!quiet) toast('Izin lokasi ditolak.');
        return false;
      }
      if (!quiet) toast('Mencari lokasi Anda…');
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      setPos(pos.latitude, pos.longitude);
      return true;
    } catch (_) {
      if (!quiet) toast('Gagal mengambil lokasi.');
      return false;
    }
  }

  Future<void> useMyLocation() => _gps();

  /* ---------- peta mini ---------- */
  int _mapSeq = 0;
  void _scheduleMiniMap() {
    _mapTimer?.cancel();
    _mapTimer = Timer(const Duration(milliseconds: 300), _refreshMiniMap);
  }

  void setMapStyle(String v) => update(() {
    mapStyle = v;
    _scheduleMiniMap();
  });
  void setZoom(int v) => update(() {
    zoom = v;
    _scheduleMiniMap();
  });

  Future<void> _refreshMiniMap() async {
    final my = ++_mapSeq;
    final r = await renderMiniMap(lat: lat, lng: lng, zoom: zoom, style: mapStyle);
    if (my != _mapSeq) return;
    miniMap = r.image;
    notifyListeners();
    if (r.missing && photo != null) toast('Sebagian peta mini gagal dimuat. Cek internet atau ganti zoom.');
  }

  /* ---------- foto ---------- */
  Future<void> loadPhoto(String path, String name) async {
    final bytes = await File(path).readAsBytes();
    fileName = name.replaceAll(RegExp(r'\.[^.]+$'), '');
    if (fileName.isEmpty) fileName = 'foto';
    // Flutter menerapkan orientasi EXIF saat decode
    final codec = await ui.instantiateImageCodec(bytes);
    photo = (await codec.getNextFrame()).image;
    notifyListeners();
    await _readExif(bytes);
  }

  Future<void> _readExif(Uint8List bytes) async {
    try {
      final t = await readExifFromBytes(bytes);
      final dt = t['EXIF DateTimeOriginal'] ?? t['Image DateTime'];
      if (dt != null) {
        final m = RegExp(r'(\d{4}):(\d{2}):(\d{2}) (\d{2}):(\d{2})').firstMatch(dt.printable);
        if (m != null) {
          dateTime = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!));
          notifyListeners();
        }
      }
      double? coord(String key, String refKey, String neg) {
        final v = t[key]?.values.toList();
        if (v == null || v.length < 3) return null;
        final parts = v.map((e) => e is Ratio ? e.toDouble() : (e as num).toDouble()).toList();
        final dec = parts[0] + parts[1] / 60 + parts[2] / 3600;
        return t[refKey]?.printable.trim().toUpperCase() == neg ? -dec : dec;
      }

      final a = coord('GPS GPSLatitude', 'GPS GPSLatitudeRef', 'S');
      final b = coord('GPS GPSLongitude', 'GPS GPSLongitudeRef', 'W');
      if (a != null && b != null && a.isFinite && b.isFinite && !(a == 0 && b == 0)) {
        setPos(a, b);
        toast('Lokasi diambil dari data foto.');
      }
    } catch (_) {
      // foto tanpa EXIF
    }
  }

  /* ---------- ekspor ---------- */
  Future<Uint8List> renderJpg() async {
    final d = stampData!;
    final out = d.outSize;
    final rec = ui.PictureRecorder();
    paintStamp(ui.Canvas(rec), d);
    final image = await rec.endRecording().toImage(out.width.toInt(), out.height.toInt());
    final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return compute(_encodeJpg, (raw!.buffer.asUint8List(), out.width.toInt(), out.height.toInt()));
  }

  /// Simpan ke galeri aplikasi + galeri HP.
  Future<void> save() => _export((bytes) async {
    await gallery.add(bytes, '${fileName}_gps');
    try {
      if (!await Gal.hasPermission()) await Gal.requestPermission();
      await Gal.putImageBytes(bytes, name: '${fileName}_gps_${DateTime.now().millisecondsSinceEpoch}');
      toast('Tersimpan di Galeri aplikasi dan galeri HP.');
    } catch (_) {
      toast('Tersimpan di Galeri aplikasi.');
    }
  });

  /// Salin foto dari galeri aplikasi ke galeri HP.
  Future<void> copyToDevice(File f) async {
    try {
      if (!await Gal.hasPermission()) await Gal.requestPermission();
      await Gal.putImage(f.path);
      toast('Disalin ke galeri HP.');
    } catch (_) {
      toast('Gagal menyalin ke galeri HP.');
    }
  }

  Future<String> exportFile() async {
    final bytes = await renderJpg();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/${fileName}_gps.jpg');
    await f.writeAsBytes(bytes);
    return f.path;
  }

  Future<void> _export(Future<void> Function(Uint8List) fn) async {
    if (photo == null || busy) return;
    busy = true;
    notifyListeners();
    try {
      await fn(await renderJpg());
    } catch (e) {
      toast('Gagal menyimpan: $e');
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void setBusy(bool v) => update(() => busy = v);
}

Uint8List _encodeJpg((Uint8List, int, int) a) {
  final (rgba, w, h) = a;
  final im = img.Image.fromBytes(width: w, height: h, bytes: rgba.buffer, numChannels: 4, order: img.ChannelOrder.rgba);
  return img.encodeJpg(im, quality: 92);
}
