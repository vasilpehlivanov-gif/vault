import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'v2.dart';

const red = Color(0xFFE32636), bg = Color(0xFF0A090B), surf = Color(0xFF151316);

class Track {
  String id, file, title, artist, project, version, notes;
  List<String> tags;
  int added;
  Track({required this.id, required this.file, required this.title, required this.added,
      this.artist = '', this.project = '', this.version = '', this.notes = '', List<String>? tags})
      : tags = tags ?? [];
  Map toJson() => {'id': id, 'file': file, 'title': title, 'artist': artist, 'project': project,
        'version': version, 'notes': notes, 'tags': tags, 'added': added};
  factory Track.fromJson(Map j) => Track(id: j['id'], file: j['file'], title: j['title'], added: j['added'],
      artist: j['artist'] ?? '', project: j['project'] ?? '', version: j['version'] ?? '',
      notes: j['notes'] ?? '', tags: List<String>.from(j['tags'] ?? []));
}

class Coll {
  String id, name, kind;
  List<String> ids;
  Coll(this.id, this.name, this.kind, this.ids);
  Map toJson() => {'id': id, 'name': name, 'kind': kind, 'ids': ids};
  factory Coll.fromJson(Map j) => Coll(j['id'], j['name'], j['kind'], List<String>.from(j['ids']));
}

class S extends ChangeNotifier {
  static final S i = S._();
  S._();
  late Directory dir;
  List<Track> tracks = [];
  List<Coll> colls = [];
  final p = AudioPlayer();
  List<Track> queue = [];
  int idx = -1, repeat = 0; // 0 off, 1 all, 2 one
  bool shuffle = false;
  double speed = 1;
  Track? get cur => idx >= 0 && idx < queue.length ? queue[idx] : null;
  File get _db => File('${dir.path}/vault.json');
  String path(Track t) => '${dir.path}/audio/${t.file}';

