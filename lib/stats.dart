import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'main.dart';
import 'cfg.dart';

class Stats extends ChangeNotifier {
  static final Stats i = Stats._();
  Stats._();
  Map<String, dynamic> secs = {}, plays = {}; // day -> track id -> value
  List<String> recent = [];
  Timer? _timer;
  String _id = '';
  int _run = 0, _dirty = 0;
  File get _file => File('${S.i.dir.path}/stats.json');
  static String day(DateTime d) => '${d.year}-${d.month}-${d.day}';

  void start() {
    if (_timer != null) return;
    try {
      final j = jsonDecode(_file.readAsStringSync());
      secs = Map<String, dynamic>.from(j['secs']);
      plays = Map<String, dynamic>.from(j['plays']);
      recent = List<String>.from(j['recent'] ?? []);
    } catch (_) {}
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final t = S.i.cur;
    if (t == null || !S.i.p.playing || S.i.p.processingState != ProcessingState.ready) return;
    if (t.id != _id) { _id = t.id; _run = 0; }
    if (recent.isEmpty || recent.first != t.id) {
      recent..remove(t.id)..insert(0, t.id);
      if (recent.length > 20) recent.removeLast();
    }
    final k = day(DateTime.now());
    final s = secs.putIfAbsent(k, () => <String, dynamic>{});
    s[t.id] = (s[t.id] ?? 0) + 1;
    if (++_run == Cfg.m['playAfter']!.toInt()) {
      final p = plays.putIfAbsent(k, () => <String, dynamic>{});
      p[t.id] = (p[t.id] ?? 0) + 1;
    }
    if (++_dirty >= 5) {
      _dirty = 0;
      _file.writeAsString(jsonEncode({'secs': secs, 'plays': plays, 'recent': recent}));
    }
    notifyListeners();
  }

  /// Totals per track over the last [days] days, or all time when 0.
  Map<String, int> total(Map<String, dynamic> src, int days) {
    final now = DateTime.now();
    final keep = {for (int n = 0; n < days; n++) day(DateTime(now.year, now.month, now.day - n))};
    final out = <String, int>{};
    src.forEach((k, v) {
      if (days == 0 || keep.contains(k)) {
        (v as Map).forEach((id, n) => out['$id'] = (out['$id'] ?? 0) + (n as num).toInt());
      }
    });
    return out;
  }

  List<Track> get lastPlayed => [
        for (final id in recent) ...S.i.tracks.where((t) => t.id == id)
      ];

  List<Track> top([int days = 0]) {
    final m = total(secs, days);
    return S.i.tracks.where((t) => m.containsKey(t.id)).toList()..sort((a, b) => m[b.id]!.compareTo(m[a.id]!));
  }
}
