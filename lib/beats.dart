import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import 'main.dart';
import 'cfg.dart';
import 'glass.dart';

/// YouTube now rejects embeds that don't identify the app (error 152/153), so the page is
/// loaded with the app's bundle id as its origin and the IFrame API is told the same.
const _origin = 'https://com.vendr.vault';

String _html(String id) => """<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p{position:absolute;top:0;left:0;width:100%;height:100%}</style>
</head><body><div id="p"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var player, pending = '$id';
function onYouTubeIframeAPIReady() {
  player = new YT.Player('p', {
    videoId: pending,
    playerVars: {autoplay: 1, playsinline: 1, fs: 0, rel: 0, modestbranding: 1, origin: '$_origin'},
    events: {onError: function(e) { Err.postMessage(String(e.data)); }}
  });
}
function load(id) { if (player && player.loadVideoById) { player.loadVideoById(id); } else { pending = id; } }
function pause() { if (player && player.pauseVideo) { player.pauseVideo(); } }
</script></body></html>""";

/// One YouTube beat from a search.
class Beat {
  final String id, title, channel, thumb;
  const Beat(this.id, this.title, this.channel, this.thumb);
  Map<String, String> toJson() => {'id': id, 'title': title, 'channel': channel, 'thumb': thumb};
  factory Beat.fromJson(Map j) => Beat(j['id'], j['title'], j['channel'], j['thumb']);
}

String _unesc(String s) => s.replaceAll('&amp;', '&').replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'").replaceAll('&lt;', '<').replaceAll('&gt;', '>');

File _file(String n) => File('${S.i.dir.path}/$n');
String _readKey() { try { return _file('ytkey.txt').readAsStringSync().trim(); } catch (_) { return ''; } }

Future<dynamic> _get(Uri u) async {
  final cl = HttpClient();
  try {
    final r = await (await cl.getUrl(u)).close();
    final j = jsonDecode(await r.transform(utf8.decoder).join());
    if (r.statusCode != 200) throw (j['error']?['message'] ?? 'Request failed (${r.statusCode})');
    return j;
  } finally {
    cl.close();
  }
}

/// YouTube Data API search. Only embeddable videos, so they always play inside the app.
Future<List<Beat>> ytSearch(String q, String key, {int max = 25}) async {
  final j = await _get(Uri.https('www.googleapis.com', '/youtube/v3/search', {
    'part': 'snippet', 'type': 'video', 'maxResults': '$max', 'videoEmbeddable': 'true', 'q': q, 'key': key,
  }));
  return [for (final it in j['items'] as List)
    if (it['id']?['videoId'] != null) Beat(
      it['id']['videoId'],
      _unesc(it['snippet']['title'] ?? ''),
      _unesc(it['snippet']['channelTitle'] ?? ''),
      it['snippet']['thumbnails']?['medium']?['url'] ?? '',
    )];
}

const _skip = ['youtube.', 'youtu.be', 'instagram.', 'twitter.', 'x.com', 'tiktok.', 'facebook.', 'discord.',
  'spotify.', 'snapchat.', 'twitch.', 'apple.com', 'soundcloud.', 'google.com/maps'];
const _good = ['beatstars', 'airbit', 'traktrain', 'drive.google', 'dropbox', 'mediafire', 'wetransfer', 'bandcamp', 'gumroad', 'sellfy'];

/// The producer's own links from the video description (their download or store page).
/// Costs 1 quota unit.
Future<List<String>> ytLinks(String id, String key) async {
  final j = await _get(Uri.https('www.googleapis.com', '/youtube/v3/videos', {'part': 'snippet', 'id': id, 'key': key}));
  final items = j['items'] as List;
  if (items.isEmpty) return [];
  final text = (items[0]['snippet']['description'] ?? '') as String;
  final urls = <String>[];
  for (final m in RegExp(r'https?://[^\s<>"' "'" r')\]]+').allMatches(text)) {
    final u = m.group(0)!.replaceAll(RegExp(r'[.,;!]+$'), '');
    if (Uri.tryParse(u)?.host.isEmpty ?? true) continue;
    if (_skip.any(u.contains) || urls.contains(u)) continue;
    urls.add(u);
  }
  int rank(String u) => _good.any(u.contains) ? 0 : 1;
  urls.sort((a, b) => rank(a).compareTo(rank(b)));
  return urls.take(3).toList();
}

class BeatsPage extends StatefulWidget {
  const BeatsPage({super.key});
  @override
  State<BeatsPage> createState() => _BeatsState();
}

