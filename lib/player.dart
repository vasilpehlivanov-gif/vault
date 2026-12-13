import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'lyrics.dart';
import 'glass.dart';

/// Decorative bars (seeded per track) that double as the seek bar.
class Wave extends StatelessWidget {
  final Track t;
  final double height;
  const Wave(this.t, {super.key, this.height = 54});
  @override
  Widget build(BuildContext c) => LayoutBuilder(builder: (_, box) {
    void seek(double x) {
      final d = S.i.p.duration;
      if (d != null) S.i.p.seek(d * (x / box.maxWidth).clamp(0.0, 1.0));
    }
    return GestureDetector(behavior: HitTestBehavior.opaque,
      onTapDown: (e) => seek(e.localPosition.dx),
      onHorizontalDragUpdate: (e) => seek(e.localPosition.dx),
      child: StreamBuilder<Duration>(stream: S.i.p.positionStream, builder: (_, sn) {
        final d = S.i.p.duration?.inMilliseconds ?? 0;
        final at = d <= 0 ? 0.0 : ((sn.data ?? S.i.p.position).inMilliseconds / d).clamp(0.0, 1.0);
        return CustomPaint(size: Size(box.maxWidth, height), painter: _Bars(t.id.hashCode, at));
      }));
  });
}

class _Bars extends CustomPainter {
  final int seed;
  final double at;
  _Bars(this.seed, this.at);
  @override
  void paint(Canvas canvas, Size s) {
    final r = Random(seed), paint = Paint()..strokeWidth = 2..strokeCap = StrokeCap.round;
    for (double x = 1; x < s.width; x += 4.5) {
      final h = s.height * (.3 + .55 * r.nextDouble());
      paint.color = x / s.width <= at ? Colors.white : Colors.white30;
      canvas.drawLine(Offset(x, (s.height - h) / 2), Offset(x, (s.height + h) / 2), paint);
    }
    paint..color = const Color(0xFFF5E04B)..strokeWidth = 3;
    canvas.drawLine(Offset(s.width * at, 0), Offset(s.width * at, s.height), paint);
  }
  @override
  bool shouldRepaint(_Bars o) => o.at != at || o.seed != seed;
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext c) {
    final t = S.i.cur;
    if (t == null) return const SizedBox();
    return Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showModalBottomSheet(context: c, isScrollControlled: true, useSafeArea: true,
          backgroundColor: bg, clipBehavior: Clip.antiAlias, builder: (_) => const FullPlayer()),
      child: Glass(radius: 40, padding: const EdgeInsets.all(8), child: Row(children: [
        GestureDetector(onTap: () => S.i.p.playing ? S.i.p.pause() : S.i.p.play(),
          child: ClipOval(child: Stack(alignment: Alignment.center, children: [
            trackArt(t, 48),
            Container(width: 48, height: 48, color: Colors.black38),
            Icon(S.i.p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
          ]))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(t.artist.isEmpty ? 'VAULT' : t.artist, maxLines: 1, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ])),
        SizedBox(width: 110, child: Wave(t, height: 30)),
        const SizedBox(width: 12),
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
      onPressed: () { HapticFeedback.lightImpact(); f(); });

  void _queue() => showModalBottomSheet(context: context, backgroundColor: surf, builder: (x) => ListView(children: [
    for (int i = 0; i < S.i.queue.length; i++)
      ListTile(leading: trackArt(S.i.queue[i], 40), title: Text(S.i.queue[i].title),
          selected: i == S.i.idx, selectedColor: red,
          onTap: () { S.i.play(S.i.queue, i); Navigator.pop(x); }),
  ]));

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
    final s = S.i, t = s.cur;
    if (t == null) return const SizedBox();
    final cover = t.artwork.isNotEmpty && File(t.artwork).existsSync();
    final sub = [t.project, t.artist].where((e) => e.isNotEmpty).join(' • ');
    return Stack(fit: StackFit.expand, children: [
      ambient(const SizedBox.expand()),
      if (cover) Opacity(opacity: .45, child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
          child: Image.file(File(t.artwork), fit: BoxFit.cover))),
      Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), child: Column(children: [
        IconButton(tooltip: 'Close', icon: const Icon(Icons.keyboard_arrow_down, size: 30), onPressed: () => Navigator.pop(c)),
        Expanded(child: Glass(radius: 36, padding: const EdgeInsets.fromLTRB(18, 18, 18, 8), child: Column(children: [
          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
          Text(sub.isEmpty ? 'VAULT' : sub, maxLines: 1, style: const TextStyle(color: Colors.white60)),
          const SizedBox(height: 14),
          Expanded(child: words
              ? LyricsView(t, key: ValueKey(t.id))
              : LayoutBuilder(builder: (_, box) => Center(child: AnimatedScale(
                  scale: s.p.playing ? 1 : .88, duration: const Duration(milliseconds: 400), curve: Curves.easeOutBack,
                  child: trackArt(t, min(box.maxWidth, box.maxHeight)))))),
          const SizedBox(height: 14),
          Wave(t),
          StreamBuilder<Duration>(stream: s.p.positionStream, builder: (_, sn) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('${fmt(sn.data ?? s.p.position)} / ${fmt(s.p.duration ?? Duration.zero)}',
                  style: const TextStyle(fontFamily: 'Courier', fontSize: 14)))),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _btn(Icons.shuffle, () => setState(() => s.shuffle = !s.shuffle), color: s.shuffle ? red : Colors.white),
            _btn(Icons.fast_rewind_rounded, s.prev, size: 40),
            _btn(s.p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                () => s.p.playing ? s.p.pause() : s.p.play(), size: 58),
            _btn(Icons.fast_forward_rounded, s.next, size: 40),
            _btn(s.repeat == 2 ? Icons.repeat_one : Icons.repeat, () => setState(() => s.repeat = (s.repeat + 1) % 3),
                color: s.repeat > 0 ? red : Colors.white),
          ]),
        ]))),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Glass(radius: 40, padding: const EdgeInsets.symmetric(horizontal: 6), child: Row(children: [
            _btn(Icons.menu_rounded, _queue),
            _btn(Icons.article_outlined, () => setState(() => words = !words), color: words ? red : Colors.white),
            _btn(Icons.sync, () => Navigator.push(c, MaterialPageRoute(builder: (_) => SyncPage(t)))),
          ])),
          Glass(radius: 40, child: TextButton.icon(onPressed: () => editTrack(c, t),
              style: TextButton.styleFrom(foregroundColor: Colors.white, padding: const EdgeInsets.all(14)),
              icon: const Icon(Icons.tune), label: const Text('Edit'))),
        ]),
      ])),
    ]);
  });
}

