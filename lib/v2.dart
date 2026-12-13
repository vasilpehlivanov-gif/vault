import 'dart:math';
import 'dart:ui' show MaskFilter, BlurStyle;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'home.dart';

const float = Color(0xFF252525), grey = Color(0xFF929292), deep = Color(0xFFA30F26);
const kinds = ['Single', 'EP', 'Album', 'Mixtape', 'Demo', 'Snippet', 'Freestyle', 'Instrumental', 'Feature', 'Unreleased', 'Other'];
const mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String kindLabel(String k) => k == 'album' ? 'Album' : k == 'playlist' ? 'Playlist' : k.isEmpty ? 'Collection' : k;

String dstr(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${mon[d.month - 1]} ${d.day}, ${d.year}';
}

List<Track> tracksOf(Coll? k) => k == null
    ? ([...S.i.tracks]..sort((a, b) => b.added.compareTo(a.added)))
    : [for (final id in k.ids) ...S.i.tracks.where((t) => t.id == id)];

void go(BuildContext c, Widget p) => Navigator.push(c, PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, __, ___) => p,
    transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(.06, 0), end: Offset.zero)
            .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: ch))));

Widget? mini() => S.i.cur == null ? null : SafeArea(child: MiniPlayer());

class Press extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const Press({super.key, required this.child, required this.onTap});
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool d = false;
  @override
  Widget build(BuildContext c) => GestureDetector(
      onTapDown: (_) => setState(() => d = true),
      onTapUp: (_) => setState(() => d = false),
      onTapCancel: () => setState(() => d = false),
      onTap: widget.onTap,
      child: AnimatedScale(scale: d ? .96 : 1, duration: const Duration(milliseconds: 120), child: widget.child));
}

class LogoPainter extends CustomPainter {
  final double glow, lock;
  LogoPainter(this.glow, this.lock);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final v = Path()
      ..moveTo(0, 0)
      ..lineTo(.17 * w, 0)
      ..lineTo(.33 * w, .66 * h)
      ..lineTo(.49 * w, 0)
      ..lineTo(.66 * w, 0)
      ..lineTo(.41 * w, h)
      ..lineTo(.25 * w, h)
      ..close();
    final blur = w * (.05 + .12 * glow);
    c.drawPath(v, Paint()..color = red.withOpacity(.85 * glow)..maskFilter = MaskFilter.blur(BlurStyle.normal, blur));
    c.drawPath(v, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [red, deep]).createShader(Rect.fromLTWH(0, 0, w, h)));
    if (lock <= 0) return;
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(.78 * w, .58 * h, .22 * w, .34 * h), Radius.circular(w * .03));
    final arc = Rect.fromLTWH(.82 * w, .34 * h, .14 * w, .24 * h);
    void lockPass(Color col, MaskFilter? mf) {
      final fill = Paint()..color = col..maskFilter = mf;
      final st = Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = w * .035
        ..strokeCap = StrokeCap.round..maskFilter = mf;
      c.drawRRect(body, fill);
      c.drawArc(arc, pi, pi, false, st);
      c.drawLine(Offset(.82 * w, .46 * h), Offset(.82 * w, .58 * h), st);
      c.drawLine(Offset(.96 * w, .46 * h), Offset(.96 * w, .58 * h), st);
    }
    lockPass(red.withOpacity(.7 * glow * lock), MaskFilter.blur(BlurStyle.normal, blur * .7));
    lockPass(red.withOpacity(lock), null);
  }
  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}

class Splash2 extends StatefulWidget {
  const Splash2({super.key});
  @override
  State<Splash2> createState() => _Splash2State();
}

class _Splash2State extends State<Splash2> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();
  double iv(double x, double y) => Interval(x, y, curve: Curves.easeOutCubic).transform(a.value);
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2300), () {
      if (!mounted) return;
      Navigator.pushReplacement(context, PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, __, ___) => const Shell2(),
          transitionsBuilder: (_, an, __, ch) => FadeTransition(opacity: an, child: ch)));
    });
  }
  @override
  void dispose() { a.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => Scaffold(backgroundColor: Colors.black, body: Center(child: AnimatedBuilder(animation: a, builder: (_, __) {
        final amb = iv(0, .3), vv = iv(.15, .45), lk = iv(.4, .55), gl = .35 * vv + .65 * iv(.5, .7);
        return Stack(alignment: Alignment.center, children: [
          Container(width: 380, height: 380, decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: RadialGradient(colors: [red.withOpacity(.2 * amb * (.5 + .5 * gl)), Colors.transparent]))),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Opacity(opacity: vv, child: Transform.scale(scale: .92 + .08 * vv,
                child: CustomPaint(size: const Size(120, 96), painter: LogoPainter(gl, lk)))),
            const SizedBox(height: 28),
            Opacity(opacity: iv(.6, .8), child: const Text('VAULT', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 12))),
            const SizedBox(height: 6),
            Opacity(opacity: iv(.75, .92), child: const Text('by vendr', style: TextStyle(fontSize: 14, letterSpacing: 5, color: grey))),
          ]),
        ]);
      })));
}

