import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'beats.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'v2.dart';
import 'stats.dart';
import 'glass.dart';
import 'tabbar.dart';
import 'cfg.dart';
import 'extra.dart';

const _big = TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -.5);
const _head = TextStyle(fontSize: 21, fontWeight: FontWeight.w700);
const _dim = TextStyle(color: grey, fontSize: 13);

Widget cover(List<Track> l, double size) {
  for (final t in l) {
    final path = artPath(t);
    if (path.isNotEmpty) {
      return ClipRRect(borderRadius: BorderRadius.circular(12),
          child: Image.file(File(path), width: size, height: size, fit: BoxFit.cover));
    }
  }
  return art(size);
}

Widget _title(String s, [Widget? action]) => Padding(padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
    child: Row(children: [Expanded(child: Text(s, style: _big.copyWith(fontSize: Cfg.d('heading')))), if (action != null) action]));

class AppleShell extends StatefulWidget {
  const AppleShell({super.key});
  @override
  State<AppleShell> createState() => _ShellState();
}

class _ShellState extends State<AppleShell> {
  int tab = Cfg.m['start']!.toInt();
  @override
  void initState() {
    super.initState();
    Stats.i.start();
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) => ambient(Scaffold(
    backgroundColor: Colors.transparent,
    extendBody: true,
    body: SafeArea(bottom: false, child: AnimatedSwitcher(duration: const Duration(milliseconds: 250),
      child: KeyedSubtree(key: ValueKey(tab),
          child: [HomeTab(), LibraryTab(), StatsPage(), SearchPage(), BeatsPage()][tab]))),
    bottomNavigationBar: SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const MiniPlayer(),
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: LiquidBar(tab: tab, onTab: (i) => setState(() => tab = i))),
    ])),
  )));
}

Widget _shelf(BuildContext c, String name, List<Track> l) => l.isEmpty ? const SizedBox() : Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
  Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 10), child: Text(name, style: _head)),
  SizedBox(height: Cfg.d('shelf') + 58, child: ListView.separated(scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20), itemCount: min(l.length, Cfg.d('count').round()),
      separatorBuilder: (_, __) => const SizedBox(width: 14),
      itemBuilder: (_, i) => Appear(i, child: Press(onTap: () => S.i.play(l, i),
          child: SizedBox(width: Cfg.d('shelf'), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            cover([l[i]], Cfg.d('shelf')),
            const SizedBox(height: 8),
            Text(l[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(l[i].artist.isEmpty ? 'VAULT' : l[i].artist, maxLines: 1, style: _dim),
          ])))))),
]);

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});
  @override
  Widget build(BuildContext c) => ListView(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).padding.bottom + 16), children: [
    _title('Home', IconButton(icon: const Icon(Icons.settings_outlined), onPressed: () => go(c, const SettingsPage()))),
    if (Cfg.on('recent')) _shelf(c, 'Recently Played', Stats.i.lastPlayed),
    _shelf(c, 'Favourites', Favs.tracks),
    if (Cfg.on('projects')) const Padding(padding: EdgeInsets.fromLTRB(20, 18, 20, 10), child: Text('Your Projects', style: _head)),
    for (final (i, k) in <Coll?>[if (Cfg.on('projects')) ...[null, ...S.i.colls]].indexed)
      Appear(i, child: Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: Glass(radius: 22,
        child: ListTile(contentPadding: const EdgeInsets.all(10),
          leading: collCover(k, Cfg.d('thumb')),
          title: Text(k?.name ?? 'All Songs', maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${k == null ? 'Library' : kindLabel(k.kind)} · ${tracksOf(k).length} songs', style: _dim),
          trailing: const Icon(Icons.chevron_right, color: grey),
          onTap: () => go(c, AlbumPage(k)))))),
  ]);
}

class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});
  @override
  State<LibraryTab> createState() => _VaultTabState();
}

