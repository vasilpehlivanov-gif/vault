import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'v2.dart';
import 'home.dart';
import 'cfg.dart';
import 'glass.dart';

/// Custom project covers, stored by file name so they survive app updates.
class Covers {
  static File get _db => File('${S.i.dir.path}/covers.json');
  static Map<String, String>? _m;
  static Map<String, String> get m {
    if (_m == null) {
      try {
        _m = Map<String, String>.from(jsonDecode(_db.readAsStringSync()));
      } catch (_) {
        _m = {};
      }
    }
    return _m!;
  }
  static File? of(Coll k) {
    final n = m[k.id];
    if (n == null) return null;
    final f = File('${S.i.dir.path}/covers/$n');
    return f.existsSync() ? f : null;
  }
  static Future<void> pick(Coll k) async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image);
    final src = r?.files.single.path;
    if (src == null) return;
    await Directory('${S.i.dir.path}/covers').create(recursive: true);
    final name = '${k.id}_${DateTime.now().millisecondsSinceEpoch}.${r!.files.single.extension ?? 'jpg'}';
    await File(src).copy('${S.i.dir.path}/covers/$name');
    _put(k, name);
  }
  static void _put(Coll k, String? name) {
    name == null ? m.remove(k.id) : m[k.id] = name;
    _db.writeAsStringSync(jsonEncode(m));
    S.i.save();
  }
}

/// The song's own artwork, or else the cover of a project that contains it.
String artPath(Track t) {
  if (t.artwork.isNotEmpty && File(t.artwork).existsSync()) return t.artwork;
  for (final k in S.i.colls) {
    if (!k.ids.contains(t.id)) continue;
    final f = Covers.of(k);
    if (f != null) return f.path;
  }
  return '';
}

Widget collCover(Coll? k, double size) {
  if (k == null) return allCover(size);
  final f = Covers.of(k);
  if (f == null) return cover(tracksOf(k), size);
  return ClipRRect(borderRadius: BorderRadius.circular(12),
      child: Image.file(f, width: size, height: size, fit: BoxFit.cover));
}

class CoverPage extends StatelessWidget {
  final Coll k;
  const CoverPage(this.k, {super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) => Scaffold(
    appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Cover'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))]),
    body: SafeArea(child: Padding(padding: const EdgeInsets.all(28), child: Column(children: [
      Expanded(child: LayoutBuilder(builder: (_, b) => Center(child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: KeyedSubtree(key: ValueKey(Covers.m[k.id]), child: collCover(k, min(b.maxWidth, b.maxHeight))))))),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)),
          onPressed: () => Covers.pick(k), icon: const Icon(Icons.add_photo_alternate), label: const Text('Add Photo'))),
      if (Covers.of(k) != null) TextButton(onPressed: () => Covers._put(k, null), child: const Text('Remove photo')),
    ]))),
  ));
}

/// Cover with a record that slides out and spins while this project plays.
class Vinyl extends StatefulWidget {
  final Coll? k;
  final double size;
  const Vinyl(this.k, this.size, {super.key});
  @override
  State<Vinyl> createState() => _VinylState();
}

class _VinylState extends State<Vinyl> with SingleTickerProviderStateMixin {
  late final spin = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => StreamBuilder<bool>(stream: S.i.p.playingStream, builder: (_, __) {
    final on = S.i.p.playing && tracksOf(widget.k).any((t) => t.id == S.i.cur?.id);
    if (!on) {
      spin.stop();
    } else if (!spin.isAnimating) {
      spin.repeat();
    }
    final s = widget.size;
    return TweenAnimationBuilder<double>(tween: Tween(end: on ? 1 : 0),
      duration: const Duration(milliseconds: 700), curve: Curves.easeOutCubic,
      builder: (_, v, __) => SizedBox(width: s * 1.3, height: s, child: Stack(children: [
        Positioned(left: s * .15 + v * s * .12, top: s * .04, child: RotationTransition(turns: spin,
          child: Container(width: s * .92, height: s * .92, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: const SweepGradient(
                colors: [Color(0xFF111111), Color(0xFF555555), Color(0xFF111111), Color(0xFF555555), Color(0xFF111111)])),
            child: CircleAvatar(radius: s * .15, backgroundColor: red,
                child: CircleAvatar(radius: s * .02, backgroundColor: Colors.black))))),
        Positioned(left: s * (.15 - v * .12), top: 0, child: collCover(widget.k, s)),
      ])));
  });
}

