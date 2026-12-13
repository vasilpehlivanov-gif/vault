import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'lyrics.dart';
import 'glass.dart';
import 'cfg.dart';
import 'extra.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) => _bar(c));

  Widget _bar(BuildContext c) {
    final t = S.i.cur;
    if (t == null) return const SizedBox();
    return Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showModalBottomSheet(context: c, isScrollControlled: true, useSafeArea: true,
          backgroundColor: bg, clipBehavior: Clip.antiAlias, builder: (_) => const FullPlayer()),
      child: Glass(radius: 40, padding: const EdgeInsets.all(8), child: Row(children: [
        Padding(padding: const EdgeInsets.only(left: 4), child: trackArt(t, 40)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.artist.isEmpty ? 'VAULT' : t.artist, maxLines: 1, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ])),
        IconButton(iconSize: 30, icon: Icon(S.i.p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
            onPressed: () { buzz(); S.i.p.playing ? S.i.p.pause() : S.i.p.play(); }),
        IconButton(iconSize: 30, icon: const Icon(Icons.fast_forward_rounded), onPressed: () { buzz(); S.i.next(); }),
      ])),
    ));
  }
}

class FullPlayer extends StatefulWidget {
  const FullPlayer({super.key});
  @override
  State<FullPlayer> createState() => _PlayerState();
}

class _PlayerState extends State<FullPlayer> {
  bool words = false;

  Widget _btn(IconData i, VoidCallback f, {double size = 26, Color color = Colors.white}) => IconButton(
      iconSize: size, color: color, icon: Icon(i),
      onPressed: () { buzz(); f(); });

  void _jump(int way) {
    final to = S.i.p.position + Duration(seconds: way * Cfg.d('jump').round());
    final end = S.i.p.duration ?? to;
    S.i.p.seek(to < Duration.zero ? Duration.zero : (to > end ? end : to));
  }

