import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'main.dart';
import 'cfg.dart';

/// Blur plus a saturation lift: that colour boost is what makes glass feel like iOS glass.
ImageFilter glassFilter(double sigma) => ImageFilter.compose(
    outer: const ColorFilter.matrix(<double>[
      1.3148, -0.286, -0.0288, 0, 0,
      -0.0852, 1.114, -0.0288, 0, 0,
      -0.0852, -0.286, 1.3712, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    inner: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma));

/// Thin bright edge that catches light at the top left and bottom right.
class _Rim extends CustomPainter {
  final BorderRadius r;
  const _Rim(this.r);
  @override
  void paint(Canvas canvas, Size s) {
    final all = Offset.zero & s;
    canvas.drawRRect(r.toRRect(all.deflate(.6)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xA6FFFFFF), Color(0x10FFFFFF), Color(0x10FFFFFF), Color(0x70FFFFFF)],
          stops: [0, .38, .62, 1]).createShader(all));
  }
  @override
  bool shouldRepaint(_Rim o) => o.r != r;
}

/// Adds the glass edge to any widget (used on gradient cards).
class Rimmed extends StatelessWidget {
  final Widget child;
  final double radius;
  const Rimmed({super.key, required this.child, this.radius = 22});
  @override
  Widget build(BuildContext c) => CustomPaint(foregroundPainter: _Rim(BorderRadius.circular(radius)), child: child);
}

class Glass extends StatelessWidget {
  final Widget child;
  final double? radius;
  final EdgeInsets padding;
  final double tint; // darkens the glass, for sheets over bright content
  final Color? color; // optional colour wash
  const Glass({super.key, required this.child, this.radius, this.padding = EdgeInsets.zero, this.tint = 0, this.color});
  @override
  Widget build(BuildContext c) {
    final r = BorderRadius.circular(radius ?? Cfg.d('round'));
    final fill = Cfg.d('glass');
    return CustomPaint(foregroundPainter: _Rim(r), child: ClipRRect(borderRadius: r,
      child: BackdropFilter(filter: glassFilter(Cfg.d('blur')),
        child: DecoratedBox(
          decoration: BoxDecoration(
              color: color ?? (tint > 0 ? Colors.black.withOpacity(tint) : null),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Colors.white.withOpacity(fill * 1.25), Colors.white.withOpacity(fill * .45)])),
          child: Material(type: MaterialType.transparency, child: Padding(padding: padding, child: child))))));
  }
}

/// Soft colour behind the glass so it has something to blur.
Widget ambient(Widget child) => DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: Cfg.on('glow') ? [Cfg.color('theme'), bg, bg, Color.lerp(Cfg.color('theme'), bg, .35)!] : [bg, bg])),
    child: child);

/// Squishes on press and springs back, like iOS buttons.
class Bounce extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  const Bounce({super.key, required this.child, this.onTap, this.scale = .9});
  @override
  State<Bounce> createState() => _BounceState();
}

class _BounceState extends State<Bounce> {
  bool down = false;
  @override
  Widget build(BuildContext c) => GestureDetector(behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => down = true),
      onTapUp: (_) => setState(() => down = false),
      onTapCancel: () => setState(() => down = false),
      onTap: widget.onTap,
      child: AnimatedScale(scale: down ? widget.scale : 1, duration: Duration(milliseconds: down ? 100 : 480),
          curve: down ? Curves.easeOut : Curves.elasticOut, child: widget.child));
}

/// A floating glass sheet that slides up from the bottom.
class GlassSheet extends StatelessWidget {
  final Widget child;
  final double? heightFactor;
  const GlassSheet({super.key, required this.child, this.heightFactor});
  @override
  Widget build(BuildContext c) {
    final handle = Padding(padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Container(width: 38, height: 5, decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(3))));
    final body = heightFactor == null
        ? Column(mainAxisSize: MainAxisSize.min, children: [handle, Flexible(child: child)])
        : SizedBox(height: MediaQuery.of(c).size.height * heightFactor!, child: Column(children: [handle, Expanded(child: child)]));
    return Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: SafeArea(top: false, child: Glass(radius: 38, tint: .34, child: body)));
  }
}

Future<T?> showGlass<T>(BuildContext c, Widget Function(BuildContext) build, {double? heightFactor}) => showModalBottomSheet<T>(
    context: c, backgroundColor: Colors.transparent, barrierColor: Colors.black54, elevation: 0,
    isScrollControlled: true, useSafeArea: true,
    sheetAnimationStyle: const AnimationStyle(duration: Duration(milliseconds: 460), reverseDuration: Duration(milliseconds: 280),
        curve: Curves.easeOutQuart, reverseCurve: Curves.easeInCubic),
    builder: (x) => GlassSheet(heightFactor: heightFactor, child: build(x)));

