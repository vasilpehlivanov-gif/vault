import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'lyrics.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext c) {
    final t = S.i.cur;
    if (t == null) return const SizedBox();
    return Material(color: surf, child: InkWell(
      onTap: () => showModalBottomSheet(context: c, isScrollControlled: true, useSafeArea: true,
          backgroundColor: bg, clipBehavior: Clip.antiAlias, builder: (_) => const FullPlayer()),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        StreamBuilder<Duration>(stream: S.i.p.positionStream, builder: (_, sn) {
          final d = S.i.p.duration?.inMilliseconds ?? 0;
          return LinearProgressIndicator(minHeight: 2, color: red, backgroundColor: Colors.white10,
              value: d <= 0 ? 0 : ((sn.data?.inMilliseconds ?? 0) / d).clamp(0.0, 1.0));
        }),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: Row(children: [
          trackArt(t, 44),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (t.artist.isNotEmpty) Text(t.artist, maxLines: 1, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ])),
          IconButton(icon: Icon(S.i.p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
              onPressed: () => S.i.p.playing ? S.i.p.pause() : S.i.p.play()),
          IconButton(icon: const Icon(Icons.skip_next_rounded), onPressed: S.i.next),
        ])),
      ]),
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

  void _tap(VoidCallback f) {
    HapticFeedback.lightImpact();
    f();
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
    final s = S.i, t = s.cur;
    if (t == null) return const SizedBox();
    final cover = t.artwork.isNotEmpty && File(t.artwork).existsSync();
    final sub = [t.artist, t.project, t.version].where((e) => e.isNotEmpty).join(' · ');
    return Stack(fit: StackFit.expand, children: [
      if (cover) ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
          child: Image.file(File(t.artwork), fit: BoxFit.cover)),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [(cover ? Colors.black : red).withOpacity(cover ? .45 : .25), bg.withOpacity(.95)]))),
      Padding(padding: const EdgeInsets.fromLTRB(26, 4, 26, 16), child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(tooltip: 'Close', icon: const Icon(Icons.keyboard_arrow_down, size: 32), onPressed: () => Navigator.pop(c)),
          Container(width: 36, height: 4, color: Colors.white30),
          IconButton(icon: const Icon(Icons.more_horiz), onPressed: () => trackMenu(c, t)),
        ]),
        Expanded(child: words
            ? LyricsView(t, key: ValueKey(t.id))
            : LayoutBuilder(builder: (_, box) => Center(child: AnimatedScale(
                scale: s.p.playing ? 1 : .82, duration: const Duration(milliseconds: 450), curve: Curves.easeOutBack,
                child: AnimatedSwitcher(duration: const Duration(milliseconds: 350),
                    child: KeyedSubtree(key: ValueKey(t.id + t.artwork),
                        child: trackArt(t, min(box.maxWidth, box.maxHeight - 20)))))))),
        const SizedBox(height: 16),
        Align(alignment: Alignment.centerLeft, child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700))),
        Align(alignment: Alignment.centerLeft, child: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white60, fontSize: 16))),
        StreamBuilder<Duration>(stream: s.p.positionStream, builder: (_, sn) {
          final d = s.p.duration ?? Duration.zero, max = d.inMilliseconds;
          final ms = (sn.data ?? s.p.position).inMilliseconds.clamp(0, max);
          final pos = Duration(milliseconds: ms);
          const small = TextStyle(color: Colors.white54, fontSize: 11);
          return Column(children: [
            Slider(activeColor: Colors.white, inactiveColor: Colors.white24,
                max: max <= 0 ? 1 : max.toDouble(), value: ms.toDouble(),
                onChanged: (v) => s.p.seek(Duration(milliseconds: v.toInt()))),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(fmt(pos), style: small), Text(fmt(d), style: small), Text('-${fmt(d - pos)}', style: small),
            ]),
          ]);
        }),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          IconButton(icon: Icon(Icons.shuffle, color: s.shuffle ? red : Colors.white60),
              onPressed: () => _tap(() => setState(() => s.shuffle = !s.shuffle))),
          IconButton(iconSize: 44, icon: const Icon(Icons.fast_rewind_rounded), onPressed: () => _tap(s.prev)),
          IconButton(iconSize: 72, onPressed: () => _tap(() => s.p.playing ? s.p.pause() : s.p.play()),
              icon: AnimatedSwitcher(duration: const Duration(milliseconds: 180),
                  child: Icon(s.p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(s.p.playing)))),
          IconButton(iconSize: 44, icon: const Icon(Icons.fast_forward_rounded), onPressed: () => _tap(s.next)),
          IconButton(icon: Icon(s.repeat == 2 ? Icons.repeat_one : Icons.repeat, color: s.repeat > 0 ? red : Colors.white60),
              onPressed: () => _tap(() => setState(() => s.repeat = (s.repeat + 1) % 3))),
        ]),
        StreamBuilder<double>(stream: s.p.volumeStream, builder: (_, sn) => Row(children: [
          const Icon(Icons.volume_down, size: 18, color: Colors.white54),
          Expanded(child: Slider(activeColor: Colors.white70, inactiveColor: Colors.white24,
              value: (sn.data ?? s.p.volume).clamp(0.0, 1.0), onChanged: s.p.setVolume)),
          const Icon(Icons.volume_up, size: 18, color: Colors.white54),
        ])),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton.icon(onPressed: () => setState(() => words = !words),
              icon: Icon(words ? Icons.image_outlined : Icons.lyrics_outlined),
              label: Text(words ? 'Artwork' : 'Lyrics')),
          TextButton.icon(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => SyncPage(t))),
              icon: const Icon(Icons.sync), label: const Text('Add / Sync')),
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
