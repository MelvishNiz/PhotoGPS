import 'dart:async';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../state.dart';
import 'gallery_page.dart';
import 'sheets.dart';
import 'style_panel.dart';
import 'stamp_painter.dart';
import 'theme.dart';

class HomePage extends StatefulWidget {
  /// [state] hanya untuk test.
  final StampState? state;
  const HomePage({super.key, this.state});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final st = widget.state ?? StampState();
  late final StreamSubscription<String> _sub;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    if (widget.state == null) st.initLocation();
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

  @override
  Widget build(BuildContext context) {
    // Back di tab Galeri = kembali ke tab Buat, bukan keluar aplikasi
    return ListenableBuilder(
      listenable: Listenable.merge([st, st.gallery]),
      builder: (context, _) => PopScope(
        // back: tutup panel tampilan dulu, lalu dari tab Galeri kembali ke Buat
        canPop: tab == 0 && !st.styleOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (st.styleOpen && tab == 0) {
            st.update(() => st.styleOpen = false);
          } else {
            setState(() => tab = 0);
          }
        },
        child: Scaffold(
          body: IndexedStack(
            index: tab,
            children: [
              CreatePage(st: st, onOpenGallery: () => setState(() => tab = 1)),
              GalleryPage(st: st),
            ],
          ),
          bottomNavigationBar: ListenableBuilder(
            listenable: st.gallery,
            builder: (context, _) => NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              backgroundColor: Colors.white,
              indicatorColor: C.brandSoft,
              height: 68,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.add_location_alt_outlined),
                  selectedIcon: Icon(Icons.add_location_alt, color: C.brand),
                  label: 'Buat',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: st.gallery.files.isNotEmpty,
                    label: Text('${st.gallery.files.length}'),
                    child: const Icon(Icons.photo_library_outlined),
                  ),
                  selectedIcon: const Icon(Icons.photo_library, color: C.brand),
                  label: 'Galeri',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/* =================== Tab Buat =================== */

class CreatePage extends StatelessWidget {
  final StampState st;
  final VoidCallback onOpenGallery;
  const CreatePage({super.key, required this.st, required this.onOpenGallery});

  Future<void> _pick(BuildContext context, ImageSource src) async {
    try {
      final f = await ImagePicker().pickImage(source: src, requestFullMetadata: true);
      if (f != null) await st.loadPhoto(f.path, f.name);
    } catch (_) {
      st.toast('Gagal membuka foto.');
    }
  }

  Future<void> _changePhoto(BuildContext context) async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SourceTile(
                icon: Icons.photo_camera_outlined,
                label: 'Ambil dengan kamera',
                onTap: () => Navigator.pop(c, ImageSource.camera),
              ),
              _SourceTile(
                icon: Icons.photo_outlined,
                label: 'Pilih dari galeri HP',
                onTap: () => Navigator.pop(c, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (src != null && context.mounted) await _pick(context, src);
  }

  Future<void> _share() async {
    if (st.photo == null || st.busy) return;
    if (!st.hasLocation) {
      st.toast('Pilih lokasi dulu.');
      return;
    }
    st.setBusy(true);
    try {
      final path = await st.exportFile();
      await SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: 'image/jpeg')]));
    } catch (_) {
      st.toast('Gagal membagikan foto.');
    } finally {
      st.setBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final hasPhoto = st.photo != null;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/logo.png', width: 32, height: 32)),
                const SizedBox(width: 10),
                const Text('PhotoGPS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: -.3)),
              ],
            ),
            actions: [
              if (hasPhoto)
                IconButton(tooltip: 'Ganti foto', onPressed: () => _changePhoto(context), icon: const Icon(Icons.swap_horiz)),
              IconButton(
                tooltip: 'Tampilan stempel',
                isSelected: st.styleOpen,
                onPressed: () => st.update(() => st.styleOpen = !st.styleOpen),
                icon: const Icon(Icons.tune),
                selectedIcon: const Icon(Icons.tune, color: C.brand),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: hasPhoto
                        ? _Preview(st: st)
                        : _EmptyState(
                            onCamera: () => _pick(context, ImageSource.camera),
                            onGallery: () => _pick(context, ImageSource.gallery),
                          ),
                  ),
                ),
                // Pengaturan tampilan inline: pratinjau di atas tetap terlihat & langsung berubah
                if (st.styleOpen) StylePanel(st: st) else _InfoCard(st: st),
                if (st.styleOpen)
                  const SizedBox.shrink()
                else if (hasPhoto)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 56,
                          height: 56,
                          child: IconButton.filledTonal(
                            tooltip: 'Bagikan',
                            onPressed: st.busy ? null : _share,
                            icon: const Icon(Icons.ios_share),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 56,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              onPressed: st.busy
                                  ? null
                                  : () async {
                                      HapticFeedback.lightImpact();
                                      if (!st.hasLocation) {
                                        st.toast('Pilih lokasi dulu.');
                                        await showLocationSheet(context, st);
                                        return;
                                      }
                                      await st.save();
                                    },
                              icon: st.busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                                    )
                                  : const Icon(Icons.check_rounded),
                              label: const Text('Simpan foto', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onCamera, onGallery;
  const _EmptyState({required this.onCamera, required this.onGallery});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: C.line),
    ),
    padding: const EdgeInsets.all(24),
    child: Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(color: C.brandSoft, shape: BoxShape.circle),
              child: const Icon(Icons.add_location_alt_rounded, size: 48, color: C.brand),
            ),
            const SizedBox(height: 20),
            const Text(
              'Stempel lokasi ke foto',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.ink),
            ),
            const SizedBox(height: 6),
            const Text(
              'Ambil atau pilih foto, lalu atur lokasi\ndan waktu di bawah.',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.mute, height: 1.4),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: onCamera,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Kamera', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: FilledButton.tonalIcon(
                      onPressed: onGallery,
                      icon: const Icon(Icons.photo_outlined),
                      label: const Text('Galeri', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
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
    return Center(
      child: AspectRatio(
        aspectRatio: out.width / out.height,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 18, offset: Offset(0, 6))],
          ),
          clipBehavior: Clip.antiAlias,
          child: RepaintBoundary(child: CustomPaint(painter: StampPainter(d))),
        ),
      ),
    );
  }
}

/// Ringkasan lokasi & waktu. Ketuk untuk mengubah.
class _InfoCard extends StatelessWidget {
  final StampState st;
  const _InfoCard({required this.st});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: C.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _InfoRow(
            icon: Icons.place_rounded,
            color: C.brand,
            title: st.locating
                ? 'Mencari lokasi GPS…'
                : !st.hasLocation
                ? 'Pilih lokasi'
                : (st.address.isEmpty ? 'Mengambil alamat…' : st.address),
            subtitle: st.hasLocation
                ? '${st.lat.toStringAsFixed(6)}, ${st.lng.toStringAsFixed(6)}'
                : (st.locating ? 'Tunggu sebentar' : 'GPS tidak aktif. Ketuk untuk pilih di peta'),
            onTap: () => showLocationSheet(context, st),
          ),
          const Divider(height: 1, indent: 68),
          _InfoRow(
            icon: Icons.schedule_rounded,
            color: C.blue,
            title: '${st.dateText}  ·  ${st.timeText}',
            subtitle: 'Ketuk untuk ubah tanggal & jam',
            onTap: () => showTimeSheet(context, st),
          ),
        ],
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;
  const _InfoRow({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: C.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: C.mute),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.mute),
        ],
      ),
    ),
  );
}

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SourceTile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    leading: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: C.brandSoft, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: C.brand),
    ),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
  );
}