/// One tappable row for a glass sheet. [n] staggers the entrance.
Widget glassItem(IconData i, String label, VoidCallback f, {Color? color, int n = 0}) => Appear(n, child: Bounce(scale: .97, onTap: f,
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15), child: Row(children: [
      Icon(i, color: color, size: 24),
      const SizedBox(width: 18),
      Expanded(child: Text(label, style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w600, color: color))),
    ]))));

Future<bool> glassConfirm(BuildContext c, String m, {String yes = 'Confirm'}) async => await showGeneralDialog<bool>(
    context: c, barrierDismissible: true, barrierLabel: 'close', barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (x, _, __) => Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 34),
      child: Glass(radius: 30, tint: .36, padding: const EdgeInsets.fromLTRB(22, 26, 22, 10), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(m, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.3)),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel', style: TextStyle(color: Colors.white70)))),
          Expanded(child: TextButton(onPressed: () => Navigator.pop(x, true),
              child: Text(yes, style: TextStyle(color: red, fontWeight: FontWeight.w800)))),
        ]),
      ])))),
    transitionBuilder: (_, a, __, ch) => AnimatedBuilder(animation: a, builder: (_, __) => Opacity(
        opacity: a.value.clamp(0.0, 1.0),
        child: Transform.scale(scale: .82 + .18 * Curves.easeOutBack.transform(a.value), child: ch)))) ?? false;

/// The speech bubble with quote marks used for lyrics (outlined, or filled with cut-out quotes).
class QuoteIcon extends StatelessWidget {
  final double size;
  final Color color;
  final bool filled;
  const QuoteIcon({super.key, this.size = 26, this.color = Colors.white, this.filled = false});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(tween: Tween(end: filled ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic,
      builder: (_, v, __) => CustomPaint(size: Size.square(size), painter: _QuotePainter(color, v)));
}

class _QuotePainter extends CustomPainter {
  final Color c;
  final double v;
  const _QuotePainter(this.c, this.v);

  Path _comma(double cx, double cy, double r) => Path()
    ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r))
    ..moveTo(cx + r, cy)
    ..quadraticBezierTo(cx + r, cy + r * 2.1, cx - r * .85, cy + r * 2.6)
    ..lineTo(cx, cy)
    ..close();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final body = Path.combine(PathOperation.union,
        Path()..addRRect(RRect.fromLTRBR(.09 * w, .11 * w, .91 * w, .76 * w, Radius.circular(.22 * w))),
        Path()..moveTo(.2 * w, .7 * w)..lineTo(.2 * w, .94 * w)..lineTo(.47 * w, .72 * w)..close());
    canvas.saveLayer(Offset.zero & s, Paint());
    if (v > 0) canvas.drawPath(body, Paint()..color = c.withOpacity(v));
    canvas.drawPath(body, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .085 * w
      ..strokeJoin = StrokeJoin.round
      ..color = c);
    final q = Paint()
      ..color = c
      ..blendMode = v > .5 ? BlendMode.clear : BlendMode.srcOver;
    for (final x in const [.37, .65]) {
      canvas.drawPath(_comma(x * w, .37 * w, .07 * w), q);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_QuotePainter o) => o.c != c || o.v != v;
}


/// Round glass button, like the back button in Apple Music.
class GlassCircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  const GlassCircle({super.key, required this.icon, required this.onTap, this.size = 46});
  @override
  Widget build(BuildContext c) => Semantics(button: true, child: Bounce(scale: .86, onTap: () { buzz(); onTap(); },
      child: SizedBox(width: size, height: size, child: Glass(radius: size / 2, child: Center(child: Icon(icon, size: 21))))));
}

/// One glass capsule holding a few icon buttons side by side.
class GlassActions extends StatelessWidget {
  final List<Widget> children;
  const GlassActions({super.key, required this.children});
  @override
  Widget build(BuildContext c) => SizedBox(height: 46, child: Glass(radius: 23,
      padding: const EdgeInsets.symmetric(horizontal: 4), child: Row(mainAxisSize: MainAxisSize.min, children: children)));
}

/// An icon that sits inside a [GlassActions] capsule.
Widget glassIcon(IconData i, VoidCallback f, {String? label}) => Semantics(button: true, label: label,
    child: Bounce(scale: .78, onTap: () { buzz(); f(); },
        child: SizedBox(width: 44, height: 46, child: Icon(i, size: 22))));

/// Big glass pill with an accent wash (Play / Shuffle / Add Songs).
class GlassButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double height;
  const GlassButton({super.key, required this.icon, required this.label, required this.onTap, this.height = 54});
  @override
  Widget build(BuildContext c) => Bounce(scale: .95, onTap: () { buzz(); onTap(); },
      child: SizedBox(height: height, child: Glass(radius: height / 2, color: red.withOpacity(.16),
          child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: red, size: 24),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: red, fontSize: 17, fontWeight: FontWeight.w700)),
          ])))));
}
