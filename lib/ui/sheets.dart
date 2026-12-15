import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../services/geo.dart';
import '../services/tiles.dart';
import '../state.dart';

/// Semua pengaturan dibuka sebagai bottom sheet (route modal),
/// jadi tombol back Android otomatis menutup sheet.

Widget _header(BuildContext context, String title) => Padding(
  padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
  child: Row(
    children: [
      Expanded(
        child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close), tooltip: 'Tutup'),
    ],
  ),
);

Widget _doneButton(BuildContext context) => SafeArea(
  top: false,
  child: Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Selesai', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      ),
    ),
  ),
);

/* =================== Lokasi =================== */

Future<void> showLocationSheet(BuildContext context, StampState st) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  enableDrag: false, // geser = geser peta, bukan sheet
  builder: (_) => _LocationSheet(st: st),
);

class _LocationSheet extends StatefulWidget {
  final StampState st;
  const _LocationSheet({required this.st});
  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  StampState get st => widget.st;
  final map = MapController();
  final query = TextEditingController();
  late final addr = TextEditingController(text: st.address);
  List<Place> results = [];
  bool searching = false;
  bool moving = false;
  bool satellite = false;
  Timer? _settle;
  late final StreamSubscription _moveSub;

  @override
  void initState() {
    super.initState();
    satellite = st.mapStyle == 'sat';
    st.addListener(_syncAddr);
    _moveSub = st.moveRequests.stream.listen((p) {
      final z = map.camera.zoom < 15 ? 17.0 : map.camera.zoom;
      map.move(LatLng(p.$1, p.$2), z);
    });
    addr.addListener(() {
      if (addr.text != st.address) st.update(() => st.address = addr.text);
    });
  }

  void _syncAddr() {
    if (addr.text != st.address) addr.text = st.address;
  }

  @override
  void dispose() {
    st.removeListener(_syncAddr);
    _moveSub.cancel();
    _settle?.cancel();
    super.dispose();
  }

