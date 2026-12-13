import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'main.dart';
import 'cfg.dart';

class Glass extends StatelessWidget {
  final Widget child;
  final double? radius;
  final EdgeInsets padding;
  const Glass({super.key, required this.child, this.radius, this.padding = EdgeInsets.zero});
  @override
  Widget build(BuildContext c) {
    final r = radius ?? Cfg.d('round');
    return ClipRRect(borderRadius: BorderRadius.circular(r),
    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: Cfg.d('blur'), sigmaY: Cfg.d('blur')),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(r),
            border: Border.all(color: Colors.white.withOpacity(.14)),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Colors.white.withOpacity(Cfg.d('glass')), Colors.white.withOpacity(Cfg.d('glass') / 3)])),
        child: Material(type: MaterialType.transparency,
            child: Padding(padding: padding, child: child)))));
  }
}

/// Soft colour behind the glass so it has something to blur.
Widget ambient(Widget child) => DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: Cfg.on('glow') ? [Cfg.color('theme'), bg, bg, Color.lerp(Cfg.color('theme'), bg, .35)!] : [bg, bg])),
    child: child);