class Shell2 extends StatelessWidget {
  const Shell2({super.key});
  @override
  Widget build(BuildContext c) => const AppleShell();
}

class Library extends StatefulWidget {
  const Library({super.key});
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  String f = 'ALL';
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
        final all = S.i.colls;
        final labels = <String>{'ALL', 'SINGLE', 'EP', 'ALBUM', 'MIXTAPE', 'DEMO',
          ...all.map((k) => kindLabel(k.kind).toUpperCase()).where((e) => e != 'COLLECTION')}.toList();
        final shown = f == 'ALL' ? all : all.where((k) => kindLabel(k.kind).toUpperCase() == f).toList();
        final items = <Coll?>[if (f == 'ALL') null, ...shown];
        final w = MediaQuery.of(c).size.width;
        final cols = w > 900 ? 5 : w > 600 ? 4 : 2;
        return Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 8, 4), child: Row(children: [
            CustomPaint(size: const Size(30, 24), painter: LogoPainter(.5, 1)),
            const SizedBox(width: 12),
            const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('VAULT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 4, fontSize: 18)),
              Text('by vendr', style: TextStyle(fontSize: 10, letterSpacing: 2, color: grey)),
            ]),
            const Spacer(),
            IconButton(icon: const Icon(Icons.search), onPressed: () => go(c, const SearchPage())),
            IconButton(icon: const Icon(Icons.settings_outlined), onPressed: () => go(c, const SettingsPage())),
          ])),
          SizedBox(height: 44, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final l in labels)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: GestureDetector(
                onTap: () { HapticFeedback.selectionClick(); setState(() => f = l); },
                child: AnimatedContainer(duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14), alignment: Alignment.center,
                  decoration: BoxDecoration(color: f == l ? red.withOpacity(.15) : surf, borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: f == l ? red : Colors.transparent)),
                  child: Text(l, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1, color: f == l ? red : grey))),
              )),
          ])),
          Expanded(child: S.i.tracks.isEmpty && all.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CustomPaint(size: const Size(80, 64), painter: LogoPainter(.7, 1)),
                  const SizedBox(height: 20),
                  const Text('Your vault is empty', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                  const SizedBox(height: 6),
                  const Text('Tap Add to import your first track', style: TextStyle(color: grey)),
                ]))
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: .72),
                  itemCount: items.length,
                  itemBuilder: (_, i) => Appear(i, child: collTile(c, items[i])))),
        ]);
      });
}

Widget collTile(BuildContext c, Coll? k) {
  final l = tracksOf(k);
  return Press(
    onTap: () => go(c, AlbumPage(k)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AspectRatio(aspectRatio: 1, child: LayoutBuilder(builder: (_, bc) => Stack(children: [
        k == null ? allCover(bc.maxWidth) : cover(l, bc.maxWidth),
        Positioned(right: 8, bottom: 8, child: GestureDetector(
          onTap: () { if (l.isNotEmpty) { HapticFeedback.mediumImpact(); S.i.shuffle = false; S.i.play(l, 0); } },
          child: Container(width: 36, height: 36,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xCC101010)),
              child: const Icon(Icons.play_arrow, size: 22)))),
      ]))),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k?.name ?? 'All Songs', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${k == null ? 'Library' : kindLabel(k.kind)} · ${l.length}', style: const TextStyle(color: grey, fontSize: 12)),
        ])),
        if (k != null) collMenu(c, k),
      ]),
    ]),
  );
}

Widget collMenu(BuildContext c, Coll k, {bool pop = false}) => PopupMenuButton<String>(
    padding: EdgeInsets.zero, color: float, icon: const Icon(Icons.more_horiz, size: 20),
    onSelected: (v) async {
      if (v == 'e') collDialog(c, k: k);
      if (v == 'd' && await confirm(c, 'Delete "${k.name}"? Songs stay in your vault.')) {
        if (pop) Navigator.pop(c);
        S.i.colls.remove(k);
        S.i.save();
      }
    },
    itemBuilder: (_) => const [PopupMenuItem(value: 'e', child: Text('Edit')), PopupMenuItem(value: 'd', child: Text('Delete'))]);