  // Pin diam di tengah: tunggu peta berhenti, lalu ambil titik tengahnya.
  void _onPosition(MapCamera cam, bool hasGesture) {
    if (!moving) setState(() => moving = true);
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() => moving = false);
      final c = map.camera.center;
      if ((c.latitude - st.lat).abs() > 1e-7 || (c.longitude - st.lng).abs() > 1e-7) {
        st.setPos(c.latitude, c.longitude, fromMap: true);
      }
    });
  }

  Future<void> _search() async {
    final q = query.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => searching = true);
    try {
      final r = await searchPlace(q);
      setState(() => results = r);
      if (r.isEmpty) st.toast('Tempat tidak ditemukan.');
    } catch (_) {
      st.toast('Pencarian gagal.');
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  Future<void> _manualCoords() async {
    final la = TextEditingController(text: st.lat.toStringAsFixed(6));
    final ln = TextEditingController(text: st.lng.toStringAsFixed(6));
    const kb = TextInputType.numberWithOptions(decimal: true, signed: true);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Koordinat manual'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: la,
              keyboardType: kb,
              decoration: const InputDecoration(labelText: 'Latitude'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ln,
              keyboardType: kb,
              decoration: const InputDecoration(labelText: 'Longitude'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Pakai')),
        ],
      ),
    );
    if (ok != true) return;
    final a = double.tryParse(la.text.replaceAll(',', '.')), b = double.tryParse(ln.text.replaceAll(',', '.'));
    if (a == null || b == null || a.abs() > 90 || b.abs() > 180) {
      st.toast('Koordinat tidak valid.');
      return;
    }
    st.setPos(a, b);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SizedBox(
        height: mq.size.height * .88,
        child: Column(
          children: [
            _header(context, 'Lokasi'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  hintText: 'Cari tempat…',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: searching
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _search),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: map,
                        options: MapOptions(
                          initialCenter: LatLng(st.lat, st.lng),
                          initialZoom: 17,
                          maxZoom: 19,
                          interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                          onPositionChanged: _onPosition,
                          onTap: (_, p) => map.move(p, map.camera.zoom), // ketuk = pindah ke tengah
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: satellite ? satUrl : osmUrl,
                            userAgentPackageName: 'com.melvishniz.photogps',
                            maxZoom: 19,
                          ),
                          SimpleAttributionLayer(
                            alignment: Alignment.bottomLeft,
                            builder: (_) =>
                                Text(satellite ? '© Esri' : '© OpenStreetMap contributors', style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                      // pin tetap di tengah: ujung bawah pin = pusat peta
                      IgnorePointer(
                        child: Center(
                          child: AnimatedSlide(
                            duration: const Duration(milliseconds: 150),
                            offset: Offset(0, moving ? -0.75 : -0.5),
                            child: const Icon(
                              Icons.location_on,
                              size: 48,
                              color: Color(0xFFE8452C),
                              shadows: [Shadow(color: Color(0x55000000), blurRadius: 4, offset: Offset(0, 2))],
                            ),
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: Center(
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 150),
                            scale: moving ? 1.8 : 1,
                            child: Container(
                              width: 8,
                              height: 4,
                              decoration: BoxDecoration(color: const Color(0x59000000), borderRadius: BorderRadius.circular(4)),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          elevation: 2,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() => satellite = !satellite),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(satellite ? Icons.map_outlined : Icons.satellite_alt, size: 18),
                                  const SizedBox(width: 4),
                                  Text(satellite ? 'Jalan' : 'Satelit', style: const TextStyle(fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 28,
                        child: FloatingActionButton.small(
                          heroTag: null,
                          tooltip: 'Lokasi saya',
                          backgroundColor: Colors.white,
                          onPressed: st.useMyLocation,
                          child: const Icon(Icons.my_location, color: Color(0xFF1F6FEB)),
                        ),
                      ),
                      if (results.isNotEmpty)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: Material(
                            color: Colors.white,
                            elevation: 3,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 240),
                              child: ListView.separated(
                                shrinkWrap: true,
                                padding: EdgeInsets.zero,
                                itemCount: results.length,
                                separatorBuilder: (_, _) => const Divider(height: 1),
                                itemBuilder: (_, i) => ListTile(
                                  dense: true,
                                  leading: const Icon(Icons.place_outlined),
                                  title: Text(results[i].name, maxLines: 2, overflow: TextOverflow.ellipsis),
                                  onTap: () {
                                    final p = results[i];
                                    setState(() => results = []);
                                    st.setPos(p.lat, p.lng);
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Geser peta. Pin di tengah adalah titik lokasi.',
                style: TextStyle(fontSize: 12, color: Color(0xFF66737F)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                controller: addr,
                minLines: 2,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Alamat (bisa diedit)',
                  suffixIcon: IconButton(
                    tooltip: 'Ambil ulang alamat',
                    icon: const Icon(Icons.refresh),
                    onPressed: st.fetchAddress,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: TextButton.icon(
                  onPressed: _manualCoords,
                  icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                  label: Text('Koordinat: ${st.lat.toStringAsFixed(6)}, ${st.lng.toStringAsFixed(6)}'),
                ),
              ),
            ),
            _doneButton(context),
          ],
        ),
      ),
    );
  }
}

/* =================== Waktu =================== */

Future<void> showTimeSheet(BuildContext context, StampState st) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (c) => ListenableBuilder(
    listenable: st,
    builder: (c, _) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _header(c, 'Tanggal & jam'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _PickerBox(
                  label: 'Tanggal',
                  value: st.dateText,
                  icon: Icons.calendar_today_outlined,
                  onTap: () async {
                    final d = await showDatePicker(
                      context: c,
                      initialDate: st.dateTime,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) {
                      st.update(() => st.dateTime = DateTime(d.year, d.month, d.day, st.dateTime.hour, st.dateTime.minute));
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PickerBox(
                  label: 'Jam',
                  value: st.timeText,
                  icon: Icons.schedule,
                  onTap: () async {
                    final t = await showTimePicker(
                      context: c,
                      initialTime: TimeOfDay.fromDateTime(st.dateTime),
                      builder: (c, child) =>
                          MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
                    );
                    if (t != null) {
                      final d = st.dateTime;
                      st.update(() => st.dateTime = DateTime(d.year, d.month, d.day, t.hour, t.minute));
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => st.update(() => st.dateTime = DateTime.now()),
              icon: const Icon(Icons.update),
              label: const Text('Pakai waktu sekarang'),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: DropdownButtonFormField<String>(
            initialValue: st.dateFormat,
            decoration: const InputDecoration(labelText: 'Format tanggal'),
            items: [for (final e in StampState.dateFormats.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => st.update(() => st.dateFormat = v!),
          ),
        ),
        _doneButton(c),
      ],
    ),
  ),
);

class _PickerBox extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final VoidCallback onTap;
  const _PickerBox({required this.label, required this.value, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: InputDecorator(
      decoration: InputDecoration(labelText: label, suffixIcon: Icon(icon)),
      child: Text(value, style: const TextStyle(fontSize: 16)),
    ),
  );
}

/* =================== Tampilan =================== */

Future<void> showStyleSheet(BuildContext context, StampState st) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (c) => ListenableBuilder(
    listenable: st,
    builder: (c, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(c, 'Tampilan'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'osm', label: Text('Jalan'), icon: Icon(Icons.map_outlined)),
              ButtonSegment(value: 'sat', label: Text('Satelit'), icon: Icon(Icons.satellite_alt)),
            ],
            selected: {st.mapStyle},
            onSelectionChanged: (s) => st.setMapStyle(s.first),
          ),
        ),
        const SizedBox(height: 8),
        _SliderRow(
          label: 'Zoom peta mini',
          value: st.zoom.toDouble(),
          min: 12,
          max: 18,
          divisions: 6,
          display: '${st.zoom}',
          onChanged: (v) => st.setZoom(v.round()),
        ),
        _SliderRow(
          label: 'Ukuran panel',
          value: st.sizePct,
          min: 60,
          max: 140,
          divisions: 16,
          display: '${st.sizePct.round()}%',
          onChanged: (v) => st.update(() => st.sizePct = v),
        ),
        _SliderRow(
          label: 'Gelap panel',
          value: st.opacityPct,
          min: 15,
          max: 85,
          divisions: 14,
          display: '${st.opacityPct.round()}%',
          onChanged: (v) => st.update(() => st.opacityPct = v),
        ),
        _doneButton(c),
      ],
    ),
  ),
);

class _SliderRow extends StatelessWidget {
  final String label, display;
  final double value, min, max;
  final int divisions;
  final ValueChanged<double> onChanged;
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(color: Color(0xFF66737F))),
            const Spacer(),
            Text(display, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        Slider(value: value, min: min, max: max, divisions: divisions, onChanged: onChanged),
      ],
    ),
  );
}
