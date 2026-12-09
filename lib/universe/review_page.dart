import 'dart:math';
import 'package:flutter/material.dart';
import '../core/store.dart';
import '../core/voice.dart';
import '../data/vocab.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import 'exercise.dart';

/// S-23 · «مرور امروز» under Polaris: 3-D flash card + 4 spaced buttons.
class TodayReviewPage extends StatefulWidget {
  final List<Word>? words;
  final String title;
  const TodayReviewPage({super.key, this.words, this.title = 'مرور امروز'});
  @override
  State<TodayReviewPage> createState() => _TodayReviewPageState();
}

class _TodayReviewPageState extends State<TodayReviewPage> with SingleTickerProviderStateMixin {
  late final List<Word> queue;
  late final AnimationController flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
  int total = 0, done = 0, good = 0;

  @override
  void initState() {
    super.initState();
    queue = widget.words ?? [for (final id in Store.dueIds().take(60)) if (Vocab.byId[id] != null) Vocab.byId[id]!];
    total = queue.length;
    WidgetsBinding.instance.addPostFrameCallback((_) => _speak());
  }

  @override
  void dispose() {
    flip.dispose();
    Store.saveSrs();
    super.dispose();
  }

  void _speak() {
    if (queue.isNotEmpty) Voice.say(queue.first.en);
  }

  /// Days until the next review for each grade (same SM-2 as the app).
  String _next(Word w, int g) {
    final c = Store.srs[w.id];
    final s = SrsCard(ease: c?.ease ?? 2.5, interval: c?.interval ?? 0, due: c?.due ?? 0, reps: c?.reps ?? 0, lapses: c?.lapses ?? 0);
    s.review(g);
    if (s.interval <= 0) return 'همین حالا';
    return '${faNum(s.interval)} روز';
  }

  Future<void> _grade(int g) async {
    final w = queue.removeAt(0);
    Store.card(w.id).review(g);
    Store.bump('rev_${Store.today()}');
    done++;
    if (g >= 2) good++;
    if (g == 0) queue.add(w);
    flip.value = 0;
    if (queue.isEmpty) {
      Store.saveSrs();
      final xp = 2 * good + 1;
      await Store.addXp(xp, skill: 'vocab');
      if (!mounted) return;
      await showSxReward(context, xp: xp, title: 'مرور امروز تمام شد', sub: '${faNum(good)} از ${faNum(done)} را بلد بودی');
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    setState(() {});
    _speak();
  }

  @override
  Widget build(BuildContext context) {
    if (queue.isEmpty) {
      return ExerciseScaffold(world: 'review', title: widget.title, child: Center(child: Text('امروز کارتی برای مرور نمانده ✓', style: SxText.heading)));
    }
    final w = queue.first;
    return ExerciseScaffold(
      world: 'review',
      title: '${widget.title} · ${faNum(total)} کارت',
      progress: done / max(1, done + queue.length),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 16), children: [
        Center(
          child: Column(children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Colors.white, Color(0xFFBFD8FF), Color(0x00BFD8FF)], stops: [0, 0.25, 1])),
            ),
            const SizedBox(height: 4),
            Text('POLARIS', textDirection: TextDirection.ltr, style: SxText.micro.copyWith(letterSpacing: 2)),
          ]),
        ),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: () {
            flip.value < 0.5 ? flip.forward() : flip.reverse();
          },
          child: AnimatedBuilder(
            animation: flip,
            builder: (context, _) {
              final a = flip.value * pi;
              final back = flip.value >= 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(a),
                child: Transform(
                  alignment: Alignment.center,
                  transform: back ? (Matrix4.identity()..rotateY(pi)) : Matrix4.identity(),
                  child: Glass(
                    strong: true,
                    glow: const Color(0xFFBFD8FF),
                    glowShadow: true,
                    radius: 24,
                    height: 280,
                    padding: const EdgeInsets.all(22),
                    child: Center(
                      child: back
                          ? Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(w.fa, textAlign: TextAlign.center, style: SxText.display.copyWith(fontSize: 26, color: SxColor.goldSoft)),
                              const SizedBox(height: 10),
                              Text(w.en, textDirection: TextDirection.ltr, style: SxText.heading.copyWith(color: SxColor.soft)),
                              const SizedBox(height: 8),
                              Text(Vocab.where(w), style: SxText.caption),
                            ])
                          : Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(w.en, textDirection: TextDirection.ltr, textAlign: TextAlign.center, style: SxText.display.copyWith(fontSize: 32)),
                              const SizedBox(height: 14),
                              GlassButton('بشنو', icon: Icons.volume_up_rounded, onTap: _speak),
                              const SizedBox(height: 14),
                              Text('بزن تا معنی را ببینی', style: SxText.caption),
                            ]),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        Row(children: [
          for (final g in const [(0, 'دوباره', Color(0xFFFF5D6C)), (1, 'سخت', Color(0xFFFFA62B)), (2, 'خوب', Color(0xFF7DFFB0)), (3, 'آسان', Color(0xFF7FA6FF))])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Glass(
                  radius: SxRadius.small,
                  glow: g.$3,
                  onTap: () => _grade(g.$1),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(children: [
                    Text(g.$2, style: SxText.label.copyWith(color: g.$3, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(_next(w, g.$1), style: SxText.micro),
                  ]),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 18),
        Glass(
          radius: SxRadius.small,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            const Text('🔥', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Expanded(child: Text('${faNum(Store.streak)} روز پیاپی', style: SxText.label.copyWith(fontWeight: FontWeight.w700))),
            Text('${faNum(done)}/${faNum(total)}', style: SxText.caption),
          ]),
        ),
      ]),
    );
  }
}
