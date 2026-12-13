import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'v2.dart';
import 'stats.dart';
import 'glass.dart';
import 'cfg.dart';
import 'extra.dart';

const _big = TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -.5);
const _head = TextStyle(fontSize: 21, fontWeight: FontWeight.w700);
const _dim = TextStyle(color: grey, fontSize: 13);

Widget cover(List<Track> l, double size) {
  for (final t in l) {
    if (t.artwork.isNotEmpty && File(t.artwork).existsSync()) {
      return ClipRRect(borderRadius: BorderRadius.circular(12),
          child: Image.file(File(t.artwork), width: size, height: size, fit: BoxFit.cover));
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
          child: [HomeTab(), LibraryTab(), StatsPage(), SearchPage()][tab]))),
    bottomNavigationBar: SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const MiniPlayer(),
      Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 0), child: Glass(radius: 40,
        padding: const EdgeInsets.all(6), child: Row(children: [
          for (final (i, icon, name) in const [(0, Icons.home_rounded, 'Home'), (1, Icons.lock_rounded, 'Vault'),
              (2, Icons.bar_chart_rounded, 'Stats'), (3, Icons.search_rounded, 'Search')])
            Expanded(child: Semantics(label: name, button: true, child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () { buzz(); setState(() => tab = i); },
              child: AnimatedContainer(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic,
                  height: Cfg.d('barH'), decoration: BoxDecoration(borderRadius: BorderRadius.circular(30),
                      color: tab == i ? Colors.white.withOpacity(.18) : Colors.transparent),
                  child: Cfg.on('labels') ? FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min,
                      children: [Icon(icon, size: 24), Text(name, style: const TextStyle(fontSize: 11))])) : Icon(icon, size: 28))))),
        ]))),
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

void reorder(BuildContext c, Coll k) => showModalBottomSheet(context: c, isScrollControlled: true,
    useSafeArea: true, backgroundColor: surf, builder: (_) => StatefulBuilder(builder: (ctx, set) {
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

  Widget _button(IconData icon, String s, VoidCallback f) => Expanded(child: FilledButton.icon(
      style: FilledButton.styleFrom(backgroundColor: Colors.white10, foregroundColor: red,
          padding: const EdgeInsets.all(14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      onPressed: f, icon: Icon(icon), label: Text(s, style: const TextStyle(fontWeight: FontWeight.w700))));

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
    final kk = k;
    if (kk != null && !S.i.colls.contains(kk)) return const Scaffold();
    final l = tracksOf(kk);
    final size = min(MediaQuery.of(c).size.width - 110, 290.0);
    return Scaffold(
      appBar: AppBar(actions: [
        if (kk != null) IconButton(tooltip: 'Change order', icon: const Icon(Icons.swap_vert), onPressed: () => reorder(c, kk)),
        if (kk != null) IconButton(tooltip: 'Cover', icon: const Icon(Icons.image_outlined), onPressed: () => go(c, CoverPage(kk))),
        if (kk != null) collMenu(c, kk, pop: true),
      ]),
      bottomNavigationBar: mini(),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 30), children: [
        Center(child: GestureDetector(onTap: kk == null ? null : () => go(c, CoverPage(kk)),
            child: Vinyl(kk, min(size, (MediaQuery.of(c).size.width - 40) / 1.3)))),
        const SizedBox(height: 20),
        Text(kk?.name ?? 'All Songs', textAlign: TextAlign.center, style: _head),
        Text('${kk == null ? 'Library' : kindLabel(kk.kind)} · ${l.length} songs', textAlign: TextAlign.center, style: _dim),
        const SizedBox(height: 16),
        Row(children: [
          _button(Icons.play_arrow, 'Play', () { if (l.isNotEmpty) { S.i.shuffle = false; S.i.play(l, 0); } }),
          const SizedBox(width: 12),
          _button(Icons.shuffle, 'Shuffle', () { if (l.isNotEmpty) { S.i.shuffle = true; S.i.play(l, Random().nextInt(l.length)); } }),
        ]),
        const SizedBox(height: 10),
        for (int i = 0; i < l.length; i++) Appear(i, child: trow(c, l[i], l, n: i + 1, from: kk)),
        TextButton.icon(icon: const Icon(Icons.add), label: const Text('Add Songs'),
            onPressed: kk == null ? () async => toast(c, await S.i.import()) : () => pickTracks(c, kk)),
      ]),
    );
  });
}

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsState();
}

class _StatsState extends State<StatsPage> {
  int days = 7;
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: Stats.i, builder: (c, _) {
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
    return ListView(padding: EdgeInsets.only(bottom: MediaQuery.of(c).padding.bottom + 30), children: [
      _title('Your Stats'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Wrap(spacing: 8, children: [
        for (final o in const [(7, '7 days'), (30, '30 days'), (0, 'All time')])
          ChoiceChip(label: Text(o.$2), selected: days == o.$1, onSelected: (_) => setState(() => days = o.$1)),
      ])),
      Container(margin: const EdgeInsets.all(20), padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(colors: [red, deep])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${all ~/ 60}', style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900)),
          Text('minutes listened · ${plays.values.fold(0, (a, b) => a + b)} plays'),
          const SizedBox(height: 18),
          SizedBox(height: 70, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final v in week) Expanded(child: AnimatedContainer(duration: const Duration(milliseconds: 400),
                margin: const EdgeInsets.symmetric(horizontal: 4), height: 4 + 66 * v / high,
                decoration: BoxDecoration(color: Colors.white70, borderRadius: BorderRadius.circular(5)))),
          ])),
          const Text('Last 7 days', style: TextStyle(fontSize: 11)),
        ])),
      const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('Top Songs', style: _head)),
      if (top.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Play some music and it shows up here.', style: _dim)),
      for (int i = 0; i < min(5, top.length); i++)
        ListTile(leading: cover([top[i]], 46), title: Text('${i + 1}.  ${top[i].title}', maxLines: 1),
            subtitle: Text('${secs[top[i].id]! ~/ 60} min · ${plays[top[i].id] ?? 0} plays', style: _dim),
            onTap: () => S.i.play(top, i)),
      if (names.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, 0), child: Text('Top Artists', style: _head)),
      for (final n in names.take(5))
        ListTile(leading: const CircleAvatar(child: Icon(Icons.person)), title: Text(n),
            trailing: Text('${artists[n]! ~/ 60} min', style: _dim)),
    ]);
  });
}
