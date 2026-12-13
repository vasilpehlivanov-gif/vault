import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'main.dart';
import 'v2.dart';
import 'lyrics.dart';
import 'glass.dart';
import 'cfg.dart';
import 'extra.dart';

/// Cross-fades and slides when [k] changes (track titles, artwork).
Widget swap(Widget child, {Object? k, int ms = 340}) => AnimatedSwitcher(duration: Duration(milliseconds: ms),
    transitionBuilder: (w, a) => FadeTransition(opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a), child: w)),
    layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, if (cur != null) cur]),
    child: KeyedSubtree(key: ValueKey(k), child: child));

void openPlayer(BuildContext c) => showModalBottomSheet(context: c, isScrollControlled: true, useSafeArea: true,
    backgroundColor: bg, clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: const AnimationStyle(duration: Duration(milliseconds: 520), reverseDuration: Duration(milliseconds: 340),
        curve: Curves.easeOutQuart, reverseCurve: Curves.easeInCubic),
    builder: (_) => const FullPlayer());

/// Play and pause that morph into each other.
class PlayPause extends StatefulWidget {
  final double size;
  const PlayPause({super.key, this.size = 58});
  @override
  State<PlayPause> createState() => _PlayPauseState();
}

class _PlayPauseState extends State<PlayPause> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 340), value: S.i.p.playing ? 1 : 0);
  late final Animation<double> curve = CurvedAnimation(parent: a, curve: Curves.easeInOutCubic);
  StreamSubscription<bool>? sub;

  @override
  void initState() {
    super.initState();
    sub = S.i.p.playingStream.listen((on) => on ? a.forward() : a.reverse());
  }

  @override
  void dispose() {
    sub?.cancel();
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Bounce(scale: .82, onTap: () { buzz(); S.i.p.playing ? S.i.p.pause() : S.i.p.play(); },
      child: Padding(padding: const EdgeInsets.all(6),
          child: AnimatedIcon(icon: AnimatedIcons.play_pause, progress: curve, size: widget.size, color: Colors.white)));
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) => AnimatedSize(
      duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(duration: const Duration(milliseconds: 420), switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (w, a) => FadeTransition(opacity: a,
              child: SlideTransition(position: Tween(begin: const Offset(0, .6), end: Offset.zero).animate(a), child: w)),
          child: S.i.cur == null ? const SizedBox(key: ValueKey('none'), width: double.infinity) : _bar(c, S.i.cur!))));

  /// A floating glass pill. Progress is a soft accent fill that sweeps across the glass,
  /// so it needs no extra height and never fights the curved corners.
  Widget _bar(BuildContext c, Track t) {
    final art = Cfg.d('miniArt').clamp(36.0, 52.0);
    return Padding(key: const ValueKey('bar'), padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Bounce(scale: .975, onTap: () => openPlayer(c),
        child: SizedBox(height: 68, width: double.infinity, child: Glass(radius: 34, child: Stack(children: [
          Positioned.fill(child: StreamBuilder<Duration>(stream: S.i.p.positionStream, builder: (_, __) {
            final d = S.i.p.duration?.inMilliseconds ?? 0;
            final v = d <= 0 ? 0.0 : (S.i.p.position.inMilliseconds / d).clamp(0.0, 1.0);
            return Align(alignment: Alignment.centerLeft, child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 260), curve: Curves.linear, widthFactor: v, heightFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [red.withOpacity(.04), red.withOpacity(.34)]),
                    border: v > .02 ? Border(right: BorderSide(color: Colors.white.withOpacity(.5), width: 1.5)) : null))));
          })),
          Positioned.fill(child: Padding(padding: const EdgeInsets.fromLTRB(10, 0, 8, 0), child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            AnimatedSwitcher(duration: const Duration(milliseconds: 420),
                child: KeyedSubtree(key: ValueKey(t.id), child: trackArt(t, art))),
            const SizedBox(width: 12),
            Expanded(child: swap(Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 1),
              Text(t.artist.isEmpty ? 'VAULT' : t.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 13)),
            ]), k: t.id)),
            const PlayPause(size: 30),
            Bounce(onTap: () { buzz(); S.i.next(); }, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.fast_forward_rounded, size: 30))),
          ]))),
        ])))));
  }
}

