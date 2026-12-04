import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/lov_kit.dart';

/// First screen for a signed-out visitor: the emblem, what Lovinity is for,
/// and the two ways in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.lov;
    final pad = MediaQuery.paddingOf(context);
    final cream = p.accentInk;
    final rowA = [
      ('Prayer log', p.accent),
      ('Tasbih together', p.accent),
      ('Evening adhkar', cream),
      ('Sealed letters', p.partner),
      ('Daily moments', p.partner),
      ('Shared wall', cream),
    ];
    final rowB = [
      ('Encrypted chat', p.partner),
      ('Verse of the day', p.accent),
      ('Love map', p.partner),
      ('Meal plan', cream),
      ('Cycle care', p.partner),
      ('Duas for two', p.accent),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: p.bg,
        body: Stack(
          children: [
            const Positioned.fill(child: _Sky()),
            Padding(
              padding: EdgeInsets.only(top: pad.top, bottom: pad.bottom),
              child: Column(
                children: [
                  const SizedBox(height: 18),
                  LovRise(
                    delay: const Duration(milliseconds: 100),
                    child: LovBeam(
                      radius: 999,
                      child: LovGlass(
                        borderRadius: BorderRadius.circular(999),
                        blur: 12,
                        color: p.surface.withValues(alpha: .6),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.dark_mode_outlined,
                                size: 14,
                                color: p.accent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Made for Muslim couples',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: p.text2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const LovEmblem(),
                        const SizedBox(height: 22),
                        const _Title(),
                        const SizedBox(height: 14),
                        LovRise(
                          delay: const Duration(seconds: 1),
                          child: Column(
                            children: [
                              Text(
                                'A private space for the two of you to',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 18,
                                  height: 1.45,
                                  color: p.text2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const _Rotator(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  LovRise(
                    delay: const Duration(milliseconds: 1200),
                    child: ExcludeSemantics(
                      child: Column(
                        children: [
                          _Marquee(chips: rowA),
                          const SizedBox(height: 8),
                          _Marquee(chips: rowB, reverse: true),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  LovRise(
                    delay: const Duration(milliseconds: 1350),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      child: Column(
                        children: [
                          LovPrimaryButton(
                            label: 'Create your space',
                            height: 56,
                            onPressed: () => context.push('/auth/sign-up'),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: () => context.push('/auth/sign-in'),
                              child: const Text('I already have an account'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 13,
                                color: p.muted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Messages are end-to-end encrypted',
                                style: TextStyle(fontSize: 12, color: p.muted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Drifting gold, rose and amber light with twinkling stars.
class _Sky extends StatefulWidget {
  const _Sky();

  @override
  State<_Sky> createState() => _SkyState();
}

class _SkyState extends State<_Sky> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 22),
  );
  final _stars = List.generate(26, (i) {
    final r = math.Random(i * 7919);
    return (r.nextDouble(), r.nextDouble() * .62, r.nextDouble());
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    !context.allowLoops ? _c.stop() : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.lov;
    Widget blob(double w, double h, Color c, double o) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.withValues(alpha: o),
      ),
    );
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = Curves.easeInOut.transform(_c.value);
          return Stack(
            children: [
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
                child: Stack(
                  children: [
                    Positioned(
                      left: -120 + 30 * v,
                      top: 120 + 20 * v,
                      child: blob(340, 300, p.accent, .22),
                    ),
                    Positioned(
                      right: -130 + 24 * v,
                      top: 60 - 16 * v,
                      child: blob(300, 300, p.partner, .22),
                    ),
                    Positioned(
                      left: -20 - 20 * v,
                      top: 330 + 10 * v,
                      child: blob(420, 220, const Color(0xFF8A5A2B), .25),
                    ),
                  ],
                ),
              ),
              for (final (x, y, phase) in _stars)
                Align(
                  alignment: Alignment(x * 2 - 1, y * 2 - 1),
                  child: Opacity(
                    opacity:
                        .15 +
                        .75 * (.5 + .5 * math.sin((v * 6 + phase) * math.pi)),
                    child: Container(
                      width: 2,
                      height: 2,
                      decoration: BoxDecoration(
                        color: p.accentInk,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Two rings drawn in — his (gold, a plain heavier band) and hers (rose, a
/// finer band carrying a solitaire diamond, as on the landing page) — with a
/// crescent where they overlap and a point of light orbiting each band.
class LovEmblem extends StatefulWidget {
  const LovEmblem({super.key});

  @override
  State<LovEmblem> createState() => _LovEmblemState();
}

class _LovEmblemState extends State<LovEmblem> with TickerProviderStateMixin {
  late final _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();
  late final _orbit = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    !context.allowLoops ? _orbit.stop() : _orbit.repeat();
  }

  @override
  void dispose() {
    _draw.dispose();
    _orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.lov;
    return SizedBox(
      width: 240,
      height: 160,
      child: AnimatedBuilder(
        animation: Listenable.merge([_draw, _orbit]),
        builder: (_, _) => CustomPaint(
          painter: _EmblemPainter(
            draw: context.reduceMotion ? 1 : lovSpring.transform(_draw.value),
            orbit: _orbit.value,
            p: p,
          ),
        ),
      ),
    );
  }
}

class _EmblemPainter extends CustomPainter {
  _EmblemPainter({required this.draw, required this.orbit, required this.p});
  final double draw;
  final double orbit;
  final LovPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    // Centres sit low enough to leave headroom for the solitaire.
    const a = Offset(95, 88), b = Offset(145, 88);
    const r = 56.0;
    // The overlap, lit like a lens.
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: a, radius: r)));
    canvas.drawCircle(
      b,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            p.accentInk.withValues(alpha: .9 * draw),
            p.accent.withValues(alpha: .45 * draw),
            p.accent.withValues(alpha: .25 * draw),
          ],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCircle(center: b, radius: r)),
    );
    canvas.restore();
    void ring(Offset c, Color from, Color to, double t, double width) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * t.clamp(0, 1),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(colors: [from, to]).createShader(rect),
      );
    }

    ring(a, p.accentInk, p.accent, draw * 1.1, 3);
    ring(b, p.partnerHi, p.partner, draw * 1.1 - .1, 2);
    // Crescent in the lens.
    final moon = Path()
      ..addOval(Rect.fromCircle(center: const Offset(124, 88), radius: 12));
    final bite = Path()
      ..addOval(Rect.fromCircle(center: const Offset(130, 84), radius: 10));
    canvas.drawPath(
      Path.combine(PathOperation.difference, moon, bite),
      Paint()..color = p.bg.withValues(alpha: .85 * draw),
    );
    // A point of light riding each band, with a tail fading out behind it.
    // [dir] is the travel direction: +1 clockwise (his), -1 anticlockwise (hers).
    void light(Offset center, double angle, double dir, Color glow, Color core) {
      Offset at(double a) => center + Offset(math.sin(a) * r, -math.cos(a) * r);
      const steps = 8, tail = .7; // tail length in radians (~40°)
      for (var i = 0; i < steps; i++) {
        canvas.drawLine(
          at(angle - dir * tail * (i + 1) / steps),
          at(angle - dir * tail * i / steps),
          Paint()
            ..color = core.withValues(alpha: draw * (1 - i / steps) * .8)
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
      final head = at(angle);
      canvas.drawCircle(head, 7, Paint()..color = glow.withValues(alpha: .25 * draw));
      canvas.drawCircle(head, 3, Paint()..color = core.withValues(alpha: draw));
    }

    light(a, orbit * 2 * math.pi, 1, p.accent, p.accentInk);
    light(b, math.pi - orbit * 2 * math.pi, -1, p.partner, p.partnerHi);
    // Her band is drawn from the top, so the stone sets as the ring begins.
    _solitaire(canvas, b - const Offset(0, r), (draw * 3).clamp(0, 1));
  }

  /// A round brilliant in side profile, held by four claw prongs, sitting on
  /// the band at [seat]. Proportions follow a real stone (table ~57% of the
  /// girdle, pavilion deeper than crown), stylised slightly taller to read at
  /// this size. Colourless whatever the theme; only the metal is rose.
  void _solitaire(Canvas canvas, Offset seat, double t) {
    if (t <= 0) return;
    const half = 12.0, table = 6.8; // girdle and table half-widths
    final culet = seat + const Offset(0, -3);
    final girdleY = seat.dy - 14.5, tableY = seat.dy - 21;
    final gl = Offset(seat.dx - half, girdleY),
        gr = Offset(seat.dx + half, girdleY);
    final tl = Offset(seat.dx - table, tableY),
        tr = Offset(seat.dx + table, tableY);
    final metal = Paint()
      ..color = p.partnerLo.withValues(alpha: t)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;

    // Soft light around the stone.
    final glowAt = Offset(seat.dx, girdleY);
    canvas.drawCircle(
      glowAt,
      18,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: .28 * t),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: glowAt, radius: 18)),
    );

    // Basket: a gallery rail under the stone, and the back prongs.
    canvas.drawLine(
      Offset(seat.dx - 6, seat.dy - 5),
      Offset(seat.dx + 6, seat.dy - 5),
      metal,
    );
    for (final x in [-3.5, 3.5]) {
      canvas.drawLine(
        seat + Offset(x * .6, 0),
        Offset(seat.dx + x, girdleY - 1.5),
        metal..strokeWidth = 1.1,
      );
    }

    final ice = const Color(0xFFDCEBFF);
    final shade = const Color(0xFF9DB4D3);
    final pavilion = Path()
      ..moveTo(gl.dx, gl.dy)
      ..lineTo(gr.dx, gr.dy)
      ..lineTo(culet.dx, culet.dy)
      ..close();
    canvas.drawPath(
      pavilion,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: t),
            ice.withValues(alpha: t),
            shade.withValues(alpha: t),
          ],
        ).createShader(pavilion.getBounds()),
    );
    final crown = Path()
      ..moveTo(gl.dx, gl.dy)
      ..lineTo(tl.dx, tl.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(gr.dx, gr.dy)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: t),
            ice.withValues(alpha: t),
          ],
        ).createShader(crown.getBounds()),
    );

    // Facets: pavilion mains to the culet, crown kites and stars to the table.
    final facet = Paint()
      ..color = shade.withValues(alpha: .9 * t)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6;
    for (final x in [-half * .5, 0.0, half * .5]) {
      canvas.drawLine(Offset(seat.dx + x, girdleY), culet, facet);
    }
    for (final (from, to) in [
      (tl, Offset(seat.dx - half * .5, girdleY)),
      (tr, Offset(seat.dx + half * .5, girdleY)),
      (Offset(seat.dx, tableY), Offset(seat.dx - half * .5, girdleY)),
      (Offset(seat.dx, tableY), Offset(seat.dx + half * .5, girdleY)),
    ]) {
      canvas.drawLine(from, to, facet);
    }
    canvas.drawLine(gl, gr, facet..strokeWidth = .8); // girdle
    canvas.drawPath(
      Path.combine(PathOperation.union, crown, pavilion),
      Paint()
        ..color = p.partnerLo.withValues(alpha: .55 * t)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7,
    );

    // Front claws: up from the band, over the girdle, ending in a bead.
    for (final side in [-1.0, 1.0]) {
      // Nearly straight, leaning out to meet the girdle, then hooking over.
      final tip = Offset(seat.dx + side * (half - 1.5), girdleY - 2);
      final claw = Path()
        ..moveTo(seat.dx + side * 3, seat.dy)
        ..lineTo(seat.dx + side * (half - .2), girdleY + 1.5)
        ..quadraticBezierTo(
          seat.dx + side * (half + .4),
          girdleY - 1.5,
          tip.dx,
          tip.dy,
        );
      canvas.drawPath(
        claw,
        Paint()
          ..color = p.partner.withValues(alpha: t)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.7,
      );
      canvas.drawCircle(
        tip,
        1.4,
        Paint()..color = p.partnerHi.withValues(alpha: t),
      );
    }

    // A glint crosses the table every few seconds while the rings orbit.
    final glint = math
        .pow(math.max(0.0, math.sin(orbit * 2 * math.pi * 4)), 12)
        .toDouble();
    if (glint > .01) {
      final c = Offset(seat.dx - 3, tableY + 1.5);
      final len = 7 * glint;
      final star = Paint()
        ..color = Colors.white.withValues(alpha: glint * t)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.1;
      canvas.drawLine(c - Offset(len, 0), c + Offset(len, 0), star);
      canvas.drawLine(c - Offset(0, len), c + Offset(0, len), star);
      canvas.drawCircle(
        c,
        1.6 * glint,
        Paint()..color = Colors.white.withValues(alpha: t),
      );
    }
  }

  @override
  bool shouldRepaint(_EmblemPainter old) =>
      old.draw != draw || old.orbit != orbit || old.p != p;
}

/// The wordmark, letter by letter, rising out of a blur.
class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    final p = context.lov;
    final style = LovWordmark.style(38, p.text).copyWith(
      shadows: [Shadow(color: p.accent.withValues(alpha: .35), blurRadius: 30)],
    );
    return Semantics(
      header: true,
      label: 'Lovinity',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 38 * .2), // balances the last letter's spacing
          for (final (i, ch) in 'LOVINITY'.characters.indexed)
            LovRise(
              delay: Duration(milliseconds: 300 + 70 * i),
              offset: const Offset(0, 18),
              child: Text(ch, style: style),
            ),
        ],
      ),
    );
  }
}

/// Cycles through what the space is for, one phrase every three seconds.
class _Rotator extends StatefulWidget {
  const _Rotator();

  @override
  State<_Rotator> createState() => _RotatorState();
}

class _RotatorState extends State<_Rotator> {
  static const _phrases = [
    'pray together',
    'write sealed letters',
    'share daily moments',
    'count tasbih as one',
  ];
  int _i = 0;
  Timer? _t;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _t?.cancel();
    if (context.allowLoops) {
      _t = Timer.periodic(const Duration(seconds: 3), (_) {
        if (mounted) setState(() => _i = (_i + 1) % _phrases.length);
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 600),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, .5),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: lovSpring)),
            child: child,
          ),
        ),
        child: LovShineText(
          _phrases[_i],
          key: ValueKey(_i),
          style: lovDisplay(context, size: 22),
        ),
      ),
    );
  }
}

/// A row of feature chips gliding sideways, faded at both edges.
class _Marquee extends StatefulWidget {
  const _Marquee({required this.chips, this.reverse = false});
  final List<(String, Color)> chips;
  final bool reverse;

  @override
  State<_Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<_Marquee>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 38),
  );
  final _key = GlobalKey();
  double _w = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    !context.allowLoops ? _c.stop() : _c.repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && mounted) setState(() => _w = box.size.width + 8);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.lov;
    Widget row({Key? key}) => Row(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (t, c)) in widget.chips.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: p.hi.withValues(alpha: .045),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: p.hi.withValues(alpha: .08)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: c, blurRadius: 10)],
                  ),
                ),
                const SizedBox(width: 7),
                Text(t, style: TextStyle(fontSize: 13, color: p.text2)),
              ],
            ),
          ),
        ],
      ],
    );
    return SizedBox(
      height: 34,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => const LinearGradient(
          colors: [
            Colors.transparent,
            Colors.black,
            Colors.black,
            Colors.transparent,
          ],
          stops: [0, .14, .86, 1],
        ).createShader(r),
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            maxWidth: double.infinity,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, child) {
                final t = widget.reverse ? 1 - _c.value : _c.value;
                return Transform.translate(
                  offset: Offset(-_w * t, 0),
                  child: child,
                );
              },
              child: Row(
                children: [
                  row(key: _key),
                  const SizedBox(width: 8),
                  row(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
