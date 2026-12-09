import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../design/glass.dart';
import '../ui/space.dart';
import 'uni_state.dart';

// =====================================================================
//  WorldFx – the «live layer» (ت-۴ layer 2) painted over the clean art.
//  The 67 fx keys of the 19 worlds are grouped into 12 cheap renderers.
//  Every particle position is a pure function of time (no lists to
//  update), the layer runs at 30 fps, stops when «حرکت کم» is on and
//  halves its particles on slow devices.
// =====================================================================

enum FxKind { stars, meteors, snow, dust, motes, embers, lightning, aurora, rain, pulse, shimmer, footprints }

const _map = <String, FxKind>{
  'stars': FxKind.stars, 'twinkle': FxKind.stars, 'constellation': FxKind.stars, 'trails': FxKind.stars,
  'meteors': FxKind.meteors, 'comet': FxKind.meteors, 'satellites': FxKind.meteors, 'ships': FxKind.meteors,
  'snow': FxKind.snow, 'ice': FxKind.snow, 'diamond': FxKind.snow,
  'dust': FxKind.dust, 'dunes': FxKind.dust, 'wind': FxKind.dust, 'smoke': FxKind.dust, 'fog': FxKind.dust, 'tornado': FxKind.dust,
  'fireflies': FxKind.motes, 'lanterns': FxKind.motes, 'bubbles': FxKind.motes, 'pages': FxKind.motes, 'cards': FxKind.motes, 'capsules': FxKind.motes, 'trophies': FxKind.motes, 'fireworks': FxKind.motes,
  'lava': FxKind.embers, 'heat': FxKind.embers, 'flare': FxKind.embers, 'geyser': FxKind.embers, 'jets': FxKind.embers,
  'lightning': FxKind.lightning, 'storm': FxKind.lightning,
  'aurora': FxKind.aurora,
  'rain': FxKind.rain,
  'pulse': FxKind.pulse, 'halo': FxKind.pulse, 'rings': FxKind.pulse, 'glow': FxKind.pulse,
  'waves': FxKind.shimmer, 'lakes': FxKind.shimmer, 'whale': FxKind.shimmer,
  'footprints': FxKind.footprints,
};

Set<FxKind> fxOf(UniWorld w, {Set<String> pins = const {}}) {
  final s = <FxKind>{};
  for (final x in w.wonders) {
    final k = _map[x.fx];
    if (k != null) s.add(k);
  }
  for (final p in pins) {
    final k = _map[p];
    if (k != null) s.add(k);
  }
  return s;
}

class WorldFxLayer extends StatefulWidget {
  final UniWorld world;
  final bool tide;
  const WorldFxLayer({super.key, required this.world, this.tide = false});
  @override
  State<WorldFxLayer> createState() => _WorldFxLayerState();
}

class _WorldFxLayerState extends State<WorldFxLayer> with SingleTickerProviderStateMixin {
  late final Ticker _tk = createTicker(_tick);
  final ValueNotifier<double> _t = ValueNotifier<double>(0);
  final _clock = Stopwatch();
  int _last = 0;
  late Set<FxKind> _kinds;

  @override
  void initState() {
    super.initState();
    _kinds = fxOf(widget.world, pins: Uni.pins);
    Space.animate.addListener(_sync);
    _sync();
  }

  void _sync() {
    if (Space.animate.value) {
      _clock.start();
      if (!_tk.isActive) _tk.start();
    } else {
      _clock.stop();
      if (_tk.isActive) _tk.stop();
    }
  }

  void _tick(Duration _) {
    final ms = _clock.elapsedMilliseconds;
    if (ms - _last < 33) return; // ~30 fps is plenty for ambient motion
    _last = ms;
    _t.value = ms / 1000.0;
  }

  @override
  void dispose() {
    Space.animate.removeListener(_sync);
    _tk.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _FxPainter(_kinds, Color(widget.world.glow), widget.world.horizonF, widget.tide, SxPerf.lowEnd ? 0.5 : 1.0, _t),
            size: Size.infinite,
          ),
        ),
      );
}

class _FxPainter extends CustomPainter {
  final Set<FxKind> k;
  final Color glow;
  final double horizon, density;
  final bool tide;
  final ValueNotifier<double> clock;
  _FxPainter(this.k, this.glow, this.horizon, this.tide, this.density, this.clock) : super(repaint: clock);