class FullPlayer extends StatefulWidget {
  const FullPlayer({super.key});
  @override
  State<FullPlayer> createState() => _PlayerState();
}

class _PlayerState extends State<FullPlayer> {
  bool words = false;

  Widget _btn(IconData i, VoidCallback f, {double size = 26, Color color = Colors.white}) => Bounce(
      onTap: () { buzz(); f(); }, child: Padding(padding: const EdgeInsets.all(10), child: Icon(i, size: size, color: color)));

  void _jump(int way) {
    final to = S.i.p.position + Duration(seconds: way * Cfg.d('jump').round());
    final end = S.i.p.duration ?? to;
    S.i.p.seek(to < Duration.zero ? Duration.zero : (to > end ? end : to));
  }

  void _queue() => showGlass(context, (_) => const QueueSheet(), heightFactor: .74);

  void _more(Track t) => showGlass(context, (x) => Column(mainAxisSize: MainAxisSize.min, children: [
    glassItem(Icons.edit_outlined, 'Edit song info', () { Navigator.pop(x); editTrack(context, t); }),
    glassItem(Icons.sync_rounded, 'Add or sync lyrics', () { Navigator.pop(x); go(context, SyncPage(t)); }, n: 1),
    glassItem(Icons.playlist_add_rounded, 'Add to album / playlist', () { Navigator.pop(x); addToColl(context, t); }, n: 2),
    glassItem(Icons.bedtime_outlined, 'Sleep timer', () { Navigator.pop(x); _sleep(); }, n: 3),
    const SizedBox(height: 8),
  ]));

