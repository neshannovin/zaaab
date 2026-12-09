import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'glass.dart';
import 'tokens.dart';

// =====================================================================
//  Figures drawn in code (no sprite files needed, crisp at any size):
//   • TazRobot   – slim brushed-metal monolith robot with an amber light
//                  bar (4 poses: stand / point / happy / think)
//   • Astronaut  – white suit with 8 accent colours, gold visor with the
//                  user's avatar emoji reflected on it
//   • CampDome   – glass lesson dome sitting on the world surface
//  Each painter is cached by its own RepaintBoundary and repaints only
//  when its inputs change.
// =====================================================================

const kSuitColors = <Color>[
  Color(0xFFFF8A3D), Color(0xFF4FA3FF), Color(0xFF7DFFB0), Color(0xFFFF5D8F),
  Color(0xFFFFC85A), Color(0xFFB28CFF), Color(0xFF3ED6E0), Color(0xFFE8E8F0),
];

enum TazPose { stand, point, happy, think }

class TazRobot extends StatelessWidget {
  final double height;
  final TazPose pose;
  const TazRobot({super.key, this.height = 64, this.pose = TazPose.stand});
  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox(width: height * 0.46, height: height, child: CustomPaint(painter: _TazPainter(pose))),
      );
}

class _TazPainter extends CustomPainter {
  final TazPose pose;
  _TazPainter(this.pose);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.save();
    if (pose == TazPose.think) {
      canvas.translate(w / 2, h);
      canvas.rotate(-0.08);
      canvas.translate(-w / 2, -h);
    }
    // shadow
    canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, h * 0.985), width: w * 1.3, height: h * 0.06), Paint()..color = const Color(0x66000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    // four hinged slabs
    final segH = h * 0.94 / 4;
    final metal = Paint()
      ..shader = ui.Gradient.linear(Offset(0, 0), Offset(w, 0), const [Color(0xFF5E6168), Color(0xFFC9CCD3), Color(0xFF8A8E96), Color(0xFF45474D)], const [0, 0.35, 0.7, 1]);
    for (var i = 0; i < 4; i++) {
      final lift = pose == TazPose.happy && i.isOdd ? -h * 0.02 : 0.0;
      final splay = pose == TazPose.point && i == 3 ? w * 0.18 : 0.0;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08 + (i == 3 ? splay : 0), i * segH + lift, w * 0.84, segH - 1.2), Radius.circular(w * 0.06));
      canvas.drawRRect(r, metal);
      canvas.drawRRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x55000000));
      // brushed lines
      final lp = Paint()
        ..color = const Color(0x14FFFFFF)
        ..strokeWidth = 0.6;
      for (var k = 1; k < 5; k++) {
        final y = r.top + r.height * k / 5;
        canvas.drawLine(Offset(r.left + 2, y), Offset(r.right - 2, y), lp);
      }
    }
    // amber light bar (the «face»)
    final bar = Rect.fromLTWH(w * 0.22, segH * 0.32, w * 0.56, segH * 0.16);
    final amber = pose == TazPose.happy ? const Color(0xFFFFD27A) : const Color(0xFFFFA62B);
    canvas.drawRRect(RRect.fromRectAndRadius(bar.inflate(3), const Radius.circular(4)), Paint()..color = amber.withAlpha(90)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(2)), Paint()..color = amber);
    // small status leds
    canvas.drawCircle(Offset(w * 0.3, segH * 1.25), w * 0.035, Paint()..color = const Color(0xFF7DFFB0));
    canvas.drawCircle(Offset(w * 0.42, segH * 1.25), w * 0.035, Paint()..color = amber.withAlpha(200));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TazPainter o) => o.pose != pose;
}

/// C33 · TAZ with a glass speech bubble.
class CompanionBubble extends StatelessWidget {
  final String name, text;
  final TazPose pose;
  final VoidCallback? onTap;
  final double robot;
  const CompanionBubble({super.key, required this.name, required this.text, this.pose = TazPose.stand, this.onTap, this.robot = 58});
  @override
  Widget build(BuildContext context) => SxTap(
        onTap: onTap,
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          TazRobot(height: robot, pose: pose),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 210),
            child: Glass(
              radius: 16,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(name, style: SxText.caption.copyWith(color: const Color(0xFFFFA62B), fontWeight: FontWeight.w700)),
                Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(height: 1.45)),
              ]),
            ),
          ),
        ]),
      );
}

