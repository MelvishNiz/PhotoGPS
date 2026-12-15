import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../state.dart';
import 'theme.dart';

/* =================== Tab Galeri =================== */

class GalleryPage extends StatelessWidget {
  final StampState st;
  const GalleryPage({super.key, required this.st});

  @override
  Widget build(BuildContext context) {
    final g = st.gallery;
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: const Text('Galeri', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
          actions: [
            if (g.files.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text('${g.files.length} foto', style: const TextStyle(color: C.mute)),
                ),
              ),
          ],
        ),
        body: !g.loaded
            ? const Center(child: CircularProgressIndicator())
            : g.files.isEmpty
            ? const _Empty()
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 3 / 4,
                ),
                itemCount: g.files.length,
                itemBuilder: (context, i) {
                  final f = g.files[i];
                  return GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ViewerPage(st: st, initial: i),
                      ),
                    ),
                    child: Hero(
                      tag: f.path,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(f, fit: BoxFit.cover, cacheWidth: 360, gaplessPlayback: true),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.photo_library_outlined, size: 64, color: C.line),
          SizedBox(height: 12),
          Text('Belum ada foto', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          SizedBox(height: 4),
          Text(
            'Foto yang kamu simpan dari tab Buat\nakan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: C.mute),
          ),
        ],
      ),
    ),
  );
}

/* =================== Lihat foto =================== */

class ViewerPage extends StatefulWidget {
  final StampState st;
  final int initial;
  const ViewerPage({super.key, required this.st, required this.initial});

  @override
  State<ViewerPage> createState() => _ViewerPageState();
}

class _ViewerPageState extends State<ViewerPage> {
  late final PageController pc = PageController(initialPage: widget.initial);
  late int index = widget.initial;

  List<File> get files => widget.st.gallery.files;

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus foto?'),
        content: const Text('Foto dihapus dari Galeri aplikasi. Salinan di galeri HP tidak ikut terhapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.st.gallery.remove(files[index]);
    if (!mounted) return;
    if (files.isEmpty) {
      Navigator.pop(context);
    } else {
      setState(() => index = index.clamp(0, files.length - 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox();
    final f = files[index.clamp(0, files.length - 1)];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${index + 1} / ${files.length}', style: const TextStyle(fontSize: 16)),
      ),
      body: PageView.builder(
        controller: pc,
        itemCount: files.length,
        onPageChanged: (i) => setState(() => index = i),
        itemBuilder: (_, i) => InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Hero(tag: files[i].path, child: Image.file(files[i])),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        color: Colors.black,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _Action(
                  icon: Icons.ios_share,
                  label: 'Bagikan',
                  onTap: () => SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/jpeg')])),
                ),
                _Action(icon: Icons.download_rounded, label: 'Ke galeri HP', onTap: () => widget.st.copyToDevice(f)),
                _Action(icon: Icons.delete_outline, label: 'Hapus', onTap: _delete),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Action({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ],
      ),
    ),
  );
}
