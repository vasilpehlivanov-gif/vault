import 'package:flutter/material.dart';
import 'main.dart';
import 'cfg.dart';
import 'glass.dart';

/// Tab bar with a glass lens you can tap or drag across, like iOS 26.
class LiquidBar extends StatefulWidget {
  final int tab;
  final ValueChanged<int> onTab;
  const LiquidBar({super.key, required this.tab, required this.onTab});
  @override
  State<LiquidBar> createState() => _BarState();
}

class _BarState extends State<LiquidBar> {
  static const items = [(Icons.home_rounded, 'Home'), (Icons.lock_rounded, 'Vault'),
    (Icons.bar_chart_rounded, 'Stats'), (Icons.search_rounded, 'Search'), (Icons.graphic_eq_rounded, 'Beats')];
  double? x; // finger position in tab units while held

  @override
  Widget build(BuildContext c) => Glass(radius: 40, padding: const EdgeInsets.all(5), child: LayoutBuilder(builder: (_, box) {
    final w = box.maxWidth / items.length, h = Cfg.d('barH') + 6;
    double unit(double dx) => (dx / w - .5).clamp(0.0, items.length - 1.0);
    void hold(double dx) {
      final next = unit(dx);
      if (next.round() != (x ?? widget.tab.toDouble()).round()) buzz();
      setState(() => x = next);
    }
    void drop() {
      final to = x?.round();
      setState(() => x = null);
      if (to != null) widget.onTab(to);
    }
    final held = x != null, pos = x ?? widget.tab.toDouble();
    return GestureDetector(behavior: HitTestBehavior.opaque,
      onTapUp: (e) { buzz(); widget.onTab(unit(e.localPosition.dx).round()); },
      onHorizontalDragStart: (e) => hold(e.localPosition.dx),
      onHorizontalDragUpdate: (e) => hold(e.localPosition.dx),
      onHorizontalDragEnd: (_) => drop(),
      onHorizontalDragCancel: drop,
      child: SizedBox(height: h, child: Stack(clipBehavior: Clip.none, children: [
        AnimatedPositioned(duration: Duration(milliseconds: held ? 60 : 450), curve: held ? Curves.linear : Curves.easeOutBack,
          left: pos * w, width: w, top: 0, bottom: 0,
          child: AnimatedScale(scale: held ? 1.18 : 1, duration: const Duration(milliseconds: 200),
            child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(40),
              color: Colors.white.withOpacity(held ? .1 : .16),
              border: Border.all(color: Colors.white.withOpacity(held ? .45 : .08)))))),
        Row(children: [
          for (int i = 0; i < items.length; i++) Expanded(child: Semantics(button: true, label: items[i].$2,
            child: AnimatedScale(scale: held && pos.round() == i ? 1.15 : 1, duration: const Duration(milliseconds: 150),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(items[i].$1, size: 26, color: pos.round() == i ? red : Colors.white),
                Text(items[i].$2, maxLines: 1, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                    color: pos.round() == i ? red : Colors.white)),
              ])))),
        ]),
      ])));
  }));
}
