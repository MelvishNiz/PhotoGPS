import 'package:material_ui/material_ui.dart';

import '../state.dart';
import 'theme.dart';

/// Panel tampilan stempel, tampil di bawah pratinjau (bukan modal),
/// jadi setiap perubahan langsung terlihat.
class StylePanel extends StatelessWidget {
  final StampState st;
  const StylePanel({super.key, required this.st});

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * .46;
    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Tampilan', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
                TextButton(
                  onPressed: () => st.update(() => st.styleOpen = false),
                  child: const Text('Selesai', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Label('Kanvas'),
                  _Chips<String>(
                    values: StampState.ratios,
                    selected: st.ratio,
                    label: (v) => v,
                    onSelect: (v) => st.update(() => st.ratio = v),
                  ),
                  const _Label('Foto di kanvas'),
                  _Chips<BoxFit>(
                    values: StampState.fits.keys.toList(),
                    selected: st.fit,
                    label: (v) => StampState.fits[v]!,
                    onSelect: (v) => st.update(() => st.fit = v),
                  ),
                  const _Label('Peta mini'),
                  _Chips<String>(
                    values: const ['osm', 'sat'],
                    selected: st.mapStyle,
                    label: (v) => v == 'sat' ? 'Satelit' : 'Jalan',
                    onSelect: st.setMapStyle,
                  ),
                  const SizedBox(height: 4),
                  _SliderRow(
                    label: 'Zoom peta',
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12.5, color: C.mute, fontWeight: FontWeight.w600),
    ),
  );
}

/// Pilihan berbentuk pil, satu baris.
class _Chips<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelect;
  const _Chips({required this.values, required this.selected, required this.label, required this.onSelect});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        for (final v in values)
          Expanded(
            child: GestureDetector(
              onTap: () => onSelect(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: v == selected ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: v == selected
                      ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 1))]
                      : null,
                ),
                child: Text(
                  label(v),
                  style: TextStyle(fontWeight: FontWeight.w700, color: v == selected ? C.brand : C.mute),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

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
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 96,
        child: Text(label, style: const TextStyle(fontSize: 13, color: C.mute)),
      ),
      Expanded(
        child: Slider(value: value, min: min, max: max, divisions: divisions, onChanged: onChanged),
      ),
      SizedBox(
        width: 40,
        child: Text(
          display,
          textAlign: TextAlign.right,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}
