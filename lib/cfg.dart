import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'v2.dart';
import 'glass.dart';
import 'home.dart';
import 'extra.dart';

const accents = [0xFFE32636, 0xFFFF7A1A, 0xFFF5C542, 0xFF30D158, 0xFF2FD4C4, 0xFF3B82F6, 0xFF8B5CF6, 0xFFFF4FA3, 0xFFB0B0B8];
const themes = [0xFF2B0A12, 0xFF0A1B30, 0xFF0B2618, 0xFF1F0E33, 0xFF2D1C06, 0xFF222226, 0xFF0A0A0B];

const presets = <String, Map<String, num>>{
  'Crimson': {'accent': 0xFFE32636, 'theme': 0xFF2B0A12, 'head': 0xFFF5E04B, 'glow': 1},
  'Midnight': {'accent': 0xFF3B82F6, 'theme': 0xFF0A1B30, 'head': 0xFF2FD4C4, 'glow': 1},
  'Forest': {'accent': 0xFF30D158, 'theme': 0xFF0B2618, 'head': 0xFFF5C542, 'glow': 1},
  'Violet': {'accent': 0xFF8B5CF6, 'theme': 0xFF1F0E33, 'head': 0xFFFF4FA3, 'glow': 1},
  'Pure black': {'accent': 0xFFB0B0B8, 'theme': 0xFF0A0A0B, 'head': 0xFFFFFFFF, 'glow': 0},
};

class Cfg {
  static const defaults = <String, num>{
    'accent': 0xFFE32636, 'theme': 0xFF2B0A12, 'glow': 1, 'blur': 24, 'glass': .13, 'round': 28, 'text': 1,
    'head': 0xFFF5E04B, 'wave': 1, 'waveH': 54, 'gap': 4.5, 'thick': 2, 'artBg': .45, 'shrink': 1,
    'remain': 0, 'recent': 1, 'projects': 1, 'thumb': 58, 'start': 0, 'haptics': 1, 'step': 100,
    'labels': 0, 'barH': 52, 'miniWave': 1, 'miniArt': 48, 'title': 22, 'playSize': 58, 'modes': 1,
    'artBlur': 60, 'jump': 0, 'lyricSize': 24, 'lyricCenter': 0, 'lyricDim': .38, 'lyricAccent': 0,
    'follow': 1, 'shelf': 160, 'count': 12, 'heading': 34, 'grid': 220, 'anim': 1, 'speedA': 1, 'playAfter': 30,
  };
  static final Map<String, num> m = {...defaults};
  static File get _f => File('${S.i.dir.path}/settings.json');
  static void load() {
    try {
      m.addAll(Map<String, num>.from(jsonDecode(_f.readAsStringSync())));
    } catch (_) {}
  }
  static void set(String k, num v) {
    m[k] = v;
    _f.writeAsString(jsonEncode(m));
    void dirty(Element e) { e.markNeedsBuild(); e.visitChildren(dirty); }
    WidgetsBinding.instance.rootElement?.visitChildren(dirty);
  }
  static double d(String k) => m[k]!.toDouble();
  static bool on(String k) => m[k] != 0;
  static Color color(String k) => Color(m[k]!.toInt());
}