class Astronaut extends StatelessWidget {
  final double height;
  final int suit;
  final String avatar;
  final bool waving;
  const Astronaut({super.key, this.height = 56, this.suit = 0, this.avatar = '🦊', this.waving = false});
  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox(width: height * 0.62, height: height, child: CustomPaint(painter: _AstroPainter(kSuitColors[suit.clamp(0, 7)], avatar, waving))),
      );
}

class _AstroPainter extends CustomPainter {
  final Color accent;
  final String avatar;
  final bool waving;
  _AstroPainter(this.accent, this.avatar, this.waving);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final suit = Paint()..shader = ui.Gradient.linear(Offset(0, h * 0.3), Offset(w, h * 0.8), const [Color(0xFFFFFFFF), Color(0xFFC9CDD8), Color(0xFF8C92A3)], const [0, 0.55, 1]);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(0.8, w * 0.025)
      ..color = const Color(0x55000000);
    // shadow
    canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, h * 0.98), width: w * 0.9, height: h * 0.07), Paint()..color = const Color(0x66000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    // backpack
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.14, h * 0.36, w * 0.72, h * 0.3), Radius.circular(w * 0.12)), Paint()..color = const Color(0xFF9AA0AE));
    // legs
    for (final x in [0.3, 0.56]) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(w * x, h * 0.66, w * 0.17, h * 0.3), Radius.circular(w * 0.08));
      canvas.drawRRect(r, suit);
      canvas.drawRRect(r, line);
      canvas.drawRect(Rect.fromLTWH(w * x, h * 0.84, w * 0.17, h * 0.03), Paint()..color = accent);
    }
    // torso
    final torso = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.38, w * 0.56, h * 0.34), Radius.circular(w * 0.18));
    canvas.drawRRect(torso, suit);
    canvas.drawRRect(torso, line);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.36, h * 0.47, w * 0.28, h * 0.1), Radius.circular(w * 0.04)), Paint()..color = const Color(0xFF3A3F4C));
    canvas.drawCircle(Offset(w * 0.42, h * 0.52), w * 0.03, Paint()..color = accent);
    canvas.drawCircle(Offset(w * 0.55, h * 0.52), w * 0.03, Paint()..color = const Color(0xFF7DFFB0));
    canvas.drawRect(Rect.fromLTWH(w * 0.22, h * 0.62, w * 0.56, h * 0.035), Paint()..color = accent);
    // arms
    final la = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.04, h * 0.42, w * 0.18, h * 0.26), Radius.circular(w * 0.09));
    canvas.drawRRect(la, suit);
    canvas.drawRRect(la, line);
    canvas.save();
    if (waving) {
      canvas.translate(w * 0.86, h * 0.44);
      canvas.rotate(-2.4);
      canvas.translate(-w * 0.86, -h * 0.44);
    }
    final ra = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.78, h * 0.42, w * 0.18, h * 0.26), Radius.circular(w * 0.09));
    canvas.drawRRect(ra, suit);
    canvas.drawRRect(ra, line);
    canvas.restore();
    // helmet
    final hc = Offset(w / 2, h * 0.24);
    final hr = w * 0.36;
    canvas.drawCircle(hc, hr, suit);
    canvas.drawCircle(hc, hr, line);
    final visor = Rect.fromCenter(center: hc + Offset(0, hr * 0.06), width: hr * 1.5, height: hr * 1.18);
    canvas.drawOval(
        visor,
        Paint()
          ..shader = ui.Gradient.linear(visor.topLeft, visor.bottomRight, const [Color(0xFFFFE9A8), Color(0xFFE0A63A), Color(0xFF6B4410)], const [0, 0.45, 1]));
    // avatar reflected in the visor
    final tp = TextPainter(text: TextSpan(text: avatar, style: TextStyle(fontSize: hr * 0.9)), textDirection: TextDirection.ltr)..layout();
    canvas.saveLayer(visor, Paint()..color = const Color(0xDDFFFFFF));
    canvas.clipPath(Path()..addOval(visor));
    tp.paint(canvas, visor.center - Offset(tp.width / 2, tp.height / 2));
    canvas.restore();
    canvas.drawArc(visor.deflate(hr * 0.12), -2.6, 0.9, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, w * 0.04)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xBBFFFFFF));
  }

  @override
  bool shouldRepaint(covariant _AstroPainter o) => o.accent != accent || o.avatar != avatar || o.waving != waving;
}

