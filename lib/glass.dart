import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'main.dart';

class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  const Glass({super.key, required this.child, this.radius = 28, this.padding = EdgeInsets.zero});
  @override
  Widget build(BuildContext c) => ClipRRect(borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withOpacity(.14)),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Colors.white.withOpacity(.13), Colors.white.withOpacity(.04)])),
        child: Material(type: MaterialType.transparency,
            child: Padding(padding: padding, child: child)))));
}

/// Soft colour behind the glass so it has something to blur.
Widget ambient(Widget child) => DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [const Color(0xFF2B0A12), bg, bg, const Color(0xFF1C0910)])),
    child: child);