void buzz() { if (Cfg.on('haptics')) HapticFeedback.lightImpact(); }

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsPage> {
  void _set(String k, num v) => setState(() => Cfg.set(k, v));

  Widget _group(String name, List<Widget> rows) => Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
    child: Glass(padding: const EdgeInsets.symmetric(vertical: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Text(name, style: TextStyle(color: red, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 12))),
      ...rows,
    ])));

  Widget _swatch(String name, String k, List<int> colors) => ListTile(title: Text(name), subtitle: Padding(
    padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 10, runSpacing: 10, children: [
      for (final v in colors) GestureDetector(onTap: () { buzz(); _set(k, v); }, child: Container(width: 34, height: 34,
          decoration: BoxDecoration(color: Color(v), shape: BoxShape.circle,
              border: Border.all(width: 3, color: Cfg.m[k] == v ? Colors.white : Colors.white12)))),
    ])));

  Widget _slide(String name, String k, double min, double max) => ListTile(title: Text(name),
      subtitle: Slider(activeColor: red, min: min, max: max, value: Cfg.d(k).clamp(min, max), onChanged: (v) => _set(k, v)));

  Widget _toggle(String name, String k) => SwitchListTile(title: Text(name), activeColor: red,
      value: Cfg.on(k), onChanged: (v) { buzz(); _set(k, v ? 1 : 0); });

  Widget _pick(String name, String k, Map<num, String> o) => ListTile(title: Text(name), subtitle: Wrap(spacing: 8, children: [
    for (final e in o.entries) ChoiceChip(label: Text(e.value), selected: Cfg.m[k] == e.key, onSelected: (_) => _set(k, e.key)),
  ]));

  @override
  Widget build(BuildContext c) => ambient(Scaffold(backgroundColor: Colors.transparent,
    appBar: AppBar(title: const Text('Settings'), backgroundColor: Colors.transparent),
    body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
      _group('THEME', [_swatch('Accent colour', 'accent', accents), _swatch('Background', 'theme', themes),
          _toggle('Background glow', 'glow'), _slide('Text size', 'text', .85, 1.25)]),
      _group('LIQUID GLASS', [_slide('Blur', 'blur', 0, 45), _slide('Brightness', 'glass', .02, .3), _slide('Roundness', 'round', 8, 40)]),
      _group('PLAYER', [_swatch('Playhead colour', 'head', [0xFFF5E04B, 0xFFFFFFFF, ...accents]),
          _toggle('Moving waves', 'wave'), _slide('Wave height', 'waveH', 30, 80), _slide('Bar spacing', 'gap', 3, 9),
          _slide('Bar thickness', 'thick', 1, 4), _slide('Artwork background', 'artBg', 0, .8),
          _toggle('Shrink artwork when paused', 'shrink'), _toggle('Show time remaining', 'remain'),
          ListTile(title: const Text('Playback speed'), subtitle: Wrap(spacing: 8, children: [
            for (final v in const [.75, .9, 1.0, 1.1, 1.25, 1.5]) ChoiceChip(label: Text('${v}x'), selected: S.i.speed == v,
                onSelected: (_) => setState(() { S.i.speed = v; S.i.p.setSpeed(v); })),
          ]))]),
      _group('HOME & APP', [_toggle('Recently Played', 'recent'), _toggle('Projects on Home', 'projects'),
          _slide('Project artwork size', 'thumb', 40, 90), _pick('Open app on', 'start', const {0: 'Home', 1: 'Vault', 2: 'Stats'}),
          _toggle('Haptics', 'haptics'), _pick('Default sync step', 'step', const {10: '10 ms', 50: '50 ms', 100: '100 ms', 500: '500 ms'})]),
      _group('PRESETS', [Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Wrap(spacing: 8, children: [
          for (final p in presets.entries) ActionChip(label: Text(p.key), onPressed: () { buzz();
              setState(() { for (final e in p.value.entries) { Cfg.set(e.key, e.value); } }); }),
        ]))]),
      _group('TAB BAR & MINI PLAYER', [_toggle('Tab labels', 'labels'), _slide('Tab bar height', 'barH', 46, 72),
          _toggle('Mini player waves', 'miniWave'), _slide('Mini artwork size', 'miniArt', 36, 60)]),
      _group('NOW PLAYING', [_slide('Song title size', 'title', 16, 32), _slide('Play button size', 'playSize', 40, 76),
          _slide('Background blur', 'artBlur', 0, 90), _toggle('Shuffle and repeat buttons', 'modes'),
          _pick('Skip buttons', 'jump', const {0: 'Next song', 10: '10 sec', 15: '15 sec', 30: '30 sec'})]),
      _group('LYRICS', [_slide('Lyric size', 'lyricSize', 16, 40), _slide('Other lines brightness', 'lyricDim', .1, .8),
          _toggle('Centre lyrics', 'lyricCenter'), _toggle('Accent colour current line', 'lyricAccent'), _toggle('Auto scroll', 'follow')]),
      _group('LAYOUT & MOTION', [_slide('Page title size', 'heading', 24, 44), _slide('Recently Played size', 'shelf', 120, 210),
          _slide('Recently Played count', 'count', 4, 20), _slide('Vault tile size', 'grid', 130, 300),
          _toggle('Entrance animations', 'anim'), _slide('Animation length', 'speedA', .4, 2),
          _pick('Count a play after', 'playAfter', const {10: '10 sec', 30: '30 sec', 60: '1 min'})]),
      _group('STORAGE', [ListTile(title: const Text('Songs'), trailing: Text('${S.i.tracks.length}')),
          ListTile(title: const Text('Used'), trailing: Text('${(S.i.bytes / 1048576).toStringAsFixed(1)} MB'))]),
      TextButton(onPressed: () => setState(() { for (final e in Cfg.defaults.entries) { Cfg.set(e.key, e.value); } }),
          child: const Text('Reset to default')),
    ])));
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchState();
}

class _SearchState extends State<SearchPage> {
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final q = input.text.trim().toLowerCase();
    bool hit(String s) => s.toLowerCase().contains(q);
    final songs = S.i.tracks.where((t) => hit('${t.title} ${t.artist} ${t.project}')).toList();
    final projects = S.i.colls.where((k) => hit('${k.name} ${kindLabel(k.kind)}')).toList();
    return ambient(Scaffold(backgroundColor: Colors.transparent, body: SafeArea(bottom: false, child: Column(children: [
      Padding(padding: const EdgeInsets.all(14), child: Row(children: [
        if (Navigator.canPop(c)) IconButton(icon: const Icon(Icons.arrow_back_ios_new), onPressed: () => Navigator.pop(c)),
        Expanded(child: Glass(child: TextField(controller: input, cursorColor: red, onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search, onTapOutside: (_) => FocusScope.of(c).unfocus(),
            decoration: const InputDecoration(border: InputBorder.none, prefixIcon: Icon(Icons.search),
                hintText: 'Songs, projects, tags', contentPadding: EdgeInsets.symmetric(vertical: 14))))),
        if (q.isNotEmpty) TextButton(onPressed: () { FocusScope.of(c).unfocus(); setState(input.clear); }, child: const Text('Cancel')),
      ])),
      Expanded(child: ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).padding.bottom + 20), children: [
        for (final k in projects) ListTile(leading: collCover(k, 50), title: Text(k.name),
            subtitle: Text(kindLabel(k.kind)), onTap: () => go(c, AlbumPage(k))),
        for (int i = 0; i < songs.length; i++) ListTile(leading: cover([songs[i]], 50), title: Text(songs[i].title),
            subtitle: Text(songs[i].artist.isEmpty ? 'VAULT' : songs[i].artist), onTap: () => S.i.play(songs, i)),
      ])),
    ]))));
  }
}