  Future<void> init() async {
    dir = await getApplicationDocumentsDirectory();
    Directory('${dir.path}/audio').createSync(recursive: true);
    if (_db.existsSync()) {
      final j = jsonDecode(_db.readAsStringSync());
      tracks = [for (final x in j['tracks']) Track.fromJson(x)];
      colls = [for (final x in j['colls']) Coll.fromJson(x)];
    }
    p.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) next(auto: true);
      notifyListeners();
    });
  }

  void save() {
    _db.writeAsStringSync(jsonEncode({'tracks': tracks.map((e) => e.toJson()).toList(),
        'colls': colls.map((e) => e.toJson()).toList()}));
    notifyListeners();
  }

  int get bytes => tracks.fold(0, (a, t) {
        final f = File(path(t));
        return a + (f.existsSync() ? f.lengthSync() : 0);
      });

  Future<String> import() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, type: FileType.custom,
        allowedExtensions: ['mp3', 'wav', 'flac', 'm4a', 'aac', 'aiff', 'aif', 'ogg']);
    if (r == null) return '';
    int ok = 0, bad = 0;
    for (final f in r.files) {
      try {
        if (f.path == null) throw 'no path';
        final id = DateTime.now().microsecondsSinceEpoch.toString();
        final ext = f.name.contains('.') ? f.name.split('.').last : 'audio';
        final src = File(f.path!), dst = File('${dir.path}/audio/$id.$ext');
        await src.copy(dst.path);
        if (!dst.existsSync() || dst.lengthSync() != src.lengthSync()) throw 'copy failed';
        tracks.add(Track(id: id, file: '$id.$ext', added: DateTime.now().millisecondsSinceEpoch,
            title: f.name.replaceAll(RegExp(r'\.[^.]+$'), '')));
        ok++;
      } catch (_) {
        bad++;
      }
    }
    save();
    return 'Imported $ok track(s)${bad > 0 ? ', $bad failed' : ''}';
  }

  void delete(Track t) {
    try { File(path(t)).deleteSync(); } catch (_) {}
    tracks.remove(t);
    for (final c in colls) { c.ids.remove(t.id); }
    save();
  }

  Future<void> play(List<Track> q, int i) async { queue = List.of(q); idx = i; await _load(); }

  Future<void> _load() async {
    final t = cur;
    if (t == null) return;
    try {
      await p.setFilePath(path(t));
      await p.setSpeed(speed);
      p.play();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> next({bool auto = false}) async {
    if (queue.isEmpty) return;
    if (auto && repeat == 2) { await p.seek(Duration.zero); p.play(); return; }
    if (shuffle && queue.length > 1) {
      idx = Random().nextInt(queue.length);
    } else if (idx + 1 < queue.length) {
      idx++;
    } else if (repeat == 1) {
      idx = 0;
    } else {
      if (auto) { await p.pause(); await p.seek(Duration.zero); }
      return;
    }
    await _load();
  }

  Future<void> prev() async {
    if (p.position.inSeconds > 3 || idx <= 0) { await p.seek(Duration.zero); return; }
    idx--;
    await _load();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await S.i.init();
  runApp(const VaultApp());
}

class VaultApp extends StatelessWidget {
  const VaultApp({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        title: 'VAULT',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: bg,
          colorScheme: const ColorScheme.dark(primary: red, surface: surf),
          appBarTheme: const AppBarTheme(backgroundColor: bg, elevation: 0),
          navigationBarTheme: NavigationBarThemeData(backgroundColor: surf,
              indicatorColor: red.withOpacity(.25), elevation: 14, shadowColor: red),
        ),
        home: const Splash2(),
      );
}

String fmt(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

void toast(BuildContext c, String m) {
  if (m.isEmpty) return;
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m), backgroundColor: surf));
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  @override
  Widget build(BuildContext c) {
    final pages = [const Home(), const Vault(), const Colls('album'), const Colls('playlist'), const Projects()];
    return ListenableBuilder(
      listenable: S.i,
      builder: (c, _) => Scaffold(
        body: SafeArea(child: Column(children: [
          Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 300), transitionBuilder: (w, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .02), end: Offset.zero).animate(a), child: w)), child: KeyedSubtree(key: ValueKey(tab), child: pages[tab]))),
          AnimatedSize(duration: const Duration(milliseconds: 250), curve: Curves.easeOut, child: S.i.cur != null ? const MiniPlayer() : const SizedBox(width: double.infinity)),
        ])),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) { HapticFeedback.selectionClick(); setState(() => tab = i); },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.lock_outline), label: 'Vault'),
            NavigationDestination(icon: Icon(Icons.album_outlined), label: 'Albums'),
            NavigationDestination(icon: Icon(Icons.queue_music), label: 'Playlists'),
            NavigationDestination(icon: Icon(Icons.folder_outlined), label: 'Projects'),
          ],
        ),
      ),
    );
  }
}

Widget art(double s, {bool playing = false}) => Container(
      width: s, height: s,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(s / 6),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [red.withOpacity(.85), const Color(0xFF2A0B10)]),
        boxShadow: [BoxShadow(color: red.withOpacity(.25), blurRadius: s / 4)],
      ),
      child: playing ? Eq(s / 2) : Icon(Icons.music_note, color: Colors.white, size: s / 2),
    );

Widget tile(BuildContext c, Track t, List<Track> list, {Widget? trailing}) => TweenAnimationBuilder<double>(duration: const Duration(milliseconds: 400), tween: Tween(begin: 0, end: 1), curve: Curves.easeOut, builder: (_, v, ch) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: ch)), child: _tile(c, t, list, trailing));

Widget _tile(BuildContext c, Track t, List<Track> list, Widget? trailing) {
  final playing = S.i.cur?.id == t.id;
  final sub = [t.artist, t.project, t.version].where((e) => e.isNotEmpty).join(' · ');
  return ListTile(
    leading: art(48, playing: playing),
    title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(color: playing ? red : null)),
    subtitle: Text(sub.isEmpty ? t.file.split('.').last.toUpperCase() : sub, maxLines: 1,
        style: const TextStyle(color: Colors.grey)),
    onTap: () { HapticFeedback.selectionClick(); S.i.play(list, list.indexOf(t)); },
    trailing: trailing ?? IconButton(icon: const Icon(Icons.more_horiz), onPressed: () => trackMenu(c, t)),
  );
}

