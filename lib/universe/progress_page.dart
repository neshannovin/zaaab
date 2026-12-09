import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../classroom/class_ui.dart';
import '../core/store.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import '../groups/group_service.dart';
import '../series/series_ui.dart';
import '../ui/achievements.dart';
import '../ui/common.dart' show push;
import '../ui/pages.dart';
import '../ui/vocab_ui.dart';
import 'exercise.dart';
import 'passport_page.dart';
import 'sections.dart';
import 'uni_state.dart';
import 'world_play.dart';

/// Rank from XP: «خلبان ۳» …
String rankFa(int xp) {
  const names = ['کارآموز', 'کاوشگر', 'خلبان', 'فرمانده', 'دریاسالار'];
  final lv = xp ~/ 300;
  final i = min(names.length - 1, lv ~/ 3);
  final sub = i == names.length - 1 ? lv - 12 + 1 : lv % 3 + 1;
  return '${names[i]} ${faNum(max(1, sub))}';
}

/// S-41 · progress tab.
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: Store.tick,
        builder: (context, _, __) => ValueListenableBuilder<int>(
          valueListenable: Uni.tick,
          builder: (context, _, __) => _body(context),
        ),
      );

  Widget _body(BuildContext context) {
    final week = Store.week();
    final wxp = week.fold<int>(0, (a, b) => a + b);
    final skills = {
      'واژگان': Store.skillXp('vocab'),
      'شنیدن': Store.skillXp('listening'),
      'گفتن': Store.skillXp('speaking'),
      'خواندن': Store.skillXp('reading'),
      'نوشتن': Store.skillXp('writing'),
      'گرامر': Store.skillXp('grammar'),
    };
    final badges = allBadges();
    final got = badges.where((b) => b.unlocked).length;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 110), children: [
                Text('PROGRESS', textDirection: TextDirection.ltr, style: SxText.micro.copyWith(letterSpacing: 2)),
                Text('پیشرفت', style: SxText.title),
                const SizedBox(height: 12),
                Glass(
                  blur: true,
                  radius: SxRadius.card,
                  child: Column(children: [
                    FuelGauge(Uni.fuel, 'سوخت امروز ${faNum(Store.todayXp)}/${faNum(Store.dailyGoal)} XP', length: double.infinity),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: _stat('🔥', '${faNum(Store.streak)} روز پیاپی', 'بهترین: ${faNum(Store.bestStreak)}')),
                      Expanded(child: _stat('⭐', '${faGroup(wxp)} XP', 'این هفته')),
                      Expanded(child: _stat('🎖️', rankFa(Store.xp), '${faGroup(Store.xp)} XP کل')),
                    ]),
                    const SizedBox(height: 12),
                    SizedBox(height: 70, child: CustomPaint(painter: _WeekBars(week), size: Size.infinite)),
                  ]),
                ),
                const SxLabel('نمودار مهارت‌ها'),
                Glass(radius: SxRadius.card, child: SizedBox(height: 230, child: CustomPaint(painter: _Radar(skills), size: Size.infinite))),
                const SxLabel('مأموریت‌ها و چالش‌ها'),
                Row(children: [
                  Expanded(child: _card(context, '🎯', 'مأموریت‌های امروز', '${faNum(Uni.missionsDone)}/۵ انجام شد', () => showMissionsSheet(context))),
                  const SizedBox(width: 8),
                  Expanded(child: _card(context, '🏆', 'چالش‌های هفته', '${faNum(Uni.challengesActive)} فعال', () => showMissionsSheet(context))),
                ]),
                const SizedBox(height: 8),
                Glass(
                  radius: SxRadius.card,
                  onTap: () => push(context, const PassportPage()),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text('گذرنامه‌ی کیهانی ${faNum(Uni.stampCount)}/۱۹', style: SxText.heading),
                      const Spacer(),
                      const Icon(Icons.chevron_left_rounded, color: SxColor.soft),
                    ]),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 54,
                      child: ListView(scrollDirection: Axis.horizontal, children: [
                        for (final w in kUni)
                          Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: PassportStamp(en: w.bodyEn, fa: w.fa, glow: Color(w.glow), stamped: Uni.stamped(w.id), size: 52)),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                Glass(
                  radius: SxRadius.card,
                  onTap: () => push(context, const HallOfFamePage()),
                  child: Row(children: [
                    const Text('🏅', style: TextStyle(fontSize: 26)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('تالار افتخار', style: SxText.heading),
                      Text('${faNum(got)} از ${faNum(badges.length)} نشان · ${rankFa(Store.xp)}', style: SxText.caption),
                    ])),
                    const Icon(Icons.chevron_left_rounded, color: SxColor.soft),
                  ]),
                ),
                const SxLabel('میان‌بُرها'),
                ListenableBuilder(
                  listenable: Listenable.merge([Groups.classes, Groups.requests]),
                  builder: (context, _) => GridView.count(
                    crossAxisCount: MediaQuery.sizeOf(context).width >= 700 ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.3,
                    children: [
                      _short(context, '📚', 'واژگان', 'vocab', () => push(context, const SpaceTabPage(child: VocabHome()))),
                      _short(context, '🎬', 'سینما', 'series', () => push(context, const SeriesHub(standalone: true))),
                      _short(context, '🧩', 'مهارت‌ها', 'skills', () => push(context, const SpaceTabPage(child: SkillsPage()))),
                      _short(context, '🎓', 'کلاس', 'classes', () => push(context, const ClassLobby()), badge: Store.pendingCount + Groups.badge),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String e, String a, String b) => Column(children: [
        Text(e, style: const TextStyle(fontSize: 20)),
        const SizedBox(height: 2),
        Text(a, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
        Text(b, maxLines: 1, style: SxText.micro),
      ]);

  Widget _card(BuildContext context, String e, String t, String s, VoidCallback onTap) => Glass(
        radius: SxRadius.card,
        onTap: onTap,
        child: Row(children: [
          Text(e, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
            Text(s, maxLines: 1, style: SxText.caption),
          ])),
        ]),
      );

  Widget _short(BuildContext context, String e, String t, String world, VoidCallback onTap, {int badge = 0}) => SxTap(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(SxRadius.card),
          child: Stack(fit: StackFit.expand, children: [
            Image(image: Art.small(Art.thumb(world), width: 360), fit: BoxFit.cover, alignment: const Alignment(0, 0.2)),
            const ColoredBox(color: Color(0x99000000)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                Text(e, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(child: Text(t, style: SxText.heading)),
                if (badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: SxColor.danger, borderRadius: BorderRadius.circular(10)),
                    child: Text(faNum(badge), style: SxText.micro.copyWith(color: Colors.white)),
                  ),
              ]),
            ),
          ]),
        ),
      );
}

