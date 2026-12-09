import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../cosmos/cosmos_data.dart';
import '../cosmos/cosmos_render.dart';
import '../design/figures.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import '../ui/space.dart';
import 'uni_state.dart';
import 'world_page.dart';

/// S-04 (quick, every visit, 900 ms) and S-06 (cinematic, first visit,
/// 3200 ms). Any tap skips. The surface art is decoded during the flight,
/// so the world appears instantly afterwards.
class WorldLanding extends StatefulWidget {
  final UniWorld world;
  const WorldLanding({super.key, required this.world});
  @override
  State<WorldLanding> createState() => _WorldLandingState();
}

class _WorldLandingState extends State<WorldLanding> with SingleTickerProviderStateMixin {
  late final bool first = !Uni.stamped(widget.world.id);
  late final AnimationController c = AnimationController(vsync: this, duration: first ? SxMotion.descent : const Duration(milliseconds: 900));
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    CosmoTex.prewarm([Cosmos.body(widget.world.bodyId)]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Art.precacheWorld(context, widget.world.id);
      if (!Space.animate.value) {
        _done();
      } else {
        c.forward().whenComplete(_done);
      }
    });
    HapticFeedback.lightImpact();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _done() {
    if (_gone || !mounted) return;
    _gone = true;
    if (first) Uni.stamp(widget.world.id);
    Uni.visit(widget.world.id);
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => WorldPage(world: widget.world, arrive: first),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.world;
    final glow = Color(w.glow);
    final firstIdea = w.camps.length > 1 ? w.camps[1].title : w.fa;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: SxColor.space0,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _done,
          child: AnimatedBuilder(
            animation: c,
            builder: (context, _) {
              final p = c.value;
              return Stack(fit: StackFit.expand, children: [
                RepaintBoundary(child: CustomPaint(painter: _LandingPainter(Cosmos.body(w.bodyId), p, first, glow))),
                // final phase: the surface fades in
                if (first && p > 0.68)
                  Opacity(
                    opacity: ((p - 0.68) / 0.32).clamp(0.0, 1.0),
                    child: Image(image: Art.full(context, Art.world(w.id)), fit: BoxFit.cover, gaplessPlayback: true),
                  ),
                if (!first && p > 0.75)
                  Opacity(opacity: ((p - 0.75) / 0.25).clamp(0.0, 1.0), child: Image(image: Art.full(context, Art.world(w.id)), fit: BoxFit.cover, gaplessPlayback: true)),
                SafeArea(
                  child: Stack(children: [
                    // two centred lines
                    Align(
                      alignment: const Alignment(0, -0.2),
                      child: Opacity(
                        opacity: (p < 0.1 ? p / 0.1 : (p > 0.85 ? (1 - p) / 0.15 : 1.0)).clamp(0.0, 1.0),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(first ? 'ورود به ${w.bodyFa}' : 'فرود روی ${w.bodyFa}', style: SxText.display.copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 12)])),
                          const SizedBox(height: 4),
                          Text('· ${w.fa}', style: SxText.title.copyWith(color: glow, shadows: const [Shadow(color: Colors.black, blurRadius: 12)])),
                        ]),
                      ),
                    ),
                    // fuel / atmosphere gauge
                    PositionedDirectional(
                      end: 18,
                      top: MediaQuery.sizeOf(context).height * 0.30,
                      child: first
                          ? FuelGauge(min(1.0, p * 1.35), 'جو ${faNum((min(1.0, p * 1.35) * 100).round())}٪', vertical: true, thickness: 14)
                          : FuelGauge(Uni.fuel, 'سوخت امروز ${faNum((Uni.fuel * 100).round())}٪', vertical: true, thickness: 14),
                    ),
                    if (first)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 54,
                        child: Opacity(
                          opacity: ((p - 0.15) / 0.15).clamp(0.0, 1.0),
                          child: Align(alignment: AlignmentDirectional.centerStart, child: CompanionBubble(name: Uni.roverName, text: 'امروز: $firstIdea', pose: TazPose.point)),
                        ),
                      ),
                    Positioned(left: 0, right: 0, bottom: 14, child: Center(child: Text('برای رد شدن بزن', style: SxText.caption))),
                  ]),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _LandingPainter extends CustomPainter {
  final Body body;
  final double p;
  final bool first;
  final Color glow;
  _LandingPainter(this.body, this.p, this.first, this.glow);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), const [SxColor.space0, SxColor.space1]));
    final c = size.center(Offset.zero);
    if (!first) {
      // S-04: radial star tunnel on top, the planet grows in the lower half
      WarpPainter(0.15 + p * 0.55, tint: glow).paint(canvas, size);
      final s = 0.6 + 0.8 * Curves.easeInCubic.transform(p);
      CosmoPaint.body(canvas, body, Offset(w / 2, h * 0.78), min(w, h) * 0.42 * s, p * 4, detail: false);
      return;
    }
    // S-06: 0-0.25 the ring ship in front of the planet, 0.25-0.69 clouds
    // and a light shake, 0.69-1 fade to the surface (image above).
    final shake = (p > 0.25 && p < 0.69) ? sin(p * 140) * 2.2 : 0.0;
    canvas.save();
    canvas.translate(shake, shake * 0.6);
    final grow = 0.75 + 1.6 * Curves.easeInCubic.transform(p);
    CosmoPaint.body(canvas, body, Offset(w / 2, h * 0.62), min(w, h) * 0.45 * grow, p * 3, detail: false);
    if (p < 0.4) _ringShip(canvas, Offset(w / 2, h * 0.36 - p * h * 0.4), min(w, h) * (0.32 + p * 0.5), (1 - p / 0.4).clamp(0.0, 1.0), p);
    if (p > 0.22 && p < 0.8) {
      final q = (p - 0.22) / 0.58;
      final r = Random(4);
      for (var i = 0; i < 18; i++) {
        final a = r.nextDouble() * 2 * pi;
        final d = (0.1 + q * 1.4 + r.nextDouble() * 0.3) * max(w, h) * 0.6;
        final o = c + Offset(cos(a), sin(a)) * d;
        final rr = (60 + r.nextDouble() * 120) * (0.6 + q);
        canvas.drawCircle(o, rr, Paint()..shader = ui.Gradient.radial(o, rr, [Colors.white.withAlpha((110 * sin(q * pi)).round()), Colors.white.withAlpha(0)]));
      }
      canvas.drawRect(Offset.zero & size, Paint()..color = glow.withAlpha((40 * sin(q * pi)).round()));
    }
    canvas.restore();
  }

  /// «Endurix» – a ring of 12 modules with a soft glow.
  void _ringShip(Canvas canvas, Offset c, double r, double a, double t) {
    final rot = t * 2.4;
    final mod = Paint()..color = Color.fromARGB((235 * a).round(), 210, 214, 222);
    final dark = Paint()..color = Color.fromARGB((235 * a).round(), 70, 74, 84);
    canvas.drawOval(Rect.fromCenter(center: c, width: r * 2, height: r * 0.5), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Color.fromARGB((120 * a).round(), 255, 220, 160));
    for (var i = 0; i < 12; i++) {
      final ang = rot + i * pi / 6;
      final o = c + Offset(cos(ang) * r, sin(ang) * r * 0.25);
      final front = sin(ang) > 0;
      final sz = r * (front ? 0.14 : 0.1);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: sz, height: sz * 0.55), Radius.circular(sz * 0.12)), front ? mod : dark);
    }
    canvas.drawCircle(c, r * 0.06, mod);
  }

  @override
  bool shouldRepaint(covariant _LandingPainter o) => o.p != p;
}