class LyricsView extends StatefulWidget {
  final Track t;
  const LyricsView(this.t, {super.key});
  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final current = GlobalKey();
  int last = -1;

  @override
  Widget build(BuildContext c) {
    final lines = parseLyrics(widget.t.lyrics);
    if (lines.every((l) => l.text.isEmpty)) return const Center(child: Text('No lyrics yet'));
    return StreamBuilder<Duration>(stream: S.i.p.positionStream, builder: (_, sn) {
      final pos = (sn.data ?? S.i.p.position).inMilliseconds;
      int active = -1, best = -1;
      for (int i = 0; i < lines.length; i++) {
        final ms = lines[i].ms;
        if (ms != null && ms <= pos && ms >= best) { active = i; best = ms; }
      }
      if (active != last) {
        last = active;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final x = current.currentContext;
          if (x != null) Scrollable.ensureVisible(x, alignment: .4, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
        });
      }
      return SingleChildScrollView(padding: const EdgeInsets.symmetric(vertical: 60),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (int i = 0; i < lines.length; i++)
          GestureDetector(
              key: i == active ? current : null,
              onTap: lines[i].ms == null ? null : () => S.i.p.seek(Duration(milliseconds: lines[i].ms!)),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(lines[i].text,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700,
                      color: i == active ? Colors.white : Colors.white38)))),
      ]));
    });
  }
}