void trackMenu(BuildContext c, Track t) {
  showModalBottomSheet(context: c, backgroundColor: surf, builder: (_) => SafeArea(child: Wrap(children: [
    ListTile(leading: const Icon(Icons.edit), title: const Text('Edit details & notes'),
        onTap: () { Navigator.pop(c); editTrack(c, t); }),
    ListTile(leading: const Icon(Icons.playlist_add), title: const Text('Add to album / playlist'),
        onTap: () { Navigator.pop(c); addToColl(c, t); }),
    ListTile(leading: const Icon(Icons.delete_outline, color: red), title: const Text('Delete'),
        onTap: () async {
          Navigator.pop(c);
          if (await confirm(c, 'Delete "${t.title}"? The audio file will be removed.')) S.i.delete(t);
        }),
  ])));
}

Future<bool> confirm(BuildContext c, String m) async =>
    await showDialog<bool>(context: c, builder: (_) => AlertDialog(
      backgroundColor: surf, content: Text(m),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirm', style: TextStyle(color: red))),
      ])) ?? false;

void editTrack(BuildContext c, Track t) {
  final f = {
    'Title': TextEditingController(text: t.title),
    'Artist': TextEditingController(text: t.artist),
    'Project': TextEditingController(text: t.project),
    'Version': TextEditingController(text: t.version),
    'Tags (comma separated)': TextEditingController(text: t.tags.join(', ')),
    'Notes / lyrics': TextEditingController(text: t.notes),
  };
  showDialog(context: c, builder: (_) => AlertDialog(
    backgroundColor: surf,
    title: const Text('Edit track'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      for (final e in f.entries)
        TextField(controller: e.value, decoration: InputDecoration(labelText: e.key),
            maxLines: e.key.startsWith('Notes') ? 5 : 1),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
      TextButton(onPressed: () {
        t.title = f['Title']!.text.trim().isEmpty ? t.title : f['Title']!.text.trim();
        t.artist = f['Artist']!.text.trim();
        t.project = f['Project']!.text.trim();
        t.version = f['Version']!.text.trim();
        t.tags = f['Tags (comma separated)']!.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        t.notes = f['Notes / lyrics']!.text;
        S.i.save();
        Navigator.pop(c);
      }, child: const Text('Save', style: TextStyle(color: red))),
    ],
  ));
}

void addToColl(BuildContext c, Track t) {
  final cs = S.i.colls;
  showModalBottomSheet(context: c, backgroundColor: surf, builder: (_) => SafeArea(
    child: cs.isEmpty
        ? const Padding(padding: EdgeInsets.all(24), child: Text('Create an album or playlist first.'))
        : ListView(shrinkWrap: true, children: [
            for (final k in cs)
              ListTile(
                leading: Icon(k.kind == 'album' ? Icons.album : Icons.queue_music),
                title: Text(k.name),
                trailing: k.ids.contains(t.id) ? const Icon(Icons.check, color: red) : null,
                onTap: () {
                  if (!k.ids.contains(t.id)) k.ids.add(t.id);
                  S.i.save();
                  Navigator.pop(c);
                },
              ),
          ]),
  ));
}

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext c) {
    final s = S.i;
    final recent = [...s.tracks]..sort((a, b) => b.added.compareTo(a.added));
    final top = recent.take(8).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('VAULT', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 6, color: red, shadows: [Shadow(color: red, blurRadius: 24)])),
      const Text('by vendr', style: TextStyle(fontSize: 14, letterSpacing: 5, color: Colors.white70)),
      const SizedBox(height: 4),
      const Text('Your music. Your world. Your vault.', style: TextStyle(color: Colors.grey)),
      const SizedBox(height: 24),
      const Text('Welcome back to your vault.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: red, padding: const EdgeInsets.all(16)),
        icon: const Icon(Icons.add), label: const Text('Import Music'),
        onPressed: () async => toast(c, await s.import()),
      ),
      const SizedBox(height: 8),
      Text('${s.tracks.length} tracks · ${(s.bytes / 1048576).toStringAsFixed(1)} MB used',
          style: const TextStyle(color: Colors.grey)),
      const SizedBox(height: 24),
      const Text('Recently Added', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      if (top.isEmpty)
        const Padding(padding: EdgeInsets.all(24), child: Text('Your vault is empty. Import your first track.',
            style: TextStyle(color: Colors.grey))),
      for (final t in top) tile(c, t, top),
    ]);
  }
}