  void _queue() => showModalBottomSheet(context: context, backgroundColor: surf, isScrollControlled: true,
    builder: (x) => FractionallySizedBox(heightFactor: .7, child: StatefulBuilder(builder: (x, set) => Column(children: [
      ListTile(title: const Text('Playing Next', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          _btn(Icons.shuffle, () => set(() => S.i.shuffle = !S.i.shuffle), color: S.i.shuffle ? red : Colors.white54),
          _btn(S.i.repeat == 2 ? Icons.repeat_one : Icons.repeat, () => set(() => S.i.repeat = (S.i.repeat + 1) % 3),
              color: S.i.repeat > 0 ? red : Colors.white54),
        ])),
      Expanded(child: ListView(children: [
        for (int i = 0; i < S.i.queue.length; i++)
          ListTile(leading: trackArt(S.i.queue[i], 44), title: Text(S.i.queue[i].title, maxLines: 1),
              selected: i == S.i.idx, selectedColor: red,
              onTap: () { S.i.play(S.i.queue, i); Navigator.pop(x); }),
      ])),
    ]))));

  void _more(Track t) => showModalBottomSheet(context: context, backgroundColor: surf, builder: (x) => SafeArea(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Edit song info'),
          onTap: () { Navigator.pop(x); editTrack(context, t); }),
      ListTile(leading: const Icon(Icons.sync), title: const Text('Add or sync lyrics'),
          onTap: () { Navigator.pop(x); Navigator.push(context, MaterialPageRoute(builder: (_) => SyncPage(t))); }),
    ])));

  Widget _titles(Track t, double size) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min, children: [
    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700)),
    Text(t.artist.isEmpty ? 'VAULT' : t.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: size, color: Colors.white60)),
  ]));

  List<Widget> _actions(Track t) => [
    _btn(Favs.ids.contains(t.id) ? Icons.star_rounded : Icons.star_outline_rounded, () => Favs.toggle(t)),
    _btn(Icons.more_horiz, () => _more(t)),
  ];

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
    final s = S.i, t = s.cur;
    if (t == null) return const SizedBox();
    final path = artPath(t);
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [const Color(0xFF6B6568), Color.lerp(red, Colors.black, .72)!]))),
      if (path.isNotEmpty) ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: Cfg.d('artBlur'), sigmaY: Cfg.d('artBlur'), tileMode: TileMode.mirror),
          child: Image.file(File(path), fit: BoxFit.cover)),
      if (path.isNotEmpty) ColoredBox(color: Colors.black.withOpacity(.42)),
      SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(28, 10, 28, 8), child: Column(children: [
        Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(3))),
        const SizedBox(height: 16),
        Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: words
            ? Column(key: const ValueKey('words'), children: [
                Row(children: [trackArt(t, 58), const SizedBox(width: 12), _titles(t, 15), ..._actions(t)]),
                Expanded(child: LyricsView(t, key: ValueKey(t.id))),
              ])
            : Column(key: const ValueKey('art'), children: [
                Expanded(child: LayoutBuilder(builder: (_, box) => Center(child: AnimatedScale(
                    scale: s.p.playing || !Cfg.on('shrink') ? 1 : .74,
                    duration: const Duration(milliseconds: 500), curve: Curves.easeOutBack,
                    child: DecoratedBox(decoration: const BoxDecoration(boxShadow: [
                        BoxShadow(color: Colors.black45, blurRadius: 30, offset: Offset(0, 14))]),
                      child: trackArt(t, min(box.maxWidth, box.maxHeight - 12)))))) ),
                const SizedBox(height: 18),
                Row(children: [_titles(t, Cfg.d('title')), ..._actions(t)]),
              ]))),
        const SizedBox(height: 14),
        const ScrubBar(),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _btn(Icons.fast_rewind_rounded, () => Cfg.on('jump') ? _jump(-1) : s.prev(), size: 46),
          _btn(s.p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              () => s.p.playing ? s.p.pause() : s.p.play(), size: Cfg.d('playSize')),
          _btn(Icons.fast_forward_rounded, () => Cfg.on('jump') ? _jump(1) : s.next(), size: 46),
        ]),
        const SizedBox(height: 10),
        StreamBuilder<double>(stream: s.p.volumeStream, builder: (_, sn) => Row(children: [
          const Icon(Icons.volume_mute_rounded, size: 18, color: Colors.white60),
          Expanded(child: SliderTheme(data: SliderTheme.of(c).copyWith(trackHeight: 7,
              thumbShape: SliderComponentShape.noThumb, overlayShape: SliderComponentShape.noOverlay),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Slider(
                activeColor: Colors.white70, inactiveColor: Colors.white24,
                value: (sn.data ?? s.p.volume).clamp(0.0, 1.0), onChanged: s.p.setVolume)))),
          const Icon(Icons.volume_up_rounded, size: 18, color: Colors.white60),
        ])),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _btn(words ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded, () => setState(() => words = !words)),
          _btn(Icons.sync, () => Navigator.push(c, MaterialPageRoute(builder: (_) => SyncPage(t)))),
          _btn(Icons.format_list_bulleted_rounded, _queue),
        ]),
      ]))),
    ]);
  });
}

/// Thin bar like Apple Music: grows while held, seeks once on release.
class ScrubBar extends StatefulWidget {
  const ScrubBar({super.key});
  @override
  State<ScrubBar> createState() => _ScrubState();
}

class _ScrubState extends State<ScrubBar> {
  double? drag;

  @override
  Widget build(BuildContext c) => StreamBuilder<Duration>(stream: S.i.p.positionStream, builder: (_, sn) {
    final d = S.i.p.duration ?? Duration.zero;
    final live = d.inMilliseconds <= 0 ? 0.0 : (S.i.p.position.inMilliseconds / d.inMilliseconds).clamp(0.0, 1.0);
    final at = drag ?? live, pos = d * at;
    const small = TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600);
    return LayoutBuilder(builder: (_, box) => GestureDetector(behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => setState(() => drag = live),
      onHorizontalDragUpdate: (e) => setState(() => drag = ((drag ?? live) + e.delta.dx / box.maxWidth).clamp(0.0, 1.0)),
      onHorizontalDragEnd: (_) async {
        final x = drag;
        if (x != null) await S.i.p.seek(d * x);
        if (mounted) setState(() => drag = null);
      },
      onHorizontalDragCancel: () => setState(() => drag = null),
      onTapUp: (e) => S.i.p.seek(d * (e.localPosition.dx / box.maxWidth).clamp(0.0, 1.0)),
      child: Column(children: [
        SizedBox(height: 22, child: Center(child: AnimatedContainer(duration: const Duration(milliseconds: 180),
            height: drag == null ? 7 : 14, child: ClipRRect(borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(value: at, minHeight: 14, backgroundColor: Colors.white24,
                  color: drag == null ? Colors.white60 : Colors.white))))),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(fmt(pos), style: small), Text('-${fmt(d - pos)}', style: small),
        ]),
      ])));
  });
}

