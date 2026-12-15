import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../state.dart';
import 'theme.dart';

/* =================== Tab Galeri =================== */

class GalleryPage extends StatelessWidget {
  final StampState st;
  const GalleryPage({super.key, required this.st});

  static const _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

  static String dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(d).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    final base = '${d.day} ${_months[d.month - 1]}';
    if (diff < 7) return '${_days[d.weekday - 1]}, $base';
    return d.year == now.year ? base : '$base ${d.year}';
  }

  Future<void> _deleteSelected(BuildContext context) async {
    final g = st.gallery;
    final n = g.selected.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Hapus $n foto?'),
        content: const Text('Foto dihapus dari Galeri aplikasi. Salinan di galeri HP tidak ikut terhapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) {
      await g.removeMany(g.selectedFiles);
      st.toast('$n foto dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = st.gallery;
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) {
        final selecting = g.selecting;
        return Scaffold(
          appBar: selecting
              ? AppBar(
                  backgroundColor: C.brandSoft,
                  surfaceTintColor: C.brandSoft,
                  leading: IconButton(tooltip: 'Batal', icon: const Icon(Icons.close), onPressed: g.clearSelection),
                  title: Text('${g.selected.length} dipilih', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  actions: [
                    IconButton(tooltip: 'Pilih semua', icon: const Icon(Icons.select_all), onPressed: () => g.selectAll(g.files)),
                    IconButton(
                      tooltip: 'Bagikan',
                      icon: const Icon(Icons.ios_share),
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(files: [for (final f in g.selectedFiles) XFile(f.path, mimeType: 'image/jpeg')]),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hapus',
                      icon: const Icon(Icons.delete_outline, color: C.brand),
                      onPressed: () => _deleteSelected(context),
                    ),
                  ],
                )
              : AppBar(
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
              : CustomScrollView(
                  slivers: [
                    for (final (day, items) in g.groups) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 8, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(dayLabel(day), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                              ),
                              if (selecting)
                                TextButton(
                                  onPressed: () => g.selectAll(items),
                                  child: Text(items.every((f) => g.selected.contains(f.path)) ? 'Batal pilih' : 'Pilih semua'),
                                ),
                            ],
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        sliver: SliverGrid.builder(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 2,
                            crossAxisSpacing: 2,
                          ),
                          itemCount: items.length,
                          itemBuilder: (context, i) => _Thumb(
                            file: items[i],
                            selecting: selecting,
                            selected: g.selected.contains(items[i].path),
                            onTap: () {
                              if (selecting) {
                                g.toggle(items[i]);
                              } else {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ViewerPage(st: st, initial: g.files.indexOf(items[i])),
                                  ),
                                );
                              }
                            },
                            onLongPress: () => g.toggle(items[i]),
                          ),
                        ),
                      ),
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
        );
      },
    );
  }
}

class _Thumb extends StatelessWidget {
  final File file;
  final bool selecting, selected;
  final VoidCallback onTap, onLongPress;
  const _Thumb({
    required this.file,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    onLongPress: onLongPress,
    child: Stack(
      fit: StackFit.expand,
      children: [
        AnimatedPadding(
          duration: const Duration(milliseconds: 120),
          padding: EdgeInsets.all(selected ? 10 : 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(selected ? 10 : 0),
            child: Hero(
              tag: file.path,
              child: Image.file(file, fit: BoxFit.cover, cacheWidth: 360, gaplessPlayback: true),
            ),
          ),
        ),
        if (selecting)
          Positioned(
            top: 6,
            left: 6,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? C.brand : Colors.black26,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: selected ? const Icon(Icons.check, size: 15, color: Colors.white) : null,
            ),
          ),
      ],
    ),
  );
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