class _BeatsState extends State<BeatsPage> {
  // (label, search query). Each shelf costs one search when the feed refreshes (cached 12h).
  static const shelves = [('Che', 'che type beat'), ('Osamason', 'osamason type beat'),
    ('Ken Carson', 'ken carson type beat'), ('Yeat', 'yeat type beat')];
  static const chips = ['Che', 'Osamason', 'Ken Carson', 'Yeat', 'Playboi Carti', 'Summrs', 'Rage', 'Plugg'];

  final q = TextEditingController();
  final keyCtl = TextEditingController();
  final focus = FocusNode();
  String key = _readKey();

  Map<String, List<Beat>> feed = {};
  bool feedLoading = false;
  String? feedError;

  bool searched = false;
  String lastQuery = '';
  List<Beat> results = [];
  bool loading = false;
  String? error;

  List<Beat> saved = [];
  Beat? now;
  List<String> links = [];
  bool linksDone = false;
  WebViewController? web;
  String? playerErr;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    // If a vault song starts, stop the beat so they never play over each other.
    _sub = S.i.p.playingStream.listen((on) { if (on) web?.runJavaScript('pause()'); });
    try {
      saved = [for (final b in jsonDecode(_file('beatsaved.json').readAsStringSync())) Beat.fromJson(b)];
    } catch (_) {}
    loadFeed();
  }

  @override
  void dispose() {
    _sub?.cancel();
    q.dispose();
    keyCtl.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> loadFeed({bool force = false}) async {
    if (key.isEmpty) return;
    final f = _file('beatfeed.json');
    if (!force) {
      try {
        final j = jsonDecode(f.readAsStringSync());
        if (DateTime.now().millisecondsSinceEpoch - (j['t'] as int) < 12 * 3600 * 1000) {
          final m = {for (final e in (j['s'] as Map).entries) e.key as String: [for (final b in e.value) Beat.fromJson(b)]};
          if (m.length == shelves.length) { setState(() => feed = m); return; }
        }
      } catch (_) {}
    }
    setState(() { feedLoading = true; feedError = null; });
    try {
      final m = <String, List<Beat>>{};
      for (final s in shelves) { m[s.$2] = await ytSearch(s.$2, key, max: 12); }
      f.writeAsStringSync(jsonEncode({'t': DateTime.now().millisecondsSinceEpoch,
        's': {for (final e in m.entries) e.key: [for (final b in e.value) b.toJson()]}}));
      if (!mounted) return;
      setState(() => feed = m);
    } catch (e) {
      if (!mounted) return;
      setState(() => feedError = '$e');
    }
    if (mounted) setState(() => feedLoading = false);
  }

  Future<void> search([String? s]) async {
    final t = (s ?? q.text).trim();
    if (t.isEmpty) return;
    q.text = t;
    focus.unfocus();
    setState(() { loading = true; error = null; searched = true; lastQuery = t; });
    try {
      final r = await ytSearch(t, key);
      if (!mounted) return;
      setState(() { results = r; loading = false; if (r.isEmpty) error = 'No beats found for "$t"'; });
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; error = '$e'; });
    }
  }

  void clearSearch() => setState(() { searched = false; results = []; error = null; q.clear(); });

  void play(Beat b) {
    buzz();
    S.i.p.pause();
    if (web == null) {
      web = _makeWeb(b.id);
    } else {
      web!.runJavaScript("load('${b.id}')");
    }
    setState(() { now = b; links = []; linksDone = false; playerErr = null; });
    ytLinks(b.id, key).then((l) {
      if (mounted && now?.id == b.id) setState(() { links = l; linksDone = true; });
    }).catchError((_) {
      if (mounted && now?.id == b.id) setState(() => linksDone = true);
    });
  }

  WebViewController _makeWeb(String id) {
    final PlatformWebViewControllerCreationParams params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(allowsInlineMediaPlayback: true, mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{})
        : const PlatformWebViewControllerCreationParams();
    return WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel('Err', onMessageReceived: (m) { if (mounted) setState(() => playerErr = m.message); })
      ..setNavigationDelegate(NavigationDelegate(onNavigationRequest: (r) {
        // Keep people inside the app: only the player page itself may load as the main frame.
        if (!r.isMainFrame || r.url.startsWith(_origin) || r.url.startsWith('about:')) return NavigationDecision.navigate;
        return NavigationDecision.prevent;
      }))
      ..loadHtmlString(_html(id), baseUrl: _origin);
  }

  bool get isSaved => now != null && saved.any((b) => b.id == now!.id);

  void toggleSave() {
    buzz();
    setState(() {
      if (isSaved) { saved.removeWhere((b) => b.id == now!.id); } else { saved.insert(0, now!); }
    });
    _file('beatsaved.json').writeAsStringSync(jsonEncode([for (final b in saved) b.toJson()]));
  }

  void saveKey() {
    final k = keyCtl.text.trim();
    if (k.isEmpty) return;
    _file('ytkey.txt').writeAsStringSync(k);
    keyCtl.clear();
    setState(() => key = k);
    loadFeed(force: true);
  }

  void resetKey() {
    try { _file('ytkey.txt').deleteSync(); } catch (_) {}
    setState(() { key = ''; feed = {}; results = []; searched = false; error = null; });
  }

  @override
  Widget build(BuildContext c) {
    if (key.isEmpty) return _setup();
    return Column(children: [
      if (now != null) _player(),
      Expanded(child: RefreshIndicator(color: red, onRefresh: () => loadFeed(force: true),
        child: ListView(padding: const EdgeInsets.only(bottom: 200), children: [
          _hero(),
          if (searched) ..._resultsList() else ..._feedList(),
        ]))),
    ]);
  }

  // ---------- landing header: liquid glass over soft colour ----------
  Widget _blob(Color col, double s) => IgnorePointer(child: Container(width: s, height: s,
      decoration: BoxDecoration(shape: BoxShape.circle,
          gradient: RadialGradient(colors: [col.withOpacity(.6), col.withOpacity(0)]))));

  Widget _hero() => Stack(clipBehavior: Clip.none, children: [
    Positioned(top: -20, left: -50, child: _blob(red, 260)),
    Positioned(top: 90, right: -70, child: _blob(const Color(0xFF3B82F6), 240)),
    Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 6), child: Glass(radius: 34,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.graphic_eq_rounded, color: red, size: 20),
          const SizedBox(width: 6),
          Text('BEATS', style: TextStyle(color: red, fontWeight: FontWeight.w800, letterSpacing: 1.6, fontSize: 13)),
          const Spacer(),
          GestureDetector(onTap: resetKey, child: const Icon(Icons.vpn_key_outlined, size: 18, color: Colors.white54)),
        ]),
        const SizedBox(height: 10),
        const Text('Find your\nbeats', style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800, height: 1.0, letterSpacing: -1.2)),
        const SizedBox(height: 10),
        const Text('Type beats from YouTube. Search any artist or vibe.', style: TextStyle(color: Colors.white60, height: 1.3)),
        const SizedBox(height: 16),
        _searchField(),
        const SizedBox(height: 14),
        SizedBox(height: 38, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: chips.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => Bounce(scale: .93, onTap: () { buzz(); search('${chips[i]} type beat'); },
            child: DecoratedBox(
              decoration: BoxDecoration(color: Colors.white.withOpacity(.1), borderRadius: BorderRadius.circular(19),
                  border: Border.all(color: Colors.white.withOpacity(.14))),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(child: Text(chips[i], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)))))))),
      ]))),
  ]);

  Widget _searchField() => DecoratedBox(
    decoration: BoxDecoration(color: Colors.white.withOpacity(.1), borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withOpacity(.14))),
    child: SizedBox(height: 50, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
      const Icon(Icons.search_rounded, color: Colors.white60),
      const SizedBox(width: 10),
      Expanded(child: TextField(controller: q, focusNode: focus, cursorColor: red,
        textInputAction: TextInputAction.search, onSubmitted: (_) => search(), onChanged: (_) => setState(() {}),
        style: const TextStyle(fontSize: 16),
        decoration: const InputDecoration(border: InputBorder.none, isDense: true,
            hintText: 'Search beats, e.g. che type beat', hintStyle: TextStyle(color: Colors.white38)))),
      if (q.text.isNotEmpty) GestureDetector(onTap: clearSearch,
          child: const Icon(Icons.cancel_rounded, size: 18, color: Colors.white38)),
    ]))));

  // ---------- player card ----------
  // No blur behind the video: a platform view under a BackdropFilter can render blank on iOS.
  Widget _player() => Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: DecoratedBox(
      decoration: BoxDecoration(color: Colors.white.withOpacity(.08), borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white.withOpacity(.14))),
      child: Padding(padding: const EdgeInsets.all(6), child: Column(children: [
        ClipRRect(borderRadius: BorderRadius.circular(20),
            child: AspectRatio(aspectRatio: 16 / 9, child: WebViewWidget(controller: web!))),
        if (playerErr != null) Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: Align(alignment: Alignment.centerLeft,
            child: _pill(Icons.open_in_new_rounded, 'Open on YouTube',
                () => launchUrl(Uri.parse('https://www.youtube.com/watch?v=${now!.id}'), mode: LaunchMode.externalApplication)))),
        Padding(padding: const EdgeInsets.fromLTRB(10, 10, 6, 4), child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(now!.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(now!.channel, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 13)),
          ])),
          IconButton(onPressed: toggleSave,
              icon: Icon(isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: isSaved ? red : Colors.white70)),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(10, 2, 10, 10), child: Align(alignment: Alignment.centerLeft, child: _getBeat())),
      ]))));

  /// Links to the producer's own download or store page, taken from the video description.
  void copyLink() {
    Clipboard.setData(ClipboardData(text: 'https://www.youtube.com/watch?v=${now!.id}'));
    toast(context, 'Link copied');
  }

  Widget _getBeat() => Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
    _pill(Icons.link_rounded, 'Copy link', copyLink),
    if (!linksDone) const Text('Checking for download link...', style: TextStyle(color: Colors.white38, fontSize: 13))
    else if (links.isEmpty) const Text('No download link', style: TextStyle(color: Colors.white38, fontSize: 13))
    else for (final u in links) _pill(Icons.download_rounded, Uri.parse(u).host.replaceFirst('www.', ''),
        () => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)),
  ]);

  Widget _pill(IconData i, String label, VoidCallback f) => Bounce(scale: .94, onTap: () { buzz(); f(); },
    child: DecoratedBox(
      decoration: BoxDecoration(color: red.withOpacity(.18), borderRadius: BorderRadius.circular(20),
          border: Border.all(color: red.withOpacity(.5))),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 18, color: red),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: red, fontWeight: FontWeight.w700, fontSize: 14)),
      ]))));

  // ---------- feed ----------
  List<Widget> _feedList() => [
    if (feedLoading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: Color(0xFFE32636)))),
    if (feedError != null) Padding(padding: const EdgeInsets.all(24),
        child: Text(feedError!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, height: 1.4))),
    if (saved.isNotEmpty) _shelf('Saved', saved),
    for (final s in shelves) if (feed[s.$2]?.isNotEmpty ?? false) _shelf('${s.$1} type beats', feed[s.$2]!),
  ];

  Widget _shelf(String title, List<Beat> l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
        child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -.3))),
    SizedBox(height: 206, child: ListView.separated(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: l.length, separatorBuilder: (_, __) => const SizedBox(width: 14),
      itemBuilder: (_, i) => Appear(i > 5 ? 5 : i, child: _card(l[i])))),
  ]);

  Widget _card(Beat b) {
    final on = now?.id == b.id;
    return Bounce(scale: .96, onTap: () => play(b), child: SizedBox(width: 220, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(borderRadius: BorderRadius.circular(20), child: SizedBox(width: 220, height: 124, child: Stack(fit: StackFit.expand, children: [
        Image.network(b.thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.white12)),
        if (on) ColoredBox(color: Colors.black54, child: Center(child: Icon(Icons.graphic_eq_rounded, color: red, size: 32))),
      ]))),
      const SizedBox(height: 8),
      Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: on ? red : null)),
      const SizedBox(height: 2),
      Text(b.channel, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12)),
    ])));
  }

  // ---------- search results ----------
  List<Widget> _resultsList() {
    final head = Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 12), child: Row(children: [
      Expanded(child: Text('Results for "$lastQuery"', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
      GestureDetector(onTap: clearSearch, child: Text('Back to feed', style: TextStyle(color: red, fontWeight: FontWeight.w700))),
    ]));
    if (loading) return [head, const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: Color(0xFFE32636))))];
    if (error != null) return [head, Padding(padding: const EdgeInsets.all(24),
        child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, height: 1.4)))];
    return [head, for (int i = 0; i < results.length; i++)
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Appear(i > 8 ? 8 : i, child: _row(results[i])))];
  }

  Widget _row(Beat b) {
    final on = now?.id == b.id;
    return Bounce(scale: .98, onTap: () => play(b), child: Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [
      ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 128, height: 72,
          child: Image.network(b.thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.white12)))),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: on ? red : null)),
        const SizedBox(height: 3),
        Text(b.channel, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 13)),
      ])),
      if (on) Padding(padding: const EdgeInsets.only(left: 8), child: Icon(Icons.graphic_eq_rounded, color: red)),
    ])));
  }

  // ---------- one-time API key setup ----------
  Widget _setup() => ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 200), children: [
    Glass(radius: 28, padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('One-time setup', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Find Beats searches YouTube, which needs a free API key:\n\n'
          '1. Go to console.cloud.google.com and create a project\n'
          '2. Enable "YouTube Data API v3"\n'
          '3. Credentials, then Create credentials, then API key\n'
          '4. Paste it below',
          style: TextStyle(color: Colors.white70, height: 1.45)),
      const SizedBox(height: 16),
      TextField(controller: keyCtl, cursorColor: red, autocorrect: false, onSubmitted: (_) => saveKey(),
        decoration: InputDecoration(filled: true, fillColor: Colors.white10, hintText: 'Paste API key',
            hintStyle: const TextStyle(color: Colors.white38),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
      const SizedBox(height: 14),
      GlassButton(icon: Icons.check_rounded, label: 'Save key', onTap: saveKey),
    ])),
  ]);
}