  static double _h(int i, int s) {
    final x = sin(i * 127.1 + s * 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  int _n(int base) => max(4, (base * density).round());

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final w = size.width, h = size.height;
    final hy = h * horizon;
    final p = Paint();

    if (k.contains(FxKind.aurora)) {
      for (var b = 0; b < 3; b++) {
        final path = Path()..moveTo(0, h * 0.06);
        for (var x = 0.0; x <= w; x += w / 24) {
          path.lineTo(x, h * (0.06 + 0.05 * b) + sin(x / w * 5 + t * 0.35 + b) * h * 0.025);
        }
        path
          ..lineTo(w, h * (0.2 + 0.04 * b))
          ..lineTo(0, h * (0.2 + 0.04 * b))
          ..close();
        final c = [const Color(0xFF6CFFB8), const Color(0xFF7FA6FF), const Color(0xFFC08CFF)][b];
        p.shader = ui.Gradient.linear(Offset(0, h * 0.04), Offset(0, h * 0.24), [c.withAlpha(0), c.withAlpha(46 - b * 8), c.withAlpha(0)], const [0, 0.45, 1]);
        canvas.drawPath(path, p);
      }
      p.shader = null;
    }

    if (k.contains(FxKind.stars)) {
      final n = _n(46);
      for (var i = 0; i < n; i++) {
        final x = _h(i, 1) * w, y = _h(i, 2) * hy * 0.92;
        final tw = 0.5 + 0.5 * sin(t * (1.2 + _h(i, 3) * 2.4) + i);
        p.color = Colors.white.withAlpha((40 + 170 * tw * _h(i, 4)).round());
        canvas.drawCircle(Offset(x, y), 0.6 + 1.1 * _h(i, 5), p);
      }
    }

    if (k.contains(FxKind.meteors)) {
      for (var m = 0; m < 2; m++) {
        final period = 7.0 + m * 4.3;
        final ph = ((t + m * 2.9) % period) / period;
        if (ph < 0.12) {
          final idx = ((t + m * 2.9) / period).floor();
          final q = ph / 0.12;
          final s = Offset(w * (0.25 + _h(idx, 7 + m) * 0.7), h * (0.03 + _h(idx, 9 + m) * 0.22));
          const dir = Offset(-0.83, 0.55);
          final len = w * 0.34;
          final head = s + dir * len * q;
          final tail = head - dir * len * 0.4;
          final fade = q < 0.75 ? 1.0 : (1 - q) / 0.25;
          canvas.drawLine(tail, head, Paint()
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.linear(tail, head, [Colors.white.withAlpha(0), Colors.white.withAlpha((230 * fade).round())]));
        }
      }
    }

    if (k.contains(FxKind.lightning)) {
      final ph = t % 9.0;
      if (ph < 0.32) {
        final idx = (t / 9.0).floor();
        final a = (ph < 0.08 || (ph > 0.16 && ph < 0.24)) ? 1.0 : 0.25;
        canvas.drawRect(Offset.zero & Size(w, hy * 1.1), Paint()..color = const Color(0xFFB9A8FF).withAlpha((38 * a).round()));
        final x0 = w * (0.15 + _h(idx, 11) * 0.7);
        final bolt = Path()..moveTo(x0, hy * 0.25);
        var x = x0, y = hy * 0.25;
        for (var s = 0; s < 7; s++) {
          x += (_h(idx * 7 + s, 12) - 0.5) * w * 0.08;
          y += hy * 0.1;
          bolt.lineTo(x, y);
        }
        canvas.drawPath(bolt, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = Colors.white.withAlpha((230 * a).round()));
        canvas.drawPath(bolt, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = const Color(0xFFB9A8FF).withAlpha((90 * a).round())
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      }
    }

    if (k.contains(FxKind.pulse)) {
      final q = (t % 4.0) / 4.0;
      final c = Offset(w * 0.5, hy);
      canvas.drawOval(Rect.fromCenter(center: c, width: w * 1.1 * q, height: w * 0.28 * q), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = glow.withAlpha((120 * (1 - q)).round()));
    }

    if (k.contains(FxKind.shimmer) || tide) {
      final n = _n(26);
      for (var i = 0; i < n; i++) {
        final y = hy + (h - hy) * 0.35 * _h(i, 21);
        final x = (_h(i, 22) * w + t * 12 * (0.4 + _h(i, 23))) % (w + 40) - 20;
        final a = 0.5 + 0.5 * sin(t * 2 + i);
        canvas.drawLine(Offset(x, y), Offset(x + 10 + 18 * _h(i, 24), y), Paint()
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withAlpha((60 * a).round()));
      }
      if (tide) {
        // «tide» event: a glowing wave front creeping toward the camps
        final q = (t % 12.0) / 12.0;
        final y = hy + (h - hy) * 0.08 + (h - hy) * 0.22 * q;
        final path = Path()..moveTo(0, y);
        for (var x = 0.0; x <= w; x += w / 30) {
          path.lineTo(x, y + sin(x / w * 12 + t * 2.4) * 5);
        }
        canvas.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF9FE8FF).withAlpha(170)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
      }
    }

    if (k.contains(FxKind.snow)) {
      final n = _n(60);
      for (var i = 0; i < n; i++) {
        final sp = 18 + 30 * _h(i, 31);
        final y = (_h(i, 32) * h + t * sp) % h;
        final x = _h(i, 33) * w + sin(t * 0.8 + i) * 10;
        p.color = Colors.white.withAlpha((90 + 120 * _h(i, 34)).round());
        canvas.drawCircle(Offset(x, y), 0.8 + 1.6 * _h(i, 35), p);
      }
    }

    if (k.contains(FxKind.rain)) {
      final n = _n(70);
      final rp = Paint()
        ..strokeWidth = 1
        ..color = const Color(0x66CFE6FF);
      for (var i = 0; i < n; i++) {
        final y = (_h(i, 41) * h + t * 420) % h;
        final x = (_h(i, 42) * w + y * 0.18) % w;
        canvas.drawLine(Offset(x, y), Offset(x - 3, y + 14), rp);
      }
    }

    if (k.contains(FxKind.dust)) {
      final n = _n(34);
      for (var i = 0; i < n; i++) {
        final y = hy * 0.85 + (h - hy * 0.85) * _h(i, 51);
        final x = (_h(i, 52) * w + t * (14 + 30 * _h(i, 53))) % (w + 20) - 10;
        p.color = const Color(0xFFFFD9A8).withAlpha((24 + 60 * _h(i, 54)).round());
        canvas.drawCircle(Offset(x, y), 0.8 + 2.4 * _h(i, 55), p);
      }
    }

    if (k.contains(FxKind.motes)) {
      final n = _n(26);
      for (var i = 0; i < n; i++) {
        final sp = 8 + 16 * _h(i, 61);
        final y = h - ((_h(i, 62) * h + t * sp) % (h - hy * 0.6));
        final x = _h(i, 63) * w + sin(t * 0.6 + i * 1.7) * 14;
        final a = 0.5 + 0.5 * sin(t * 1.5 + i);
        final c = Offset(x, y);
        final r = 1.4 + 2.2 * _h(i, 64);
        canvas.drawCircle(c, r * 3, Paint()..color = glow.withAlpha((28 * a).round()));
        canvas.drawCircle(c, r, Paint()..color = Color.lerp(glow, Colors.white, 0.5)!.withAlpha((180 * a).round()));
      }
    }

    if (k.contains(FxKind.embers)) {
      final n = _n(30);
      for (var i = 0; i < n; i++) {
        final sp = 22 + 40 * _h(i, 71);
        final y = h - ((_h(i, 72) * h * 0.7 + t * sp) % (h * 0.75));
        final x = _h(i, 73) * w + sin(t + i) * 8;
        final life = 1 - ((h - y) / (h * 0.75));
        p.color = Color.lerp(const Color(0xFFFFE08A), const Color(0xFFFF5A1F), 1 - life)!.withAlpha((210 * life).round().clamp(0, 255).toInt());
        canvas.drawCircle(Offset(x, y), 0.9 + 1.4 * _h(i, 74), p);
      }
    }

    if (k.contains(FxKind.footprints)) {
      final q = (t % 6.0) / 6.0;
      canvas.drawCircle(Offset(w * 0.5, hy + (h - hy) * (0.15 + 0.6 * q)), 3, Paint()..color = glow.withAlpha((140 * (1 - q)).round()));
    }
  }

  @override
  bool shouldRepaint(covariant _FxPainter o) => o.k != k || o.glow != glow || o.tide != tide;
}

/// C11 · glowing footprint trail between the camps (pulse 2 s).
class FootprintTrail extends StatefulWidget {
  final List<Offset> points;
  final int current;
  final Color glow;
  const FootprintTrail({super.key, required this.points, required this.current, required this.glow});
  @override
  State<FootprintTrail> createState() => _FootprintTrailState();
}

class _FootprintTrailState extends State<FootprintTrail> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2));
  @override
  void initState() {
    super.initState();
    Space.animate.addListener(_sync);
    _sync();
  }

  void _sync() => Space.animate.value ? _c.repeat(reverse: true) : _c.stop();

  @override
  void dispose() {
    Space.animate.removeListener(_sync);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(child: CustomPaint(painter: _TrailPainter(widget.points, widget.current, widget.glow, _c), size: Size.infinite)),
      );
}