class LyricsView extends StatefulWidget {
  final Track t;
  const LyricsView(this.t, {super.key});
  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> with SingleTickerProviderStateMixin {
  late final tick = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  final current = GlobalKey();
  int last = -2;

  @override
  void dispose() {
    tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final lines = parseLyrics(widget.t.lyrics).where((l) => l.text.isNotEmpty).toList();
    if (lines.isEmpty) return const Center(child: Text('No lyrics yet', style: TextStyle(color: Colors.white60)));
    final synced = lines.any((l) => l.ms != null);
    final style = TextStyle(fontSize: Cfg.d('lyricSize') + 6, height: 1.2, fontWeight: FontWeight.w800, letterSpacing: -.5);
    final align = Cfg.on('lyricCenter') ? TextAlign.center : TextAlign.left;
    final bright = Cfg.on('lyricAccent') ? red : Colors.white;
    return StreamBuilder<Duration>(stream: S.i.p.positionStream, builder: (_, sn) {
      final pos = S.i.p.position.inMilliseconds;
      int active = -1;
      for (int i = 0; i < lines.length; i++) {
        final ms = lines[i].ms;
        if (ms != null && ms <= pos && (active < 0 || ms >= lines[active].ms!)) active = i;
      }
      if (active != last && Cfg.on('follow')) {
        last = active;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final x = current.currentContext;
          if (x != null) Scrollable.ensureVisible(x, alignment: .12, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
        });
      }
      return ShaderMask(blendMode: BlendMode.dstIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent], stops: [0, .06, .85, 1]).createShader(r),
        child: SingleChildScrollView(padding: const EdgeInsets.only(top: 30, bottom: 260),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (int i = 0; i < lines.length; i++) _line(lines, i, active, synced, style, align, bright),
          ])));
    });
  }

  Widget _line(List<Line> lines, int i, int active, bool synced, TextStyle style, TextAlign align, Color bright) {
    final l = lines[i];
    Widget text;
    if (i == active) {
      // Lines only have a start time, so the fill is spread across the line.
      final start = l.ms!;
      final next = lines.skip(i + 1).map((e) => e.ms).whereType<int>().where((m) => m > start);
      final length = min(next.isEmpty ? 4000 : next.first - start, 6000);
      text = AnimatedBuilder(animation: tick, builder: (_, __) {
        final f = ((S.i.p.position.inMilliseconds - start) / (length * .9)).clamp(0.0, 1.0);
        final cut = (l.text.length * f).round();
        return Text.rich(TextSpan(children: [
          TextSpan(text: l.text.substring(0, cut), style: TextStyle(color: bright)),
          TextSpan(text: l.text.substring(cut), style: const TextStyle(color: Colors.white38)),
        ]), textAlign: align, style: style);
      });
    } else {
      final far = active < 0 ? 1 : (i - active).abs();
      text = Text(l.text, textAlign: align,
          style: style.copyWith(color: synced ? Colors.white.withOpacity(Cfg.d('lyricDim')) : Colors.white));
      if (synced) {
        final blur = min(far * 1.1, 4.0);
        text = ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal), child: text);
      }
    }
    return GestureDetector(key: i == active ? current : null, behavior: HitTestBehavior.opaque,
        onTap: l.ms == null ? null : () => S.i.p.seek(Duration(milliseconds: l.ms!)),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: text));
  }
}