class _VaultTabState extends State<LibraryTab> {
  String f = 'All';
  @override
  Widget build(BuildContext c) {
    final tags = <String>{'All', 'Single', 'EP', 'Album', 'Mixtape', 'Demo',
      for (final k in S.i.colls) if (kinds.contains(kindLabel(k.kind))) kindLabel(k.kind)};
    final items = <Coll?>[if (f == 'All') null, ...S.i.colls.where((k) => f == 'All' || kindLabel(k.kind) == f)];
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: _title('Vault',
          IconButton(icon: Icon(Icons.add, color: red, size: 30), onPressed: () => addMenu(c)))),
      SliverToBoxAdapter(child: SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16), children: [
        for (final t in tags) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: tagChip(t, f == t, () => setState(() => f = t))),
      ]))),
      if (items.isEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(48),
          child: Text('No $f projects yet', textAlign: TextAlign.center, style: _dim))),
      SliverPadding(padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(c).padding.bottom + 20), sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: Cfg.d('grid'), crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: .74),
        delegate: SliverChildBuilderDelegate((_, i) => Appear(i, key: ValueKey('$f$i'), child: collTile(c, items[i])), childCount: items.length))),
    ]);
  }
}

Widget tagChip(String s, bool on, VoidCallback f) => GestureDetector(
    onTap: () { buzz(); f(); },
    child: AnimatedContainer(duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(colors: on ? [red, deep] : const [surf, surf]),
          border: Border.all(color: on ? red : Colors.white12)),
      child: Text(s, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Colors.white : grey))));

Widget allCover(double size) => Container(width: size, height: size, alignment: Alignment.center,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF3A0A12), Color(0xFF0D0B0E)]),
        border: Border.all(color: red.withOpacity(.35))),
    child: CustomPaint(size: Size(size * .55, size * .44), painter: LogoPainter(.8, 1)));

void reorder(BuildContext c, Coll k) => showGlass(c, (_) => StatefulBuilder(builder: (ctx, set) {
      final l = tracksOf(k);
      return FractionallySizedBox(heightFactor: .92, child: Column(children: [
        ListTile(title: const Text('Change order', style: _head), subtitle: const Text('Drag the handles', style: _dim),
            trailing: TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))),
        Expanded(child: ReorderableListView(buildDefaultDragHandles: false,
          onReorder: (from, to) {
            final ids = [for (final t in l) t.id];
            if (to > from) to--;
            ids.insert(to, ids.removeAt(from));
            k.ids..clear()..addAll(ids);
            S.i.save();
            set(() {});
          },
          children: [
            for (int i = 0; i < l.length; i++) ListTile(key: ValueKey(l[i].id), leading: cover([l[i]], 44),
                title: Text(l[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: ReorderableDragStartListener(index: i, child: const Padding(
                    padding: EdgeInsets.all(12), child: Icon(Icons.drag_handle)))),
          ])),
      ]));
    }));

class AlbumPage extends StatelessWidget {
  final Coll? k;
  const AlbumPage(this.k, {super.key});

  /// Blurred artwork that glows behind the glass, faded out toward the bottom.
  Widget _backdrop(Coll? kk, double w) => Positioned(top: 0, left: 0, right: 0, height: 560,
      child: IgnorePointer(child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.white, Colors.transparent]).createShader(r),
          child: Opacity(opacity: .5, child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60, tileMode: TileMode.decal),
              child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: collCover(kk, 400)))))));

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
    final kk = k;
    if (kk != null && !S.i.colls.contains(kk)) return const Scaffold();
    final l = tracksOf(kk);
    final w = MediaQuery.of(c).size.width;
    final size = min(w - 110, 290.0);
    final top = MediaQuery.of(c).padding.top + 64;
    return ambient(Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent, scrolledUnderElevation: 0,
        automaticallyImplyLeading: false, toolbarHeight: 64, leadingWidth: 70,
        leading: Padding(padding: const EdgeInsets.only(left: 16),
            child: Align(alignment: Alignment.centerLeft,
                child: GlassCircle(icon: Icons.arrow_back_ios_new_rounded, onTap: () => Navigator.maybePop(c)))),
        actions: [
          if (kk != null) Padding(padding: const EdgeInsets.only(right: 16), child: GlassActions(children: [
            glassIcon(Icons.swap_vert_rounded, () => reorder(c, kk), label: 'Change order'),
            glassIcon(Icons.image_outlined, () => go(c, CoverPage(kk)), label: 'Cover'),
            glassIcon(Icons.more_horiz_rounded, () => collSheet(c, kk, pop: true), label: 'More'),
          ])),
        ],
      ),
      bottomNavigationBar: mini(),
      body: Stack(children: [
        _backdrop(kk, w),
        ListView(padding: EdgeInsets.fromLTRB(20, top + 4, 20, S.i.cur == null ? 40 : 130), children: [
          Center(child: GestureDetector(onTap: kk == null ? null : () => go(c, CoverPage(kk)),
              child: Vinyl(kk, min(size, (w - 40) / 1.3)))),
          const SizedBox(height: 22),
          Text(kk?.name ?? 'All Songs', textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.3)),
          const SizedBox(height: 2),
          Text('${kk == null ? 'Library' : kindLabel(kk.kind)} · ${l.length} songs', textAlign: TextAlign.center, style: _dim),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: GlassButton(icon: Icons.play_arrow_rounded, label: 'Play',
                onTap: () { if (l.isNotEmpty) { S.i.shuffle = false; S.i.play(l, 0); } })),
            const SizedBox(width: 12),
            Expanded(child: GlassButton(icon: Icons.shuffle_rounded, label: 'Shuffle',
                onTap: () { if (l.isNotEmpty) { S.i.shuffle = true; S.i.play(l, Random().nextInt(l.length)); } })),
          ]),
          const SizedBox(height: 12),
          for (int i = 0; i < l.length; i++) Appear(i, child: trow(c, l[i], l, n: i + 1, from: kk)),
          const SizedBox(height: 14),
          Center(child: SizedBox(width: 190, child: GlassButton(icon: Icons.add_rounded, label: 'Add Songs', height: 48,
              onTap: () async { if (kk == null) { toast(c, await S.i.import()); } else { pickTracks(c, kk); } }))),
        ]),
      ]),
    ));
  });
}

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsState();
}