  Widget _chip(String label, VoidCallback f) => Bounce(scale: .92, onTap: () { buzz(); f(); }, child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), color: Colors.white.withOpacity(.12),
          border: Border.all(color: Colors.white.withOpacity(.16))),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))));

  void _sleep() => showGlass(context, (x) => ListenableBuilder(listenable: Sleep.i, builder: (_, __) {
    final z = Sleep.i, l = z.left;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(padding: const EdgeInsets.fromLTRB(24, 6, 24, 14), child: Row(children: [
        const Expanded(child: Text('Sleep Timer', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
        if (z.on) Text('${l.inMinutes}:${(l.inSeconds % 60).toString().padLeft(2, '0')}',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: red)),
      ])),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: Wrap(spacing: 10, runSpacing: 10, children: [
        for (final m in const [5, 10, 15, 30, 45, 60]) _chip('$m min', () { z.set(Duration(minutes: m)); Navigator.pop(x); }),
        _chip('End of song', () {
          final d = S.i.p.duration;
          if (d != null) z.set(d - S.i.p.position + const Duration(milliseconds: 400));
          Navigator.pop(x);
        }),
      ])),
      const SizedBox(height: 10),
      if (z.on) glassItem(Icons.timer_off_rounded, 'Turn off timer', () { z.cancel(); Navigator.pop(x); }, color: red),
      const SizedBox(height: 14),
    ]);
  }));

  Widget _titles(Track t, double size) => Expanded(child: swap(Column(crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min, children: [
    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700)),
    Text(t.artist.isEmpty ? 'VAULT' : t.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: size, color: Colors.white60)),
  ]), k: '${t.id}$size'));

  List<Widget> _actions(Track t) {
    final fav = Favs.ids.contains(t.id);
    return [
      Bounce(onTap: () { buzz(); Favs.toggle(t); }, child: Padding(padding: const EdgeInsets.all(10),
          child: AnimatedSwitcher(duration: const Duration(milliseconds: 420),
              transitionBuilder: (w, a) => ScaleTransition(scale: a.drive(CurveTween(curve: Curves.elasticOut)), child: w),
              child: Icon(fav ? Icons.star_rounded : Icons.star_outline_rounded, key: ValueKey(fav), size: 26,
                  color: fav ? const Color(0xFFFFD54A) : Colors.white)))),
      _btn(Icons.more_horiz, () => _more(t)),
    ];
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
    final s = S.i, t = s.cur;
    if (t == null) return const SizedBox();
    final path = artPath(t);
    return Stack(fit: StackFit.expand, children: [
      AnimatedSwitcher(duration: const Duration(milliseconds: 700), child: KeyedSubtree(key: ValueKey(path), child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [const Color(0xFF6B6568), Color.lerp(red, Colors.black, .72)!]))),
        if (path.isNotEmpty) ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: Cfg.d('artBlur'), sigmaY: Cfg.d('artBlur'), tileMode: TileMode.mirror),
            child: Image.file(File(path), fit: BoxFit.cover)),
        if (path.isNotEmpty) ColoredBox(color: Colors.black.withOpacity(.42)),
      ]))),
      SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(28, 10, 28, 8), child: Column(children: [
        Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(3))),
        const SizedBox(height: 16),
        Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 420), switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (w, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(a), child: w)),
            child: words
            ? Column(key: const ValueKey('words'), children: [
                Row(children: [trackArt(t, 58), const SizedBox(width: 12), _titles(t, 15), ..._actions(t)]),
                Expanded(child: LyricsView(t, key: ValueKey(t.id))),
              ])
            : Column(key: const ValueKey('art'), children: [
                Expanded(child: LayoutBuilder(builder: (_, box) {
                  final side = min(box.maxWidth, box.maxHeight - 12);
                  return Center(child: AnimatedScale(
                    scale: s.p.playing || !Cfg.on('shrink') ? 1 : .74,
                    duration: const Duration(milliseconds: 600), curve: Curves.easeOutBack,
                    child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(side / 6),
                        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 30, offset: Offset(0, 14))]),
                      child: AnimatedSwitcher(duration: const Duration(milliseconds: 520), switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (w, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .9, end: 1.0).animate(a), child: w)),
                          child: KeyedSubtree(key: ValueKey(t.id), child: trackArt(t, side))))));
                })),
                const SizedBox(height: 18),
                Row(children: [_titles(t, Cfg.d('title')), ..._actions(t)]),
              ]))),
        const SizedBox(height: 14),
        const ScrubBar(),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _btn(Icons.fast_rewind_rounded, () => Cfg.on('jump') ? _jump(-1) : s.prev(), size: 46),
          PlayPause(size: Cfg.d('playSize') + 6),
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
          Bounce(onTap: () { buzz(); setState(() => words = !words); },
              child: Padding(padding: const EdgeInsets.all(10), child: QuoteIcon(size: 28, filled: words))),
          _btn(Icons.sync_rounded, () => go(c, SyncPage(t))),
          ListenableBuilder(listenable: Sleep.i, builder: (_, __) => _btn(Icons.bedtime_rounded, _sleep,
              color: Sleep.i.on ? red : Colors.white)),
          _btn(Icons.format_list_bulleted_rounded, _queue),
        ]),
      ]))),
    ]);
  });
}

/// The queue: drag handles to reorder, swipe left to remove.
class QueueSheet extends StatefulWidget {
  const QueueSheet({super.key});
  @override
  State<QueueSheet> createState() => _QueueState();
}

class _QueueState extends State<QueueSheet> {
  Widget _pill(IconData i, bool on, VoidCallback f) => Bounce(scale: .85, onTap: () { buzz(); f(); },
      child: AnimatedContainer(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(11), margin: const EdgeInsets.only(left: 8),
          decoration: BoxDecoration(shape: BoxShape.circle, color: on ? red : Colors.white.withOpacity(.12)),
          child: Icon(i, size: 20, color: Colors.white)));