Widget _mi(IconData i, String t, String s, VoidCallback f) => InkWell(onTap: f, child: Padding(padding: const EdgeInsets.all(16),
    child: Row(children: [
      Icon(i, color: red),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 2)),
        Text(s, style: const TextStyle(color: grey, fontSize: 12)),
      ])),
    ])));

void addMenu(BuildContext c) {
  showGeneralDialog(context: c, barrierDismissible: true, barrierLabel: 'close', barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) => Align(alignment: Alignment.bottomCenter, child: Padding(
      padding: const EdgeInsets.only(bottom: 110),
      child: Material(color: Colors.transparent, child: Container(width: 300,
        decoration: BoxDecoration(color: const Color(0xF0252525), borderRadius: BorderRadius.circular(22),
            border: Border.all(color: red.withOpacity(.3)), boxShadow: [BoxShadow(color: red.withOpacity(.15), blurRadius: 30)]),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _mi(Icons.file_download_outlined, 'IMPORT', 'Add audio files from your device', () async {
            Navigator.pop(ctx);
            toast(c, await S.i.import());
          }),
          const Divider(height: 1, color: Colors.white10),
          _mi(Icons.library_music_outlined, 'PROJECT', 'Create a new collection', () { Navigator.pop(ctx); collDialog(c); }),
        ]))))),
    transitionBuilder: (_, a, __, ch) => FadeTransition(opacity: a, child: ScaleTransition(
        scale: Tween(begin: .9, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        alignment: Alignment.bottomCenter, child: ch)));
}

void collDialog(BuildContext c, {Coll? k}) {
  final n = TextEditingController(text: k?.name ?? '');
  String kind = k == null || k.kind.isEmpty ? '' : kindLabel(k.kind);
  final opts = {...kinds, if (kind.isNotEmpty) kind};
  showModalBottomSheet(context: c, isScrollControlled: true, useSafeArea: true, backgroundColor: surf,
    builder: (_) => StatefulBuilder(builder: (ctx, set) => Padding(
      padding: EdgeInsets.fromLTRB(22, 22, 22, MediaQuery.of(ctx).viewInsets.bottom + 28),
      child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(k == null ? 'New project' : 'Edit project', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        TextField(controller: n, cursorColor: red, style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(hintText: 'Project name', filled: true, fillColor: bg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
        const SizedBox(height: 18),
        const Text('TAG', style: TextStyle(color: grey, fontSize: 11, letterSpacing: 2)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 10, children: [
          for (final o in opts) tagChip(o, kind == o, () => set(() => kind = kind == o ? '' : o)),
        ]),
        const SizedBox(height: 24),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)),
          onPressed: () {
            final name = n.text.trim();
            if (name.isEmpty) return;
            if (k == null) {
              S.i.colls.add(Coll(DateTime.now().microsecondsSinceEpoch.toString(), name, kind, []));
            } else {
              k.name = name;
              k.kind = kind;
            }
            S.i.save();
            Navigator.pop(ctx);
          }, child: Text(k == null ? 'Create' : 'Save')),
      ])))));
}

class CollPage extends StatelessWidget {
  final Coll? k;
  const CollPage(this.k, {super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
        final kk = k;
        if (kk != null && !S.i.colls.contains(kk)) return const Scaffold();
        final l = tracksOf(kk);
        return Scaffold(
          appBar: AppBar(actions: [
            IconButton(icon: const Icon(Icons.search), onPressed: () => go(c, const SearchPage())),
            if (kk != null) collMenu(c, kk, pop: true),
          ]),
          bottomNavigationBar: Navigator.canPop(c) ? mini() : null,
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            Center(child: art(min(MediaQuery.of(c).size.width - 100, 260))),
            const SizedBox(height: 18),
            Text(kk?.name ?? 'All Songs', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text('${kk == null ? 'Library' : kindLabel(kk.kind)} · ${l.length} tracks', style: const TextStyle(color: grey)),
            const SizedBox(height: 16),
            Align(alignment: Alignment.centerLeft, child: GestureDetector(
              onTap: l.isEmpty ? null : () { HapticFeedback.mediumImpact(); S.i.shuffle = false; S.i.play(l, 0); },
              child: Container(width: 60, height: 60,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: red, boxShadow: [BoxShadow(color: red.withOpacity(.4), blurRadius: 20)]),
                  child: const Icon(Icons.play_arrow, size: 34)))),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: float, foregroundColor: Colors.white, padding: const EdgeInsets.all(14)),
              icon: const Icon(Icons.add),
              label: Text(kk == null ? 'Import' : 'Add Tracks'),
              onPressed: kk == null ? () async => toast(c, await S.i.import()) : () => pickTracks(c, kk))),
            const SizedBox(height: 8),
            if (l.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No tracks yet', style: TextStyle(color: grey)))),
            for (int i = 0; i < l.length; i++) Appear(i, child: trow(c, l[i], l, n: i + 1, from: kk)),
          ]),
        );
      });
}

