import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../theme/typography.dart';

/// The Lovinity logo (docs/brand.md). Its colours are the brand's, not the
/// theme's; light themes get the bronze cut.
class LovMark extends StatelessWidget {
  /// The L, the infinity loop and the spark.
  const LovMark({super.key, this.size = 48}) : _asset = 'mark';

  /// With the couple in dua, the crescent and the heart. Needs 120 or more.
  const LovMark.emblem({super.key, this.size = 220}) : _asset = 'emblem';

  final double size;
  final String _asset;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/branding/$_asset${context.lov.isDark ? '' : '_light'}.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

/// The name, set as the logo sets it: wide capitals.
class LovWordmark extends StatelessWidget {
  const LovWordmark({super.key, this.size = 24, this.color});
  final double size;
  final Color? color;

  static TextStyle style(double size, Color color) => TextStyle(
    fontFamily: LovTypography.display,
    fontSize: size,
    height: 1,
    fontWeight: FontWeight.w500,
    letterSpacing: size * .2,
    color: color,
  );

  @override
  Widget build(BuildContext context) => Padding(
    // Letter spacing also trails the last letter; keep the word centred.
    padding: EdgeInsets.only(left: size * .2),
    child: Text(
      'LOVINITY',
      semanticsLabel: 'Lovinity',
      style: style(size, color ?? context.lov.text),
    ),
  );
}

/// Full-page loading: two lights, his and hers, following the logo's loop.
class LovLoader extends StatefulWidget {
  const LovLoader({super.key, this.size = 56});
  final double size;

  @override
  State<LovLoader> createState() => _LovLoaderState();
}

class _LovLoaderState extends State<LovLoader>
    with SingleTickerProviderStateMixin {
  late final _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.allowLoops ? _t.repeat() : _t.stop();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      label: 'Loading',
      child: CustomPaint(
        size: Size(widget.size, widget.size * .5),
        painter: _LoopPainter(_t, context.lov),
      ),
    ),
  );
}

class _LoopPainter extends CustomPainter {
  _LoopPainter(this.t, this.p) : super(repaint: t);
  final Animation<double> t;
  final LovPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * .065;
    final a = (size.width - w) / 2;
    // Bernoulli's lemniscate, stretched to the logo's fuller loops.
    Offset at(double u) {
      final s = math.sin(u), c = math.cos(u), d = 1 + s * s;
      return size.center(Offset.zero) +
          Offset(a * c / d, a * 1.25 * s * c / d);
    }

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i <= 72; i++) {
      final o = at(i * math.pi / 36);
      path.lineTo(o.dx, o.dy);
    }
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, pen..color = p.accent.withValues(alpha: .16));
    for (final (phase, color) in [(0.0, p.accent), (math.pi, p.partner)]) {
      final head = t.value * 2 * math.pi + phase;
      for (var i = 0; i < 14; i++) {
        canvas.drawLine(
          at(head - (i + 1) * .09),
          at(head - i * .09),
          pen..color = color.withValues(alpha: 1 - i / 14),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LoopPainter old) => old.p != p;
}