class Favs {
  static File get _f => File('${S.i.dir.path}/favs.json');
  static Set<String>? _s;
  static Set<String> get ids {
    if (_s == null) {
      try {
        _s = Set<String>.from(jsonDecode(_f.readAsStringSync()));
      } catch (_) {
        _s = {};
      }
    }
    return _s!;
  }
  static void toggle(Track t) {
    ids.contains(t.id) ? ids.remove(t.id) : ids.add(t.id);
    _f.writeAsStringSync(jsonEncode(ids.toList()));
    S.i.save();
  }
  static List<Track> get tracks => S.i.tracks.where((t) => ids.contains(t.id)).toList();
}

/// Artist profile pictures, stored by file name so they survive app updates.
class Pfps {
  static File get _db => File('${S.i.dir.path}/pfps.json');
  static Map<String, String>? _m;
  static Map<String, String> get m {
    if (_m == null) {
      try {
        _m = Map<String, String>.from(jsonDecode(_db.readAsStringSync()));
      } catch (_) {
        _m = {};
      }
    }
    return _m!;
  }
  static String key(String n) => n.trim().toLowerCase();
  static String? file(String name) => m[key(name)];
  static File? of(String name) {
    final n = m[key(name)];
    if (n == null) return null;
    final f = File('${S.i.dir.path}/pfps/$n');
    return f.existsSync() ? f : null;
  }
  static Future<void> pick(String name) async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image);
    final src = r?.files.single.path;
    if (src == null) return;
    await Directory('${S.i.dir.path}/pfps').create(recursive: true);
    final safe = key(name).replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final out = '${safe}_${DateTime.now().millisecondsSinceEpoch}.${r!.files.single.extension ?? 'jpg'}';
    await File(src).copy('${S.i.dir.path}/pfps/$out');
    _put(name, out);
  }
  static void remove(String name) => _put(name, null);
  static void _put(String name, String? file) {
    file == null ? m.remove(key(name)) : m[key(name)] = file;
    _db.writeAsStringSync(jsonEncode(m));
    S.i.save();
  }
}

/// Round artist photo, or the first letter on an accent gradient.
Widget artistAvatar(String name, double size) {
  final f = Pfps.of(name);
  return ClipOval(child: SizedBox(width: size, height: size, child: f == null
      ? DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [red, deep])),
          child: Center(child: Text(name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
              style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w800))))
      : Image.file(f, fit: BoxFit.cover, gaplessPlayback: true)));
}

void artistSheet(BuildContext c, String name) => showGlass(c, (x) => ListenableBuilder(listenable: S.i, builder: (_, __) => Column(
    mainAxisSize: MainAxisSize.min, children: [
  const SizedBox(height: 8),
  AnimatedSwitcher(duration: const Duration(milliseconds: 420),
      transitionBuilder: (w, a) => ScaleTransition(scale: a.drive(CurveTween(curve: Curves.easeOutBack)), child: FadeTransition(opacity: a, child: w)),
      child: KeyedSubtree(key: ValueKey(Pfps.file(name) ?? ''), child: artistAvatar(name, 112))),
  const SizedBox(height: 12),
  Text(name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
  const SizedBox(height: 10),
  glassItem(Icons.photo_library_rounded, 'Choose photo', () => Pfps.pick(name)),
  if (Pfps.file(name) != null) glassItem(Icons.delete_outline_rounded, 'Remove photo', () => Pfps.remove(name), color: red, n: 1),
  const SizedBox(height: 10),
])));

/// Sleep timer: fades the volume out over the last few seconds, then pauses.
class Sleep extends ChangeNotifier {
  static final Sleep i = Sleep._();
  Sleep._();
  Timer? _t;
  DateTime? end;
  double _vol = 1;
  bool get on => end != null;
  Duration get left => end == null ? Duration.zero : end!.difference(DateTime.now());

  void set(Duration d) {
    cancel();
    _vol = S.i.p.volume;
    end = DateTime.now().add(d);
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    notifyListeners();
  }

  void cancel() {
    final was = _t != null;
    _t?.cancel();
    _t = null;
    end = null;
    if (was) S.i.p.setVolume(_vol);
    notifyListeners();
  }

  void _tick() {
    final l = left;
    if (l <= Duration.zero) {
      S.i.p.pause();
      cancel();
      return;
    }
    if (l.inSeconds < 8) S.i.p.setVolume(_vol * l.inMilliseconds / 8000);
    notifyListeners();
  }
}