class Vault extends StatefulWidget {
  const Vault({super.key});
  @override
  State<Vault> createState() => _VaultState();
}

class _VaultState extends State<Vault> {
  String q = '', sort = 'Recently added';
  @override
  Widget build(BuildContext c) {
    var l = S.i.tracks.where((t) {
      final h = '${t.title} ${t.artist} ${t.project} ${t.version} ${t.tags.join(' ')}'.toLowerCase();
      return h.contains(q.toLowerCase());
    }).toList();
    if (sort == 'A–Z') l.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (sort == 'Oldest first') l.sort((a, b) => a.added.compareTo(b.added));
    if (sort == 'Recently added') l.sort((a, b) => b.added.compareTo(a.added));
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 8, 0), child: Row(children: [
        Expanded(child: TextField(
          onChanged: (v) => setState(() => q = v),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search tracks, artists, tags, projects',
              filled: true, fillColor: surf, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
        )),
        PopupMenuButton<String>(icon: const Icon(Icons.sort), onSelected: (v) => setState(() => sort = v),
            itemBuilder: (_) => [for (final s in ['Recently added', 'A–Z', 'Oldest first']) PopupMenuItem(value: s, child: Text(s))]),
        IconButton(icon: const Icon(Icons.add_circle, color: red), onPressed: () async => toast(c, await S.i.import())),
      ])),
      Expanded(child: l.isEmpty
          ? const Center(child: Text('Nothing here yet.', style: TextStyle(color: Colors.grey)))
          : ListView(children: [for (final t in l) tile(c, t, l)])),
    ]);
  }
}

class TrackListPage extends StatelessWidget {
  final String title;
  final List<Track> Function() get;
  final Coll? coll;
  const TrackListPage(this.title, this.get, {this.coll, super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
        final l = get();
        return Scaffold(
          appBar: AppBar(title: Text(title), actions: [
            if (coll != null) IconButton(icon: const Icon(Icons.add), onPressed: () => pickTracks(c, coll!)),
          ]),
          body: Column(children: [
            Padding(padding: const EdgeInsets.all(12), child: Row(children: [
              Expanded(child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: red),
                icon: const Icon(Icons.play_arrow), label: const Text('Play'),
                onPressed: l.isEmpty ? null : () { S.i.shuffle = false; S.i.play(l, 0); })),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                icon: const Icon(Icons.shuffle), label: const Text('Shuffle'),
                onPressed: l.isEmpty ? null : () { S.i.shuffle = true; S.i.play(l, Random().nextInt(l.length)); })),
            ])),
            Expanded(child: ListView(children: [
              for (final t in l)
                tile(c, t, l, trailing: coll == null ? null : IconButton(icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () { coll!.ids.remove(t.id); S.i.save(); })),
            ])),
          ]),
        );
      });
}

void pickTracks(BuildContext c, Coll k) {
  showModalBottomSheet(context: c, backgroundColor: surf, isScrollControlled: true,
    builder: (_) => StatefulBuilder(builder: (c, set) => SafeArea(child: ListView(children: [
      for (final t in S.i.tracks)
        CheckboxListTile(
          activeColor: red, title: Text(t.title), value: k.ids.contains(t.id),
          onChanged: (v) { v! ? k.ids.add(t.id) : k.ids.remove(t.id); S.i.save(); set(() {}); },
        ),
    ]))));
}