class _TrailPainter extends CustomPainter {
  final List<Offset> pts;
  final int current;
  final Color glow;
  final Animation<double> a;
  _TrailPainter(this.pts, this.current, this.glow, this.a) : super(repaint: a);
  @override
  void paint(Canvas canvas, Size size) {
    if (pts.length < 2) return;
    final pulse = 0.55 + 0.45 * a.value;
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i], p1 = pts[i + 1];
      final walked = i < current;
      final d = (p1 - p0).distance;
      final steps = max(3, d ~/ 14);
      final dir = (p1 - p0) / d;
      final nrm = Offset(-dir.dy, dir.dx);
      for (var s = 0; s < steps; s++) {
        final q = s / steps;
        final bend = sin(q * pi) * 18 * (i.isEven ? 1 : -1);
        final c = Offset.lerp(p0, p1, q)! + nrm * bend + nrm * (s.isEven ? 3 : -3);
        final alpha = walked ? (200 * pulse).round() : (90 * pulse).round();
        canvas.drawOval(Rect.fromCenter(center: c, width: 4.2, height: 2.6), Paint()..color = (walked ? SxGold.c : glow).withAlpha(alpha));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrailPainter o) => o.pts != pts || o.current != current || o.glow != glow;
}

class SxGold {
  static const c = Color(0xFFFFC85A);
}
