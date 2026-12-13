import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';

class Line {
  int? ms;
  String text;
  Line(this.ms, this.text);
}

final _stamp = RegExp(r'^\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');

List<Line> parseLyrics(String raw) {
  final out = <Line>[];
  for (var s in raw.split('\n')) {
    s = s.trim();
    final times = <int>[];
    var m = _stamp.firstMatch(s);
    while (m != null) {
      times.add(int.parse(m.group(1)!) * 60000 + int.parse(m.group(2)!) * 1000 +
          int.parse((m.group(3) ?? '0').padRight(3, '0')));
      s = s.substring(m.end).trimLeft();
      m = _stamp.firstMatch(s);
    }
    if (times.isEmpty) out.add(Line(null, s));
    for (final t in times) { out.add(Line(t, s)); }
  }
  return out;
}

String stamp(int ms) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(ms ~/ 60000)}:${two(ms ~/ 1000 % 60)}.${two(ms % 1000 ~/ 10)}';
}

class SyncPage extends StatefulWidget {
  final Track t;
  const SyncPage(this.t, {super.key});
  @override
  State<SyncPage> createState() => _SyncState();
}

class _SyncState extends State<SyncPage> {
  late List<Line> lines;
  int i = 0, step = 100;

  @override
  void initState() {
    super.initState();
    _read(widget.t.lyrics);
    if (S.i.cur?.id != widget.t.id) S.i.play([widget.t], 0);
  }

  void _read(String raw) {
    lines = parseLyrics(raw).where((l) => l.text.isNotEmpty).toList();
    i = 0;
  }

  void _save() {
    widget.t.lyrics = lines.map((l) => l.ms == null ? l.text : '[${stamp(l.ms!)}] ${l.text}').join('\n');
    S.i.save();
  }

  bool get _mine => S.i.cur?.id == widget.t.id;

  void _sync() {
    if (!_mine || lines.isEmpty) return;
    HapticFeedback.mediumImpact();
    setState(() => lines[i].ms = S.i.p.position.inMilliseconds);
    _save();
  }

  void _nudge(int d) {
    final ms = lines.isEmpty ? null : lines[i].ms;
    if (ms == null) return;
    HapticFeedback.selectionClick();
    setState(() => lines[i].ms = (ms + d).clamp(0, 1 << 31).toInt());
    _save();
  }

  void _go(int n) {
    if (n >= 0 && n < lines.length) setState(() => i = n);
  }

  Future<void> _edit() async {
    final r = await Navigator.push<String>(context, MaterialPageRoute(
        fullscreenDialog: true, builder: (_) => EditLyrics(widget.t.lyrics)));
    if (r == null || !mounted) return;
    widget.t.lyrics = r;
    S.i.save();
    setState(() => _read(r));
  }

  Widget _side(int n) => GestureDetector(
      onTap: () => _go(n),
      child: SizedBox(height: 40, child: Text(n >= 0 && n < lines.length ? lines[n].text : '',
          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white38))));

  @override
  Widget build(BuildContext c) => Scaffold(
    backgroundColor: bg,
    appBar: AppBar(title: const Text('Sync lyrics'), actions: [
      IconButton(icon: const Icon(Icons.edit_note), onPressed: _edit),
    ]),
    body: SafeArea(child: lines.isEmpty
      ? Center(child: FilledButton(onPressed: _edit, child: const Text('Add lyrics')))
      : Padding(padding: const EdgeInsets.all(20), child: Column(children: [
          Text('LINE ${i + 1} OF ${lines.length}', style: const TextStyle(color: Colors.white54, letterSpacing: 2)),
          Expanded(child: Center(child: SingleChildScrollView(child: Column(children: [
            _side(i - 1),
            Text(lines[i].text, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(lines[i].ms == null ? 'not synced' : stamp(lines[i].ms!),
                style: const TextStyle(color: red, fontSize: 18)),
            const SizedBox(height: 16),
            _side(i + 1),
          ])))),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton.filledTonal(iconSize: 36, tooltip: 'Earlier',
                onPressed: () => _nudge(-step), icon: const Icon(Icons.arrow_left)),
            FilledButton(onPressed: _sync, style: FilledButton.styleFrom(backgroundColor: red,
                foregroundColor: Colors.white, shape: const CircleBorder(), padding: const EdgeInsets.all(34)),
              child: const Text('SYNC', style: TextStyle(fontWeight: FontWeight.w900))),
            IconButton.filledTonal(iconSize: 36, tooltip: 'Later',
                onPressed: () => _nudge(step), icon: const Icon(Icons.arrow_right)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final s in [10, 50, 100, 500])
              ChoiceChip(label: Text('$s ms'), selected: step == s, onSelected: (_) => setState(() => step = s)),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton.icon(onPressed: () => _go(i - 1),
                icon: const Icon(Icons.keyboard_arrow_up), label: const Text('Previous line')),
            TextButton.icon(onPressed: () => _go(i + 1),
                icon: const Icon(Icons.keyboard_arrow_down), label: const Text('Next line')),
          ]),
          StreamBuilder<Duration>(stream: S.i.p.positionStream, builder: (_, snap) {
            final pos = (snap.data ?? S.i.p.position).inMilliseconds;
            final max = S.i.p.duration?.inMilliseconds ?? 0;
            return Column(children: [
              Slider(activeColor: red, max: max <= 0 ? 1 : max.toDouble(),
                  value: max <= 0 ? 0 : pos.clamp(0, max).toDouble(),
                  onChanged: (v) => S.i.p.seek(Duration(milliseconds: v.toInt()))),
              Text(stamp(pos)),
            ]);
          }),
          StreamBuilder<bool>(stream: S.i.p.playingStream, builder: (_, snap) {
            final on = snap.data ?? S.i.p.playing;
            return IconButton(iconSize: 52, onPressed: () => on ? S.i.p.pause() : S.i.p.play(),
                icon: Icon(on ? Icons.pause_circle : Icons.play_circle));
          }),
        ]))),
  );
}

class EditLyrics extends StatefulWidget {
  final String text;
  const EditLyrics(this.text, {super.key});
  @override
  State<EditLyrics> createState() => _EditState();
}

class _EditState extends State<EditLyrics> {
  late final c = TextEditingController(text: widget.text);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    appBar: AppBar(
      leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
      title: const Text('Lyrics'),
      actions: [
        Padding(padding: const EdgeInsets.only(right: 12), child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, c.text), child: const Text('Save'))),
      ]),
    body: SafeArea(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: TextField(controller: c, autofocus: true, expands: true, maxLines: null, cursorColor: red,
          textAlignVertical: TextAlignVertical.top, keyboardType: TextInputType.multiline,
          style: const TextStyle(fontSize: 22, height: 1.7, fontWeight: FontWeight.w600),
          decoration: const InputDecoration(border: InputBorder.none,
              hintText: 'Type or paste your lyrics\nOne line per row')))),
  );
}