class Colls extends StatelessWidget {
  final String kind;
  const Colls(this.kind, {super.key});
  @override
  Widget build(BuildContext c) {
    final l = S.i.colls.where((k) => k.kind == kind).toList();
    final label = kind == 'album' ? 'Album' : 'Playlist';
    return Column(children: [
      ListTile(
        title: Text('${label}s', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        trailing: FilledButton(style: FilledButton.styleFrom(backgroundColor: red), child: Text('New $label'),
          onPressed: () {
            final n = TextEditingController();
            showDialog(context: c, builder: (_) => AlertDialog(
              backgroundColor: surf, title: Text('New $label'),
              content: TextField(controller: n, autofocus: true, decoration: const InputDecoration(labelText: 'Name')),
              actions: [TextButton(onPressed: () {
                if (n.text.trim().isNotEmpty) {
                  S.i.colls.add(Coll(DateTime.now().microsecondsSinceEpoch.toString(), n.text.trim(), kind, []));
                  S.i.save();
                }
                Navigator.pop(c);
              }, child: const Text('Create', style: TextStyle(color: red)))],
            ));
          }),
      ),
      Expanded(child: l.isEmpty
          ? Center(child: Text('No ${label.toLowerCase()}s yet.', style: const TextStyle(color: Colors.grey)))
          : ListView(children: [
              for (final k in l)
                ListTile(
                  leading: art(52),
                  title: Text(k.name),
                  subtitle: Text('${k.ids.length} tracks', style: const TextStyle(color: Colors.grey)),
                  trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
                    if (await confirm(c, 'Delete "${k.name}"? Tracks stay in your vault.')) {
                      S.i.colls.remove(k);
                      S.i.save();
                    }
                  }),
                  onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => TrackListPage(k.name,
                      () => [for (final id in k.ids) ...S.i.tracks.where((t) => t.id == id)], coll: k))),
                ),
            ])),
    ]);
  }
}

class Projects extends StatelessWidget {
  const Projects({super.key});
  @override
  Widget build(BuildContext c) {
    final m = <String, List<Track>>{};
    for (final t in S.i.tracks) {
      if (t.project.isNotEmpty) m.putIfAbsent(t.project, () => []).add(t);
    }
    return Column(children: [
      const ListTile(title: Text('Projects', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          subtitle: Text('Set a Project and Version on a track (••• menu) to group versions here.')),
      Expanded(child: m.isEmpty
          ? const Center(child: Text('No projects yet.', style: TextStyle(color: Colors.grey)))
          : ListView(children: [
              for (final e in m.entries)
                ListTile(
                  leading: art(52),
                  title: Text(e.key),
                  subtitle: Text('${e.value.length} version(s)', style: const TextStyle(color: Colors.grey)),
                  onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => TrackListPage(e.key,
                      () => (S.i.tracks.where((t) => t.project == e.key).toList()
                        ..sort((a, b) => a.added.compareTo(b.added)))))),
                ),
            ])),
    ]);
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext c) {
    final t = S.i.cur!;
    return InkWell(
      onTap: () => showModalBottomSheet(context: c, isScrollControlled: true, backgroundColor: bg,
          useSafeArea: true, builder: (_) => const FullPlayer()),
      child: Container(
        color: surf, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          art(40, playing: S.i.p.playing),
          const SizedBox(width: 12),
          Expanded(child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          StreamBuilder<bool>(stream: S.i.p.playingStream, builder: (_, s) => IconButton(
            icon: Icon(s.data == true ? Icons.pause : Icons.play_arrow, color: red),
            onPressed: () => s.data == true ? S.i.p.pause() : S.i.p.play())),
          IconButton(icon: const Icon(Icons.skip_next), onPressed: S.i.next),
        ]),
      ),
    );
  }
}

