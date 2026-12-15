import 'dart:async';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../state.dart';
import 'sheets.dart';
import 'stamp_painter.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final st = StampState();
  late final StreamSubscription<String> _sub;

  @override
  void initState() {
    super.initState();
    _sub = st.messages.stream.listen((m) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 3)));
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    try {
      final f = await ImagePicker().pickImage(source: src, requestFullMetadata: true);
      if (f != null) await st.loadPhoto(f.path, f.name);
    } catch (e) {
      st.toast('Gagal membuka foto.');
    }
  }

  Future<void> _choosePhoto() async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Pilih dari galeri'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Ambil foto dengan kamera'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (src != null) await _pick(src);
  }

  Future<void> _share() async {
    if (st.photo == null || st.busy) return;
    st.setBusy(true);
    try {
      final path = await st.exportFile();
      await SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: 'image/jpeg')]));
    } catch (e) {
      st.toast('Gagal membagikan foto.');
    } finally {
      st.setBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: const Row(children: [
            _Logo(),
            SizedBox(width: 10),
            Text('GPS Stamp Foto', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          ]),
          bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1)),
        ),
        body: Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: st.photo == null ? _EmptyPhoto(onTap: _choosePhoto) : _Preview(st: st),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Row(children: [
              _Tile(icon: Icons.place, label: 'Lokasi', value: st.address.split(',').take(2).join(',').trim(),
                  onTap: () => showLocationSheet(context, st)),
              const SizedBox(width: 8),
              _Tile(icon: Icons.schedule, label: 'Waktu', value: '${st.dateText} · ${st.timeText}',
                  onTap: () => showTimeSheet(context, st)),
              const SizedBox(width: 8),
              _Tile(icon: Icons.palette_outlined, label: 'Tampilan', value: st.mapStyle == 'sat' ? 'Satelit' : 'Jalan',
                  onTap: () => showStyleSheet(context, st)),
            ]),
          ),
        ]),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E6EA)))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: st.photo == null
                  ? SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _choosePhoto,
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: const Text('Pilih foto', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      ),
                    )
                  : Row(children: [
                      SizedBox(
                        height: 52,
                        child: OutlinedButton(onPressed: st.busy ? null : _choosePhoto, child: const Text('Ganti')),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 52,
                        width: 52,
                        child: IconButton.outlined(
                          tooltip: 'Bagikan',
                          onPressed: st.busy ? null : _share,
                          icon: const Icon(Icons.share_outlined),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            onPressed: st.busy ? null : st.saveToGallery,
                            icon: st.busy
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.download),
                            label: const Text('Simpan JPG', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          ),
                        ),
                      ),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: const Color(0xFFFDEAE6), borderRadius: BorderRadius.circular(10)),
        child: const Icon(Icons.location_on, color: Color(0xFFE8452C), size: 20),
      );
}

class _EmptyPhoto extends StatelessWidget {
  final VoidCallback onTap;
  const _EmptyPhoto({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFCFD6DC), width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.add_a_photo_outlined, size: 48, color: Color(0xFF66737F)),
              SizedBox(height: 8),
              Text('Pilih foto', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              SizedBox(height: 2),
              Text('Lokasi & tanggal dari foto terisi otomatis', style: TextStyle(color: Color(0xFF66737F))),
            ]),
          ),
        ),
      );
}

class _Preview extends StatelessWidget {
  final StampState st;
  const _Preview({required this.st});

  @override
  Widget build(BuildContext context) {
    final d = st.stampData!;
    final out = d.outSize;
    return Container(
      decoration: BoxDecoration(color: const Color(0xFF1B2128), borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: Center(
        child: AspectRatio(
          aspectRatio: out.width / out.height,
          child: RepaintBoundary(child: CustomPaint(painter: StampPainter(d))),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final VoidCallback onTap;
  const _Tile({required this.icon, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFE1E6EA)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 18, color: const Color(0xFFE8452C)),
                const SizedBox(height: 4),
                Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF66737F))),
                Text(value.isEmpty ? '-' : value,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );
}
