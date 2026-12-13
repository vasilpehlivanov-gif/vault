import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'glass.dart';
import 'player.dart';
import 'cfg.dart';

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
  int i = -1; // -1 is the intro, before the first line
  int step = Cfg.m['step']!.toInt();
  final current = GlobalKey();

  @override
  void initState() {
    super.initState();
    _read(widget.t.lyrics);
    if (S.i.cur?.id != widget.t.id) S.i.play([widget.t], 0);
  }

  void _read(String raw) {
    lines = parseLyrics(raw).where((l) => l.text.isNotEmpty).toList();
    i = -1;
  }

  void _save() {
    widget.t.lyrics = lines.map((l) => l.ms == null ? l.text : '[${stamp(l.ms!)}] ${l.text}').join('\n');
    S.i.save();
  }

  void _show(int n) {
    setState(() => i = n);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final x = current.currentContext;
      if (x != null) Scrollable.ensureVisible(x, alignment: .25, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
    });
  }

  /// Down: the next line starts right now.
  void _next() {
    if (S.i.cur?.id != widget.t.id || i + 1 >= lines.length) return;
    buzz();
    lines[i + 1].ms = S.i.p.position.inMilliseconds;
    _save();
    _show(i + 1);
  }

  /// Up: go back a line and rewind a little so it can be redone.
  void _back() {
    if (i < 0) return;
    buzz();
    final n = i - 1;
    final ms = n < 0 ? 0 : (lines[n].ms ?? 0);
    S.i.p.seek(Duration(milliseconds: ms));
    _show(n);
  }

  void _nudge(int d) {
    final ms = i < 0 ? null : lines[i].ms;
    if (ms == null) return;
    buzz();
    setState(() => lines[i].ms = (ms + d).clamp(0, 1 << 31).toInt());
    _save();
  }

  Future<void> _edit() async {
    final r = await Navigator.push<String>(context, MaterialPageRoute(
        fullscreenDialog: true, builder: (_) => EditLyrics(widget.t.lyrics)));
    if (r == null || !mounted) return;
    widget.t.lyrics = r;
    S.i.save();
    setState(() => _read(r));
  }

  Widget _row(int n) {
    final on = n == i;
    final text = Text(n < 0 ? '•••' : lines[n].text, style: TextStyle(fontSize: 22, height: 1.45,
        fontWeight: FontWeight.w800, color: on ? Colors.white : Colors.white38));
    return GestureDetector(key: on ? current : null, behavior: HitTestBehavior.opaque,
      onTap: () {
        final ms = n < 0 ? 0 : lines[n].ms;
        if (ms != null) S.i.p.seek(Duration(milliseconds: ms));
        _show(n);
      },
      child: AnimatedContainer(duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
            border: Border.all(width: 2, color: on ? const Color(0xFF2E7BFF) : Colors.transparent),
            gradient: LinearGradient(colors: on ? const [Color(0x00000000), Color(0x332E7BFF)]
                : const [Color(0x00000000), Color(0x00000000)])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          text,
          if (on && n >= 0) Row(children: [
            IconButton(tooltip: 'Earlier', onPressed: () => _nudge(-step), icon: const Icon(Icons.arrow_left, size: 32)),
            Text(lines[n].ms == null ? 'not synced' : stamp(lines[n].ms!),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            IconButton(tooltip: 'Later', onPressed: () => _nudge(step), icon: const Icon(Icons.arrow_right, size: 32)),
          ]),
        ])));
  }

  Widget _big(IconData icon, Color bgc, Color fg, VoidCallback f) => Expanded(child: Bounce(scale: .93, onTap: f,
      child: Glass(radius: 22, color: bgc == Colors.white ? red.withOpacity(.6) : null, padding: const EdgeInsets.symmetric(vertical: 16),
          child: Center(child: Icon(icon, size: 40, color: bgc == Colors.white ? Colors.white : Colors.white70)))));

  @override
  Widget build(BuildContext c) => ambient(Scaffold(
    backgroundColor: Colors.transparent,
    appBar: AppBar(backgroundColor: Colors.transparent,
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.t.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        Text(widget.t.artist.isEmpty ? 'VAULT' : widget.t.artist, style: const TextStyle(fontSize: 13, color: Colors.white60)),
      ]),
      actions: [
        PopupMenuButton<int>(tooltip: 'Arrow step', icon: const Icon(Icons.tune), onSelected: (v) => setState(() => step = v),
            itemBuilder: (_) => [for (final s in [10, 50, 100, 500])
              CheckedPopupMenuItem(value: s, checked: s == step, child: Text('$s ms'))]),
        IconButton(icon: const Icon(Icons.edit_note), onPressed: _edit),
        Padding(padding: const EdgeInsets.only(right: 10), child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(c), child: const Text('Done'))),
      ]),
    body: SafeArea(child: lines.isEmpty
      ? Center(child: FilledButton(onPressed: _edit, child: const Text('Add lyrics')))
      : Column(children: [
          Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 120),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (int n = -1; n < lines.length; n++) _row(n)]))),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
            _big(Icons.keyboard_arrow_up_rounded, Colors.white12, Colors.white60, _back),
            const SizedBox(width: 10),
            _big(Icons.keyboard_arrow_down_rounded, Colors.white, Colors.black, _next),
          ])),
          Padding(padding: const EdgeInsets.all(12), child: Glass(padding: const EdgeInsets.fromLTRB(6, 4, 16, 4), child: Row(children: [
            StreamBuilder<bool>(stream: S.i.p.playingStream, builder: (_, __) => IconButton(iconSize: 32,
                onPressed: () => S.i.p.playing ? S.i.p.pause() : S.i.p.play(),
                icon: Icon(S.i.p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded))),
            const Expanded(child: ScrubBar()),
          ]))),
        ])),
  ));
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
