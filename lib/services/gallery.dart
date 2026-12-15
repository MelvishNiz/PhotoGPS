import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Galeri di dalam aplikasi: foto hasil stempel disimpan di folder app.
class GalleryStore extends ChangeNotifier {
  List<File> files = [];
  bool loaded = false;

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
      list.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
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
    files = [f, ...files];
    notifyListeners();
    return f;
  }

  Future<void> remove(File f) async {
    if (await f.exists()) await f.delete();
    files = files.where((e) => e.path != f.path).toList();
    notifyListeners();
  }
}