class _WeekBars extends CustomPainter {
  final List<int> v;
  _WeekBars(this.v);
  @override
  void paint(Canvas canvas, Size size) {
    final mx = max(1, v.fold<int>(0, max));
    final bw = size.width / (v.length * 1.6);
    for (var i = 0; i < v.length; i++) {
      final x = size.width * (i + 0.5) / v.length;
      final h = (size.height - 14) * v[i] / mx;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x - bw / 2, size.height - 12 - max(3.0, h), bw, max(3.0, h)), Radius.circular(bw / 2));
      canvas.drawRRect(r, Paint()..shader = ui.Gradient.linear(r.outerRect.bottomCenter, r.outerRect.topCenter, i == v.length - 1 ? const [SxColor.goldDeep, SxColor.gold] : const [Color(0x55B8862E), Color(0x99FFC85A)]));
    }
    final base = Paint()
      ..color = const Color(0x22FFFFFF)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height - 11), Offset(size.width, size.height - 11), base);
  }

  @override
  bool shouldRepaint(covariant _WeekBars o) => o.v != v;
}

/// G-18 · hexagonal skills radar.
class _Radar extends CustomPainter {
  final Map<String, int> v;
  _Radar(this.v);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) / 2 - 28;
    final keys = v.keys.toList();
    final mx = max(60, v.values.fold<int>(0, max));
    Offset pt(int i, double f) {
      final a = -pi / 2 + i * 2 * pi / keys.length;
      return c + Offset(cos(a), sin(a)) * r * f;
    }

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x26FFFFFF);
    for (final f in [0.33, 0.66, 1.0]) {
      final p = Path();
      for (var i = 0; i < keys.length; i++) {
        final o = pt(i, f);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(p..close(), grid);
    }
    final data = Path();
    for (var i = 0; i < keys.length; i++) {
      final f = 0.08 + 0.92 * sqrt(v[keys[i]]! / mx);
      final o = pt(i, f);
      i == 0 ? data.moveTo(o.dx, o.dy) : data.lineTo(o.dx, o.dy);
    }
    data.close();
    canvas.drawPath(data, Paint()..color = const Color(0x44FFC85A));
    canvas.drawPath(data, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = SxColor.gold);
    for (var i = 0; i < keys.length; i++) {
      final tp = TextPainter(text: TextSpan(text: keys[i], style: SxText.caption.copyWith(color: SxColor.ink)), textDirection: TextDirection.rtl)..layout();
      final o = pt(i, 1.18);
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _Radar o) => o.v != v;
}

/// S-21 · hall of fame under the black hole.
class HallOfFamePage extends StatelessWidget {
  const HallOfFamePage({super.key});
  @override
  Widget build(BuildContext context) {
    final badges = allBadges();
    return HubScaffold(
      world: 'achievements',
      title: 'تالار افتخار',
      subtitle: 'رتبه: ${rankFa(Store.xp)} · ${faNum(badges.where((b) => b.unlocked).length)} از ${faNum(badges.length)} نشان',
      children: [
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width >= 700 ? 5 : 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 14,
          crossAxisSpacing: 8,
          childAspectRatio: 0.78,
          children: [
            for (final b in badges)
              Tooltip(
                message: b.desc,
                child: BadgeHex(b.emoji, b.title, unlocked: b.unlocked, progress: b.progress),
              ),
          ],
        ),
        const SizedBox(height: 14),
        GlassButton('همه‌ی جزئیات نشان‌ها و رتبه‌ی کلاس', emoji: '📜', expand: true, onTap: () => push(context, const AchievementsPage())),
      ],
    );
  }
}