/// C09 · glass lesson dome with a two-line label.
class CampDome extends StatelessWidget {
  final String emoji, line1, line2;
  final double scale;
  final Color glow;
  final bool current, done, floating;
  final VoidCallback? onTap;
  const CampDome({super.key, required this.emoji, required this.line1, required this.line2, required this.glow, this.scale = 1, this.current = false, this.done = false, this.floating = false, this.onTap});
  @override
  Widget build(BuildContext context) {
    final d = 74.0 * scale;
    return Semantics(
      button: true,
      label: '$line1 $line2',
      child: SxTap(
        onTap: onTap,
        haptic: true,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: d * 1.25,
            height: d * 0.86,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _DomePainter(glow, current, done, floating),
                child: Align(alignment: const Alignment(0, 0.05), child: Text(emoji, style: TextStyle(fontSize: 22 * scale))),
              ),
            ),
          ),
          SizedBox(height: 2 * scale),
          Container(
            constraints: BoxConstraints(maxWidth: 118 * max(0.8, scale)),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xA60A0C1C),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: current ? Colors.white : glow.withAlpha(80), width: current ? 1.5 : 1),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (line1.isNotEmpty) Text(line1, maxLines: 1, style: SxText.micro.copyWith(color: glow, fontSize: 9.5 * max(0.85, scale))),
              Text(line2, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(fontSize: 11 * max(0.85, scale), fontWeight: FontWeight.w700, height: 1.25)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _DomePainter extends CustomPainter {
  final Color glow;
  final bool current, done, floating;
  _DomePainter(this.glow, this.current, this.done, this.floating);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final base = Offset(w / 2, h * 0.86);
    if (floating) {
      // hexagonal glowing platform (cloud / nebula worlds)
      final p = Path();
      for (var i = 0; i < 6; i++) {
        final a = i * pi / 3;
        final o = base + Offset(cos(a) * w * 0.5, sin(a) * h * 0.14);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      p.close();
      canvas.drawPath(p, Paint()..color = glow.withAlpha(70)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      canvas.drawPath(p, Paint()..color = const Color(0xCC1A1F2E));
      canvas.drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = glow.withAlpha(200));
    } else {
      canvas.drawOval(Rect.fromCenter(center: base, width: w * 0.98, height: h * 0.22), Paint()..color = const Color(0x88000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      canvas.drawOval(Rect.fromCenter(center: base, width: w * 0.86, height: h * 0.16), Paint()..color = glow.withAlpha(60));
    }
    // dome
    final dome = Rect.fromCenter(center: base, width: w * 0.74, height: h * 1.4);
    final path = Path()
      ..moveTo(dome.left, base.dy)
      ..arcTo(dome, pi, pi, false)
      ..close();
    canvas.drawPath(path, Paint()..shader = ui.Gradient.linear(Offset(0, dome.top), Offset(0, base.dy), [glow.withAlpha(120), const Color(0x33FFFFFF), glow.withAlpha(70)], const [0, 0.5, 1]));
    // inner warm light
    canvas.drawCircle(base - Offset(0, h * 0.18), w * 0.22, Paint()..shader = ui.Gradient.radial(base - Offset(0, h * 0.18), w * 0.22, [glow.withAlpha(160), glow.withAlpha(0)]));
    // ribs
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0x55FFFFFF);
    for (final f in [0.35, 0.7]) {
      canvas.drawArc(Rect.fromCenter(center: base, width: dome.width * f, height: dome.height), pi, pi, false, rib);
    }
    canvas.drawLine(Offset(dome.left + dome.width * 0.12, base.dy - h * 0.28), Offset(dome.right - dome.width * 0.12, base.dy - h * 0.28), rib);
    // rim
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = current ? 2 : 1.2
      ..color = current ? Colors.white : const Color(0xAAFFFFFF));
    // highlight
    canvas.drawArc(Rect.fromCenter(center: base, width: dome.width * 0.8, height: dome.height * 0.86), pi * 1.15, pi * 0.3, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x99FFFFFF));
    if (done) {
      // star flag
      final pole = Offset(dome.right - w * 0.02, dome.top + h * 0.62);
      canvas.drawLine(pole, pole - Offset(0, h * 0.5), Paint()
        ..strokeWidth = 1.4
        ..color = const Color(0xFFE6E6EE));
      final f = Path()
        ..moveTo(pole.dx, pole.dy - h * 0.5)
        ..lineTo(pole.dx + w * 0.2, pole.dy - h * 0.42)
        ..lineTo(pole.dx, pole.dy - h * 0.34)
        ..close();
      canvas.drawPath(f, Paint()..color = SxColor.gold);
    }
  }

  @override
  bool shouldRepaint(covariant _DomePainter o) => o.glow != glow || o.current != current || o.done != done || o.floating != floating;
}