  Widget _row(int i) {
    final s = S.i, t = s.queue[i], on = i == s.idx;
    return Dismissible(key: ValueKey(t.id), direction: on ? DismissDirection.none : DismissDirection.endToStart,
      onDismissed: (_) { buzz(); s.removeFromQueue(i); },
      background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 28), color: red.withOpacity(.55),
          child: const Icon(Icons.delete_outline_rounded)),
      child: Appear(i, child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        leading: Stack(alignment: Alignment.center, children: [
          trackArt(t, 48),
          if (on) Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
              child: Center(child: s.p.playing ? const Eq(22) : const Icon(Icons.pause_rounded, size: 22))),
        ]),
        title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700, color: on ? red : Colors.white)),
        subtitle: Text(t.artist.isEmpty ? 'VAULT' : t.artist, maxLines: 1, style: const TextStyle(color: Colors.white54)),
        trailing: ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(10),
            child: Icon(Icons.drag_handle_rounded, color: Colors.white38))),
        onTap: () { buzz(); s.play(s.queue, i); },
      )));
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: S.i, builder: (c, _) {
    final s = S.i;
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(22, 6, 14, 8), child: Row(children: [
        const Expanded(child: Text('Playing Next', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
        _pill(Icons.shuffle_rounded, s.shuffle, () => setState(() => s.shuffle = !s.shuffle)),
        _pill(s.repeat == 2 ? Icons.repeat_one_rounded : Icons.repeat_rounded, s.repeat > 0, () => setState(() => s.repeat = (s.repeat + 1) % 3)),
      ])),
      Expanded(child: ReorderableListView.builder(buildDefaultDragHandles: false, padding: const EdgeInsets.only(bottom: 20),
        itemCount: s.queue.length, onReorder: s.moveInQueue,
        proxyDecorator: (child, i, a) => AnimatedBuilder(animation: a, builder: (_, __) {
          final v = Curves.easeOut.transform(a.value);
          return Transform.scale(scale: 1 + .04 * v, child: Material(color: Colors.transparent, child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: Colors.white.withOpacity(.16),
                  boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 22 * v)]), child: child)));
        }),
        itemBuilder: (_, i) => _row(i))),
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
        SizedBox(height: 22, child: Center(child: AnimatedContainer(duration: const Duration(milliseconds: 220), curve: Curves.easeOutBack,
            height: drag == null ? 7 : 14, child: ClipRRect(borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(value: at, minHeight: 14, backgroundColor: Colors.white24,
                  color: drag == null ? Colors.white60 : Colors.white))))),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(fmt(pos), style: small), Text('-${fmt(d - pos)}', style: small),
        ]),
      ])));
  });
}