class FullPlayer extends StatelessWidget {
  const FullPlayer({super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
        final s = S.i, t = s.cur;
        if (t == null) return const SizedBox();
        return ListView(padding: const EdgeInsets.all(24), children: [
          Center(child: art(min(MediaQuery.of(c).size.width - 80, 320), playing: s.p.playing)),
          const SizedBox(height: 24),
          Text(t.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          Text([t.artist, t.project, t.version].where((e) => e.isNotEmpty).join(' · '),
              style: const TextStyle(color: Colors.grey)),
          StreamBuilder<Duration>(stream: s.p.positionStream, builder: (_, sn) {
            final pos = sn.data ?? Duration.zero, dur = s.p.duration ?? Duration.zero;
            final max = dur.inMilliseconds.toDouble();
            return Column(children: [
              Slider(
                activeColor: red,
                value: max <= 0 ? 0 : pos.inMilliseconds.clamp(0, dur.inMilliseconds).toDouble(),
                max: max <= 0 ? 1 : max,
                onChanged: (v) => s.p.seek(Duration(milliseconds: v.toInt())),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(fmt(pos)), Text(fmt(dur))]),
            ]);
          }),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton(icon: Icon(Icons.shuffle, color: s.shuffle ? red : null),
                onPressed: () { s.shuffle = !s.shuffle; s.notifyListeners(); }),
            IconButton(iconSize: 36, icon: const Icon(Icons.skip_previous), onPressed: s.prev),
            StreamBuilder<bool>(stream: s.p.playingStream, builder: (_, sn) => IconButton(
              iconSize: 64, color: red,
              icon: Icon(sn.data == true ? Icons.pause_circle_filled : Icons.play_circle_filled),
              onPressed: () => sn.data == true ? s.p.pause() : s.p.play())),
            IconButton(iconSize: 36, icon: const Icon(Icons.skip_next), onPressed: s.next),
            IconButton(icon: Icon(s.repeat == 2 ? Icons.repeat_one : Icons.repeat, color: s.repeat > 0 ? red : null),
                onPressed: () { s.repeat = (s.repeat + 1) % 3; s.notifyListeners(); }),
          ]),
          Center(child: TextButton(
            child: Text('Speed ${s.speed}x', style: const TextStyle(color: red)),
            onPressed: () {
              const v = [0.75, 1.0, 1.25, 1.5, 2.0];
              s.speed = v[(v.indexOf(s.speed) + 1) % v.length];
              s.p.setSpeed(s.speed);
              s.notifyListeners();
            })),
          if (t.notes.isNotEmpty) ...[
            const Divider(), const Text('Notes', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(t.notes, style: const TextStyle(color: Colors.grey)),
          ],
          TextButton.icon(icon: const Icon(Icons.edit), label: const Text('Edit details & notes'),
              onPressed: () => editTrack(c, t)),
          const SizedBox(height: 12),
          const Center(child: Text('VAULT  ·  by vendr', style: TextStyle(color: Colors.white24, letterSpacing: 3, fontSize: 11))),
        ]);
      });
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      Navigator.pushReplacement(context, PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 600),
          pageBuilder: (_, __, ___) => const Shell(),
          transitionsBuilder: (_, an, __, ch) => FadeTransition(opacity: an, child: ch)));
    });
  }
  @override
  void dispose() { a.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => Scaffold(body: Center(child: AnimatedBuilder(animation: a, builder: (_, __) {
        final t = Curves.easeOutCubic.transform(a.value);
        return Opacity(opacity: t, child: Transform.scale(scale: .9 + .1 * t, child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 90, height: 90,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: red, width: 2),
                  boxShadow: [BoxShadow(color: red.withOpacity(.5 * t), blurRadius: 50, spreadRadius: 4)]),
              child: const Icon(Icons.lock, color: red, size: 40)),
          const SizedBox(height: 28),
          const Text('VAULT', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: 12, shadows: [Shadow(color: red, blurRadius: 28)])),
          const SizedBox(height: 8),
          const Text('by vendr', style: TextStyle(fontSize: 16, letterSpacing: 6, color: Colors.white70)),
          const SizedBox(height: 20),
          const Text('Your music. Your world. Your vault.', style: TextStyle(fontSize: 12, color: Colors.grey)),
        ])));
      })));
}

class Eq extends StatefulWidget {
  final double size;
  const Eq(this.size, {super.key});
  @override
  State<Eq> createState() => _EqState();
}

class _EqState extends State<Eq> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() { a.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => AnimatedBuilder(animation: a, builder: (_, __) => SizedBox(
        width: widget.size, height: widget.size,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (int i = 0; i < 4; i++)
            Container(width: widget.size / 8,
                height: widget.size * (.25 + .75 * (.5 + .5 * sin(2 * pi * a.value + i * 1.7))),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2))),
        ])));
}