class _StatsState extends State<StatsPage> {
  int days = 7;

  /// Numbers count up from zero, and count from the old value when the range changes.
  Widget _count(num v, TextStyle s, {String suffix = ''}) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: v.toDouble()), duration: const Duration(milliseconds: 1000), curve: Curves.easeOutCubic,
      builder: (_, x, __) => Text('${x.round()}$suffix', style: s));

  int _streak() {
    final now = DateTime.now();
    bool has(int back) {
      final m = Stats.i.secs[Stats.day(DateTime(now.year, now.month, now.day - back))] as Map?;
      return m != null && m.values.any((v) => (v as num) > 0);
    }
    int n = has(0) ? 0 : 1, count = 0;
    while (has(n)) { count++; n++; }
    return count;
  }

  Widget _seg() => Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Glass(radius: 30, padding: const EdgeInsets.all(4),
      child: LayoutBuilder(builder: (_, box) {
        const vals = [7, 30, 0], labels = ['7 days', '30 days', 'All time'];
        final w = box.maxWidth / 3, at = vals.indexOf(days);
        return SizedBox(height: 40, child: Stack(children: [
          AnimatedPositioned(duration: const Duration(milliseconds: 420), curve: Curves.easeOutBack, left: at * w, width: w, top: 0, bottom: 0,
              child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), color: red.withOpacity(.9)))),
          Row(children: [
            for (int i = 0; i < 3; i++) Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque,
                onTap: () { buzz(); setState(() => days = vals[i]); },
                child: Center(child: Text(labels[i], style: const TextStyle(fontWeight: FontWeight.w700))))),
          ]),
        ]));
      })));

  Widget _tile(IconData icon, num v, String label) => Expanded(child: Glass(radius: 22, padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: red, size: 22),
        const SizedBox(height: 10),
        _count(v, const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        Text(label, style: _dim),
      ])));

  Widget _card(List<Widget> rows) => Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
      child: Glass(radius: 26, padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: rows)));

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: Listenable.merge([Stats.i, S.i]), builder: (c, _) {
    final secs = Stats.i.total(Stats.i.secs, days), plays = Stats.i.total(Stats.i.plays, days);
    final top = Stats.i.top(days);
    final all = secs.values.fold(0, (a, b) => a + b);
    final now = DateTime.now();
    final week = [for (int n = 6; n >= 0; n--) (Stats.i.secs[Stats.day(DateTime(now.year, now.month, now.day - n))]
        as Map? ?? {}).values.fold(0, (int a, b) => a + (b as num).toInt())];
    final high = max(1, week.reduce(max));
    final artists = <String, int>{};
    for (final t in top) {
      if (t.artist.isNotEmpty) artists[t.artist] = (artists[t.artist] ?? 0) + secs[t.id]!;
    }
    final names = artists.keys.toList()..sort((a, b) => artists[b]!.compareTo(artists[a]!));
    final share = top.isEmpty ? 1 : max(1, secs[top.first.id]!);
    final perDay = all / 60 / (days == 0 ? max(1, Stats.i.secs.length) : days);
    return ListView(padding: EdgeInsets.only(bottom: MediaQuery.of(c).padding.bottom + 30), children: [
      _title('Your Stats'),
      _seg(),
      Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 4), child: Rimmed(radius: 28, child: Container(padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [red, deep])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _count(all / 60, const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, height: 1.05)),
          Text('minutes listened · ${plays.values.fold(0, (a, b) => a + b)} plays', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 18),
          SizedBox(height: 104, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (int n = 0; n < 7; n++) Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              TweenAnimationBuilder<double>(tween: Tween(begin: 0.0, end: 6 + 60 * week[n] / high),
                  duration: Duration(milliseconds: 650 + n * 90), curve: Curves.easeOutBack,
                  builder: (_, h, __) => Container(height: max(h, 0.0), margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(7), color: n == 6 ? Colors.white : Colors.white54))),
              const SizedBox(height: 6),
              Text(['M', 'T', 'W', 'T', 'F', 'S', 'S'][DateTime(now.year, now.month, now.day - (6 - n)).weekday - 1],
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: n == 6 ? Colors.white : Colors.white70)),
            ])),
          ])),
        ])))),
      Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Row(children: [
        _tile(Icons.local_fire_department_rounded, _streak(), 'Day streak'),
        const SizedBox(width: 10),
        _tile(Icons.library_music_rounded, top.length, 'Songs played'),
        const SizedBox(width: 10),
        _tile(Icons.timelapse_rounded, perDay, 'Min per day'),
      ])),
      const Padding(padding: EdgeInsets.fromLTRB(20, 22, 20, 0), child: Text('Top Songs', style: _head)),
      if (top.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Play some music and it shows up here.', style: _dim)),
      if (top.isNotEmpty) _card([
        for (int i = 0; i < min(5, top.length); i++) Appear(i, child: ListTile(
            leading: cover([top[i]], 48), title: Text('${i + 1}.  ${top[i].title}', maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${secs[top[i].id]! ~/ 60} min · ${plays[top[i].id] ?? 0} plays', style: _dim),
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(tween: Tween(begin: 0.0, end: secs[top[i].id]! / share),
                  duration: Duration(milliseconds: 800 + i * 120), curve: Curves.easeOutCubic,
                  builder: (_, v, __) => ClipRRect(borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(value: v.clamp(0.0, 1.0), minHeight: 3, backgroundColor: Colors.white12, color: red))),
            ]),
            onTap: () { buzz(); S.i.play(top, i); })),
      ]),
      if (names.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(20, 22, 20, 0), child: Text('Top Artists', style: _head)),
      if (names.isNotEmpty) _card([
        for (int i = 0; i < min(5, names.length); i++) Appear(i, child: ListTile(
            leading: SizedBox(width: 56, height: 56, child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, top: 4, child: Bounce(scale: .9, onTap: () { buzz(); artistSheet(c, names[i]); },
                  child: AnimatedSwitcher(duration: const Duration(milliseconds: 450),
                      transitionBuilder: (w, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: a, child: w)),
                      child: KeyedSubtree(key: ValueKey(Pfps.file(names[i]) ?? ''), child: artistAvatar(names[i], 48))))),
              Positioned(right: -8, bottom: -6, child: Bounce(scale: .8, onTap: () { buzz(); artistSheet(c, names[i]); },
                  child: Padding(padding: const EdgeInsets.all(6), child: Container(padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: red, border: Border.all(color: bg, width: 2)),
                      child: const Icon(Icons.edit_rounded, size: 11, color: Colors.white))))),
            ])),
            title: Text(names[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: Text('${artists[names[i]]! ~/ 60} min', style: _dim),
            onTap: () {
              final l = top.where((t) => t.artist == names[i]).toList();
              if (l.isNotEmpty) { buzz(); S.i.play(l, 0); }
            })),
      ]),
    ]);
  });
}
