import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Galeri di dalam aplikasi: foto hasil stempel disimpan di folder app.
class GalleryStore extends ChangeNotifier {
  List<File> files = [];
  final Map<String, DateTime> _dates = {};
  bool loaded = false;

  /// Mode pilih banyak: path yang sedang dipilih.
  final Set<String> selected = {};
  bool get selecting => selected.isNotEmpty;

  DateTime dateOf(File f) => _dates[f.path] ?? DateTime.now();

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/stamped');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<void> load() async {
    try {
      final d = await _dir();
      final list = await d.list().where((e) => e is File && e.path.toLowerCase().endsWith('.jpg')).cast<File>().toList();
      for (final f in list) {
        _dates[f.path] = await f.lastModified();
      }
      list.sort((a, b) => dateOf(b).compareTo(dateOf(a)));
      files = list;
    } catch (_) {
      files = [];
    }
    loaded = true;
    notifyListeners();
  }

  Future<File> add(Uint8List bytes, String name) async {
    final d = await _dir();
    final f = File('${d.path}/${name}_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await f.writeAsBytes(bytes);
    _dates[f.path] = DateTime.now();
    files = [f, ...files];
    notifyListeners();
    return f;
  }

  Future<void> remove(File f) => removeMany([f]);

  Future<void> removeMany(Iterable<File> list) async {
    final paths = list.map((e) => e.path).toSet();
    for (final f in list) {
      try {
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    files = files.where((e) => !paths.contains(e.path)).toList();
    selected.removeAll(paths);
    notifyListeners();
  }

  void toggle(File f) {
    if (!selected.remove(f.path)) selected.add(f.path);
    notifyListeners();
  }

  void selectAll(Iterable<File> list) {
    final paths = list.map((e) => e.path);
    if (paths.every(selected.contains)) {
      selected.removeAll(paths);
    } else {
      selected.addAll(paths);
    }
    notifyListeners();
  }

  void clearSelection() {
    selected.clear();
    notifyListeners();
  }

  List<File> get selectedFiles => files.where((f) => selected.contains(f.path)).toList();

  /// Kelompokkan per hari (terbaru dulu).
  List<(DateTime, List<File>)> get groups {
    final out = <(DateTime, List<File>)>[];
    for (final f in files) {
      final d = dateOf(f);
      final day = DateTime(d.year, d.month, d.day);
      if (out.isEmpty || out.last.$1 != day) {
        out.add((day, [f]));
      } else {
        out.last.$2.add(f);
      }
    }
    return out;
  }
}