Widget trow(BuildContext c, Track t, List<Track> list, {int? n, Coll? from}) {
  final playing = S.i.cur?.id == t.id;
  return ListTile(
    contentPadding: EdgeInsets.zero,
    leading: n != null
        ? SizedBox(width: 28, child: Center(child: playing ? const Eq(18) : Text('$n', style: const TextStyle(color: grey))))
        : art(44, playing: playing),
    title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: playing ? red : null)),
    subtitle: Text([dstr(t.added), if (t.version.isNotEmpty) t.version].join(' · '), style: const TextStyle(color: grey, fontSize: 12)),
    onTap: () { HapticFeedback.selectionClick(); S.i.play(list, list.indexOf(t)); },
    trailing: IconButton(icon: const Icon(Icons.more_horiz), onPressed: () => trackMenu2(c, t, from: from)),
  );
}

void trackMenu2(BuildContext c, Track t, {Coll? from}) {
  Widget row(IconData i, String s, VoidCallback f, {Color? col}) => ListTile(
      leading: Icon(i, color: col), title: Text(s, style: TextStyle(color: col)),
      onTap: () { Navigator.pop(c); f(); });
  showModalBottomSheet(context: c, backgroundColor: float, builder: (_) => SafeArea(child: Wrap(children: [
    row(Icons.play_arrow, 'Play', () => S.i.play([t], 0)),
    row(Icons.edit_outlined, 'Edit details, rename & tags', () => editTrack(c, t)),
    row(Icons.playlist_add, 'Add to collection', () => addToColl(c, t)),
    if (from != null) row(Icons.remove_circle_outline, 'Remove from this collection', () { from.ids.remove(t.id); S.i.save(); }),
    row(Icons.delete_outline, 'Delete', () async {
      if (await confirm(c, 'Delete "${t.title}"? The audio file will be removed.')) S.i.delete(t);
    }, col: red),
  ])));
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchState();
}

class _SearchState extends State<SearchPage> {
  String q = '';
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
        final ts = q.isEmpty ? <Track>[] : S.i.tracks.where((t) =>
            '${t.title} ${t.artist} ${t.project} ${t.version} ${t.tags.join(' ')}'.toLowerCase().contains(q)).toList();
        final cs = q.isEmpty ? <Coll>[] : S.i.colls.where((k) => '${k.name} ${kindLabel(k.kind)}'.toLowerCase().contains(q)).toList();
        return Scaffold(
          appBar: AppBar(title: TextField(autofocus: true,
              onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
              decoration: const InputDecoration(hintText: 'Search songs, collections, tags', border: InputBorder.none))),
          bottomNavigationBar: Navigator.canPop(c) ? mini() : null,
          body: q.isEmpty
              ? const Center(child: Text('Search your vault', style: TextStyle(color: grey)))
              : ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                  if (cs.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 12), child: Text('COLLECTIONS', style: TextStyle(color: grey, letterSpacing: 2, fontSize: 12))),
                  for (final k in cs)
                    ListTile(contentPadding: EdgeInsets.zero, leading: art(44), title: Text(k.name),
                        subtitle: Text(kindLabel(k.kind), style: const TextStyle(color: grey)), onTap: () => go(c, AlbumPage(k))),
                  if (ts.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 12), child: Text('SONGS', style: TextStyle(color: grey, letterSpacing: 2, fontSize: 12))),
                  for (final t in ts) trow(c, t, ts),
                  if (cs.isEmpty && ts.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('Nothing found', style: TextStyle(color: grey)))),
                ]),
        );
      });
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(children: [
          ListTile(title: const Text('Songs'), trailing: Text('${S.i.tracks.length}')),
          ListTile(title: const Text('Collections'), trailing: Text('${S.i.colls.length}')),
          ListTile(title: const Text('Storage used'), trailing: Text('${(S.i.bytes / 1048576).toStringAsFixed(1)} MB')),
          const SizedBox(height: 40),
          Center(child: CustomPaint(size: const Size(60, 48), painter: LogoPainter(.6, 1))),
          const SizedBox(height: 12),
          const Center(child: Text('VAULT  ·  by vendr', style: TextStyle(color: grey, letterSpacing: 3, fontSize: 12))),
        ]),
      );
}