/// Lyrics sync line by line: the current line lights up, the rest blur away.
class LyricsView extends StatefulWidget {
  final Track t;
  const LyricsView(this.t, {super.key});
  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> with SingleTickerProviderStateMixin {
  late final AnimationController breathe = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  List<GlobalKey> keys = [];
  List<Line> lines = [];
  String raw = '\u0000';
  int last = -2;
  static const lead = 140; // light the line a touch early so it is already up when sung

  @override
  void dispose() {
    breathe.dispose();
    super.dispose();
  }

  void _read() {
    if (raw == widget.t.lyrics) return;
    raw = widget.t.lyrics;
    lines = parseLyrics(raw).where((l) => l.text.isNotEmpty).toList();
    keys = List.generate(lines.length, (_) => GlobalKey());
  }

  @override
  Widget build(BuildContext c) {
    _read();
    if (lines.isEmpty) return const Center(child: Text('No lyrics yet', style: TextStyle(color: Colors.white60)));
    final synced = lines.any((l) => l.ms != null);
    final first = lines.map((l) => l.ms).whereType<int>().fold<int?>(null, (a, b) => a == null ? b : min(a, b));
    final style = TextStyle(fontSize: Cfg.d('lyricSize') + 6, height: 1.2, fontWeight: FontWeight.w800, letterSpacing: -.5);
    final align = Cfg.on('lyricCenter') ? TextAlign.center : TextAlign.left;
    final bright = Cfg.on('lyricAccent') ? red : Colors.white;
    return StreamBuilder<Duration>(stream: S.i.p.positionStream, builder: (_, sn) {
      final pos = S.i.p.position.inMilliseconds + lead;
      int active = -1;
      for (int i = 0; i < lines.length; i++) {
        final ms = lines[i].ms;
        if (ms != null && ms <= pos && (active < 0 || ms >= lines[active].ms!)) active = i;
      }
      if (active != last && Cfg.on('follow')) {
        last = active;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (active < 0 || active >= keys.length) return;
          final x = keys[active].currentContext;
          if (x != null) Scrollable.ensureVisible(x, alignment: .14, duration: const Duration(milliseconds: 700), curve: Curves.easeOutQuart);
        });
      }
      final intro = synced && active < 0 && first != null && first > 2500;
      return ShaderMask(blendMode: BlendMode.dstIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent], stops: [0, .06, .85, 1]).createShader(r),
        child: SingleChildScrollView(padding: const EdgeInsets.only(top: 30, bottom: 260),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AnimatedSize(duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic,
                child: intro ? _dots(pos / (first ?? 1), align) : const SizedBox(width: double.infinity)),
            for (int i = 0; i < lines.length; i++)
              _LyricLine(key: keys[i], text: lines[i].text, on: i == active, synced: synced,
                  far: active < 0 ? 1 : (i - active).abs(), style: style, align: align, bright: bright,
                  onTap: lines[i].ms == null ? null : () => S.i.p.seek(Duration(milliseconds: lines[i].ms!))),
          ])));
    });
  }

  /// Three dots that fill in and breathe while the intro plays.
  Widget _dots(double p, TextAlign align) => Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 22),
      child: AnimatedBuilder(animation: breathe, builder: (_, __) => Row(
          mainAxisAlignment: align == TextAlign.center ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
        for (int i = 0; i < 3; i++) Container(width: 16, height: 16, margin: const EdgeInsets.only(right: 10),
            transform: Matrix4.identity()..scale(1 + .1 * sin(2 * pi * breathe.value + i * .7)),
            transformAlignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(.25 + .7 * (p * 3 - i).clamp(0.0, 1.0)))),
      ])));
}

class _LyricLine extends StatelessWidget {
  final String text;
  final bool on, synced;
  final int far;
  final TextStyle style;
  final TextAlign align;
  final Color bright;
  final VoidCallback? onTap;
  const _LyricLine({super.key, required this.text, required this.on, required this.synced, required this.far,
      required this.style, required this.align, required this.bright, this.onTap});

  @override
  Widget build(BuildContext c) {
    final lit = !synced || on;
    final color = lit ? (synced ? bright : Colors.white) : Colors.white.withOpacity(Cfg.d('lyricDim'));
    final blur = lit ? 0.0 : min(far * 1.1, 4.0);
    Widget t = AnimatedDefaultTextStyle(duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic, textAlign: align,
        style: style.copyWith(color: color, shadows: on && synced ? [Shadow(color: bright.withOpacity(.5), blurRadius: 28)] : const <Shadow>[]),
        child: Text(text));
    t = AnimatedScale(scale: lit ? 1 : .92, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic,
        alignment: align == TextAlign.center ? Alignment.center : Alignment.centerLeft, child: t);
    t = TweenAnimationBuilder<double>(tween: Tween(end: blur), duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic, child: t,
        builder: (_, v, ch) => ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: max(v, .01), sigmaY: max(v, .01), tileMode: TileMode.decal), child: ch));
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(vertical: 13), child: t));
  }
}
