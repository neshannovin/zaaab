import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import 'exercise.dart';
import 'uni_state.dart';
import 'world_landing.dart';

/// S-10 · cosmic passport (19 stamps) under the constellation of your trips.
class PassportPage extends StatefulWidget {
  const PassportPage({super.key});
  @override
  State<PassportPage> createState() => _PassportPageState();
}

class _PassportPageState extends State<PassportPage> {
  int page = 0;
  @override
  Widget build(BuildContext context) {
    final n = Uni.stampCount;
    final next = kUni.firstWhere((w) => !Uni.stamped(w.id), orElse: () => kUni.first);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: SxColor.space0,
        body: Stack(children: [
          const Positioned.fill(child: WorldBlurBackdrop('assets/art/screens/cockpit_b.webp', dim: 0.35)),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                  Row(children: [
                    const SxBack(),
                    const SizedBox(width: 10),
                    Expanded(child: Text('صورت فلکی سفرهای تو · ${faNum(n)} جهان', style: SxText.heading)),
                  ]),
                  const SizedBox(height: 8),
                  SizedBox(height: 210, child: RepaintBoundary(child: CustomPaint(painter: _ConstellationPainter(), size: Size.infinite))),
                  const SizedBox(height: 8),
                  // leather passport
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(colors: [Color(0xFF3A2416), Color(0xFF22140B)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                      boxShadow: kSxShadow,
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0x66E9C27A), width: 1.2),
                    ),
                    child: Column(children: [
                      Text('COSMIC PASSPORT', textDirection: TextDirection.ltr, style: SxText.micro.copyWith(color: SxColor.goldSoft, letterSpacing: 3)),
                      Text('گذرنامه‌ی کیهانی ${faNum(n)}/۱۹', style: SxText.title.copyWith(color: SxColor.goldSoft)),
                      const SizedBox(height: 4),
                      CustomPaint(painter: _Stitch(), child: const SizedBox(height: 6, width: double.infinity)),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 340,
                        child: PageView(
                          onPageChanged: (p) => setState(() => page = p),
                          children: [
                            _grid(kUni.sublist(0, 12)),
                            _grid(kUni.sublist(12)),
                          ],
                        ),
                      ),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        for (var i = 0; i < 2; i++)
                          Container(width: 7, height: 7, margin: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, color: i == page ? SxColor.goldSoft : const Color(0x55E9C27A))),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  GoldButton(n >= 19 ? 'همه‌ی جهان‌ها را دیده‌ای 🌟' : 'سفر به جهان تازه · ${next.bodyFa}', icon: Icons.rocket_launch_rounded, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WorldLanding(world: next)))),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _grid(List<UniWorld> ws) => GridView.count(
        crossAxisCount: 4,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 6,
        childAspectRatio: 0.78,
        children: [
          for (final w in ws)
            Column(children: [
              Expanded(child: FittedBox(child: PassportStamp(en: w.bodyEn, fa: w.fa, glow: Color(w.glow), stamped: Uni.stamped(w.id), date: Uni.stampDate(w.id)))),
              Text(w.bodyFa, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.micro.copyWith(color: Uni.stamped(w.id) ? SxColor.goldSoft : SxColor.faint)),
            ]),
        ],
      );
}

class _Stitch extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x99E9C27A)
      ..strokeWidth = 1.2;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(x + 5, size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ConstellationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(19);
    final pts = <Offset>[];
    final on = <bool>[];
    for (var i = 0; i < kUni.length; i++) {
      final a = i / kUni.length * 2 * pi * 1.3;
      final d = 0.25 + 0.7 * r.nextDouble();
      pts.add(Offset(size.width * (0.5 + cos(a) * 0.42 * d), size.height * (0.5 + sin(a) * 0.4 * d)));
      on.add(Uni.stamped(kUni[i].id));
    }
    // faint background stars
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(Offset(r.nextDouble() * size.width, r.nextDouble() * size.height), 0.5 + r.nextDouble(), Paint()..color = Colors.white.withAlpha(40 + r.nextInt(90)));
    }
    final line = Paint()
      ..strokeWidth = 1
      ..color = const Color(0x66E9C27A);
    Offset? last;
    for (var i = 0; i < pts.length; i++) {
      if (!on[i]) continue;
      if (last != null) canvas.drawLine(last, pts[i], line);
      last = pts[i];
    }
    for (var i = 0; i < pts.length; i++) {
      final w = kUni[i];
      final c = Color(w.glow);
      final rad = on[i] ? 2.5 + Uni.campsDone(w.id) * 0.9 : 1.6;
      if (on[i]) canvas.drawCircle(pts[i], rad * 4, Paint()..shader = ui.Gradient.radial(pts[i], rad * 4, [c.withAlpha(120), c.withAlpha(0)]));
      canvas.drawCircle(pts[i], rad, Paint()..color = on[i] ? Colors.white : const Color(0x55FFFFFF));
      if (on[i]) {
        final tp = TextPainter(text: TextSpan(text: w.bodyFa, style: SxText.micro.copyWith(color: c)), textDirection: TextDirection.rtl)..layout();
        tp.paint(canvas, pts[i] + Offset(-tp.width / 2, rad + 3));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
