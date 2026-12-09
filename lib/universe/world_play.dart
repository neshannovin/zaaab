import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../core/match.dart';
import '../core/store.dart';
import '../core/voice.dart';
import '../cosmos/cosmos_data.dart';
import '../design/figures.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import '../groups/group_ui.dart';
import '../ui/common.dart' show push, toast;
import 'exercise.dart';
import 'sections.dart';
import 'uni_state.dart';
import 'wormhole_page.dart';

// =====================================================================
//  Idea engines of the 19 worlds (blueprint §7: open, quiz, ghost, rain,
//  say, listen, spell, write, duel, focus, capsule, fact, flag, postcard,
//  mission, pod, beacon, travel:<id>). Every engine works offline with the
//  world's own 12 words; finishing one marks its camp.
// =====================================================================

String? skillOf(String world) => const {
      'vocab': 'vocab', 'review': 'vocab', 'listening': 'listening', 'speaking': 'speaking', 'accent': 'speaking', 'roleplay': 'speaking',
      'reading': 'reading', 'writing': 'writing', 'grammar': 'grammar', 'tprs': 'tprs', 'games': 'games', 'skills': 'exam', 'placement': 'exam',
    }[world];

String engineFa(String e) {
  final k = e.split(':').first;
  return const {
        'open': 'ورود به بخش', 'quiz': 'آزمونک', 'ghost': 'مسابقه با شبح', 'rain': 'باران واژه', 'say': 'تلفظ', 'listen': 'شنیدن', 'spell': 'هجی',
        'write': 'نوشتن', 'duel': 'دوئل', 'focus': 'تمرکز', 'capsule': 'کپسول زمان', 'fact': 'دانستنی', 'flag': 'پرچم', 'postcard': 'کارت‌پستال',
        'mission': 'مأموریت', 'pod': 'اتاق مطالعه', 'beacon': 'فانوس سؤال', 'travel': 'کرم‌چاله', 'event': 'رویداد',
      }[k] ??
      k;
}

Future<void> runIdea(BuildContext context, UniWorld w, String engine, {int? camp, String? title}) async {
  final k = engine.split(':').first;
  final t = title ?? engineFa(engine);
  bool done = false;
  switch (k) {
    case 'open':
      await openSection(context, w.id);
      done = true;
    case 'quiz':
    case 'ghost':
    case 'event':
      done = await push<bool>(context, QuizPage(world: w, mode: k, title: t)) ?? false;
    case 'rain':
      done = await push<bool>(context, WordRainPage(world: w)) ?? false;
    case 'say':
      done = await push<bool>(context, SayPage(world: w, title: t)) ?? false;
    case 'listen':
      done = await push<bool>(context, ListenPage(world: w, title: t)) ?? false;
    case 'spell':
      done = await push<bool>(context, SpellPage(world: w, title: t)) ?? false;
    case 'write':
      done = await push<bool>(context, WritePage(world: w, title: t)) ?? false;
    case 'duel':
      done = await push<bool>(context, DuelPage(world: w)) ?? false;
    case 'focus':
      done = await push<bool>(context, FocusPage(world: w, title: t)) ?? false;
    case 'capsule':
      done = await push<bool>(context, CapsulePage(world: w)) ?? false;
    case 'fact':
      done = await showFactSheet(context, w);
    case 'flag':
      done = await showFlagSheet(context, w);
    case 'postcard':
      done = await showPostcard(context, w);
    case 'mission':
      await showMissionsSheet(context);
      done = true;
    case 'pod':
    case 'beacon':
      toast(context, k == 'pod' ? 'اتاق‌های مطالعه همان خدمه‌ها (کلاس‌ها) هستند؛ یکی را باز کن یا بساز.' : 'سؤالت را در چت خدمه یا کلاس بپرس؛ استاد و هم‌کلاسی‌ها جواب می‌دهند.');
      await push(context, const ClassesHome());
      done = true;
    case 'travel':
      final to = engine.contains(':') ? engine.split(':')[1] : w.worm;
      final dest = uniWorld(to);
      if (dest != null) await push(context, WormholePage(from: w, to: dest));
  }
  if (done && camp != null) Uni.markCamp(w.id, camp);
}

// ------------------------------------------------------------ helpers
List<UniWord> _pool(UniWorld w, Random r) => [...w.words]..shuffle(r);

List<String> _options(UniWorld w, UniWord right, Random r, {bool fa = true}) {
  final o = <String>{fa ? right.fa : right.en};
  final others = [...w.words]..shuffle(r);
  for (final x in others) {
    if (o.length >= 4) break;
    o.add(fa ? x.fa : x.en);
  }
  return o.toList()..shuffle(r);
}

Future<void> _finish(BuildContext context, UniWorld w, {required int right, required int total, required String title, int factor = 1}) async {
  final xp = (right * 3 + 2) * factor;
  await Store.addXp(xp, skill: skillOf(w.id));
  if (right == total && total > 0) Store.bump('perfect');
  if (!context.mounted) return;
  await showSxReward(context, xp: xp, title: title, sub: '${faNum(right)} از ${faNum(total)} درست');
  if (context.mounted) Navigator.of(context).pop(true);
}

class _QuestionCard extends StatelessWidget {
  final String top, main;
  final bool ltr;
  final Widget? extra;
  const _QuestionCard({required this.top, required this.main, this.ltr = true, this.extra});
  @override
  Widget build(BuildContext context) => Glass(
        blur: true,
        radius: 22,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(children: [
          Text(top, textAlign: TextAlign.center, style: SxText.label.copyWith(color: SxColor.soft)),
          const SizedBox(height: 10),
          Text(main, textAlign: TextAlign.center, textDirection: ltr ? TextDirection.ltr : TextDirection.rtl, style: SxText.display.copyWith(fontSize: 28)),
          if (extra != null) ...[const SizedBox(height: 10), extra!],
        ]),
      );
}

// ============================================================ QuizPage
/// quiz · ghost (race your best) · event (x2 XP).
class QuizPage extends StatefulWidget {
  final UniWorld world;
  final String mode;
  final String title;
  const QuizPage({super.key, required this.world, this.mode = 'quiz', this.title = 'آزمونک'});
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  final r = Random();
  late final List<UniWord> qs = _pool(widget.world, r).take(8).toList();
  int i = 0, right = 0, score = 0;
  String? picked;
  late List<String> opts;
  late bool faAnswer;
  final sw = Stopwatch()..start();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _setup();
    if (widget.mode == 'ghost') _t = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _setup() {
    faAnswer = i.isEven;
    opts = _options(widget.world, qs[i], r, fa: faAnswer);
    picked = null;
    if (faAnswer) Voice.say(qs[i].en);
  }

  Future<void> _pick(String o) async {
    if (picked != null) return;
    final q = qs[i];
    final ok = o == (faAnswer ? q.fa : q.en);
    setState(() => picked = o);
    if (ok) {
      right++;
      score += 100 + max(0, 60 - sw.elapsed.inSeconds);
      HapticFeedback.lightImpact();
    }
    await Future<void>.delayed(Duration(milliseconds: ok ? 550 : 1100));
    if (!mounted) return;
    if (i + 1 >= qs.length) {
      if (widget.mode == 'ghost') Uni.setGhost(widget.world.id, score);
      await _finish(context, widget.world, right: right, total: qs.length, title: widget.mode == 'event' ? 'رویداد کهکشان تمام شد' : 'آفرین کاوشگر!', factor: widget.mode == 'event' ? 2 : 1);
      return;
    }
    setState(() {
      i++;
      _setup();
    });
  }

  AnswerState _state(String o) {
    if (picked == null) return AnswerState.idle;
    final q = qs[i];
    final correct = faAnswer ? q.fa : q.en;
    if (o == correct) return AnswerState.right;
    if (o == picked) return AnswerState.wrong;
    return AnswerState.idle;
  }

  @override
  Widget build(BuildContext context) {
    final q = qs[i];
    final ghost = Uni.ghostBest(widget.world.id);
    return ExerciseScaffold(
      world: widget.world.id,
      title: '${widget.title} · ${faNum(i + 1)}/${faNum(qs.length)}',
      progress: i / qs.length,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.mode == 'ghost')
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(children: [
              Expanded(child: GlassPill('تو: ${faGroup(score)}', emoji: Store.avatar)),
              const SizedBox(width: 8),
              Expanded(child: GlassPill(ghost == 0 ? 'شبح: هنوز رکوردی نیست' : 'شبح: ${faGroup(ghost)}', emoji: '👻', textColor: SxColor.soft)),
            ]),
          ),
        if (widget.mode == 'event') const Padding(padding: EdgeInsets.only(bottom: 12), child: Center(child: GlassPill('XP دوبرابر · رویداد کهکشان', emoji: '🌠', glow: SxColor.gold))),
        _QuestionCard(
          top: faAnswer ? 'معنی این واژه چیست؟' : 'انگلیسی این واژه کدام است؟',
          main: faAnswer ? q.en : q.fa,
          ltr: faAnswer,
          extra: faAnswer ? GlassButton('بشنو', icon: Icons.volume_up_rounded, onTap: () => Voice.say(q.en)) : null,
        ),
        const SizedBox(height: 16),
        for (final o in opts) Padding(padding: const EdgeInsets.only(bottom: 10), child: AnswerTile(o, ltr: !faAnswer, state: _state(o), onTap: () => _pick(o))),
      ]),
    );
  }
}

// ============================================================ ListenPage
class ListenPage extends StatefulWidget {
  final UniWorld world;
  final String title;
  const ListenPage({super.key, required this.world, this.title = 'شنیدن'});
  @override
  State<ListenPage> createState() => _ListenPageState();
}

class _ListenPageState extends State<ListenPage> {
  final r = Random();
  late final List<UniWord> qs = _pool(widget.world, r).take(6).toList();
  int i = 0, right = 0;
  String? picked;
  late List<String> opts;
  double rate = 0.45;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  void _setup() {
    opts = _options(widget.world, qs[i], r, fa: false);
    picked = null;
    Future<void>.delayed(const Duration(milliseconds: 300), _play);
  }

  void _play() => Voice.say(qs[i].en, rate: rate);

  Future<void> _pick(String o) async {
    if (picked != null) return;
    final ok = o == qs[i].en;
    setState(() => picked = o);
    if (ok) right++;
    await Future<void>.delayed(Duration(milliseconds: ok ? 600 : 1200));
    if (!mounted) return;
    if (i + 1 >= qs.length) {
      await _finish(context, widget.world, right: right, total: qs.length, title: 'گوش‌هایت تیز است!');
      return;
    }
    setState(() {
      i++;
      _setup();
    });
  }

  @override
  Widget build(BuildContext context) => ExerciseScaffold(
        world: widget.world.id,
        title: '${widget.title} · ${faNum(i + 1)}/${faNum(qs.length)}',
        progress: i / qs.length,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Glass(
            blur: true,
            radius: 22,
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Text('چه شنیدی؟', style: SxText.heading),
              const SizedBox(height: 14),
              SxTap(
                onTap: _play,
                haptic: true,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [SxColor.gold, SxColor.goldDeep]), boxShadow: [BoxShadow(color: Color(0x88FFC85A), blurRadius: 24)]),
                  child: const Icon(Icons.play_arrow_rounded, size: 52, color: SxColor.goldInk),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, children: [
                for (final s in const [(0.3, '۰٫۷×'), (0.45, '۱×'), (0.6, '۱٫۳×')])
                  ChoiceChip(
                    label: Text(s.$2),
                    selected: rate == s.$1,
                    onSelected: (_) {
                      setState(() => rate = s.$1);
                      _play();
                    },
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          for (final o in opts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AnswerTile(o, ltr: true, state: picked == null ? AnswerState.idle : (o == qs[i].en ? AnswerState.right : (o == picked ? AnswerState.wrong : AnswerState.idle)), onTap: () => _pick(o)),
            ),
        ]),
      );
}

// ============================================================ SpellPage (also «دیکته‌ی یخی»)
class SpellPage extends StatefulWidget {
  final UniWorld world;
  final String title;
  const SpellPage({super.key, required this.world, this.title = 'هجی'});
  @override
  State<SpellPage> createState() => _SpellPageState();
}

class _SpellPageState extends State<SpellPage> {
  final r = Random();
  late final List<UniWord> qs = _pool(widget.world, r).take(5).toList();
  final ctrl = TextEditingController();
  int i = 0, right = 0;
  bool? ok;
  List<bool> marks = const [];

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 300), () => Voice.say(qs[i].en));
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (ok != null) {
      if (i + 1 >= qs.length) {
        await _finish(context, widget.world, right: right, total: qs.length, title: 'دیکته‌ات عالی بود');
        return;
      }
      setState(() {
        i++;
        ok = null;
        marks = const [];
        ctrl.clear();
      });
      Voice.say(qs[i].en);
      return;
    }
    final target = qs[i].en;
    final good = TextMatch.normalize(ctrl.text) == TextMatch.normalize(target);
    setState(() {
      ok = good;
      marks = TextMatch.align(target, ctrl.text);
      if (good) right++;
    });
    if (!good) HapticFeedback.mediumImpact();
  }

  @override
  Widget build(BuildContext context) {
    final q = qs[i];
    final words = q.en.split(' ');
    return ExerciseScaffold(
      world: widget.world.id,
      title: '${widget.title} · ${faNum(i + 1)}/${faNum(qs.length)}',
      progress: i / qs.length,
      bottom: GoldButton(ok == null ? 'بررسی' : 'بعدی', icon: ok == null ? Icons.check_rounded : Icons.arrow_back_rounded, onTap: _check),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        _QuestionCard(top: 'بشنو و بنویس', main: q.fa, ltr: false, extra: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          GlassButton('بشنو', icon: Icons.volume_up_rounded, onTap: () => Voice.say(q.en)),
          const SizedBox(width: 8),
          GlassButton('آهسته', icon: Icons.slow_motion_video_rounded, onTap: () => Voice.say(q.en, rate: 0.28)),
        ])),
        const SizedBox(height: 16),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: ctrl,
            enabled: ok == null,
            autofocus: true,
            onSubmitted: (_) => _check(),
            style: SxText.title.copyWith(letterSpacing: 1),
            decoration: const InputDecoration(hintText: 'type what you hear…'),
          ),
        ),
        if (ok != null) ...[
          const SizedBox(height: 14),
          Glass(
            glow: ok! ? SxColor.live : SxColor.danger,
            radius: SxRadius.small,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ok! ? 'درست ✓' : 'نزدیک بود! شکل درست:', style: SxText.label.copyWith(color: ok! ? SxColor.live : SxColor.danger, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Wrap(spacing: 6, children: [
                  for (var k = 0; k < words.length; k++)
                    Text(words[k], style: SxText.heading.copyWith(color: (k < marks.length && marks[k]) ? SxColor.goldSoft : SxColor.danger, decoration: (k < marks.length && marks[k]) ? null : TextDecoration.underline)),
                ]),
              ),
              Text('دقت ${faNum(marks.isEmpty ? 0 : (100 * marks.where((e) => e).length / marks.length).round())}٪', style: SxText.caption),
            ]),
          ),
        ],
      ]),
    );
  }
}

// ============================================================ SayPage
class SayPage extends StatefulWidget {
  final UniWorld world;
  final String title;
  const SayPage({super.key, required this.world, this.title = 'تلفظ'});
  @override
  State<SayPage> createState() => _SayPageState();
}

class _SayPageState extends State<SayPage> {
  final r = Random();
  late final List<String> items = [..._pool(widget.world, r).take(4).map((e) => e.en), widget.world.welEn];
  int i = 0, right = 0;
  String heard = '';
  double? sim;
  bool listening = false;

  Future<void> _rec() async {
    if (listening) {
      await Voice.stopListening();
      return;
    }
    setState(() {
      heard = '';
      sim = null;
      listening = true;
    });
    final ok = await Voice.listen((words, fin) {
      if (!mounted) return;
      setState(() => heard = words);
      if (fin) _score();
    }, listenFor: const Duration(seconds: 10), pauseFor: const Duration(seconds: 2));
    if (!ok && mounted) {
      setState(() => listening = false);
      toast(context, 'تشخیص گفتار در دسترس نیست؛ بلند تکرار کن و خودت ارزیابی کن.');
    }
  }

  void _score() {
    final s = TextMatch.similarity(items[i], heard);
    setState(() {
      listening = false;
      sim = s;
      if (s >= 0.75) right++;
    });
  }

  Future<void> _next({bool self = false}) async {
    if (self) right++;
    if (i + 1 >= items.length) {
      await _finish(context, widget.world, right: right, total: items.length, title: 'صدایت درخشید!');
      return;
    }
    setState(() {
      i++;
      heard = '';
      sim = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final target = items[i];
    final s = sim;
    return ExerciseScaffold(
      world: widget.world.id,
      title: '${widget.title} · ${faNum(i + 1)}/${faNum(items.length)}',
      progress: i / items.length,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        _QuestionCard(top: 'بشنو، بعد بلند بگو', main: target, extra: GlassButton('تلفظ اصلی', icon: Icons.volume_up_rounded, onTap: () => Voice.say(target))),
        const SizedBox(height: 14),
        Glass(
          radius: SxRadius.card,
          child: Column(children: [
            Row(children: [Text('تلفظ اصلی', style: SxText.caption.copyWith(color: SxColor.goldSoft))]),
            WaveformView(WaveformView.seeded(target), color: SxColor.gold, height: 34),
            const SizedBox(height: 8),
            Row(children: [Text('تو', style: SxText.caption.copyWith(color: SxColor.sky))]),
            WaveformView(heard.isEmpty ? List<double>.filled(48, 0.08) : WaveformView.seeded(heard), color: SxColor.sky, height: 34, progress: heard.isEmpty ? 0 : 1),
            if (heard.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(heard, textDirection: TextDirection.ltr, style: SxText.body.copyWith(color: SxColor.soft))),
            if (s != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('شباهت ${faNum((s * 100).round())}٪', style: SxText.heading.copyWith(color: s >= 0.75 ? SxColor.live : SxColor.goldSoft))),
          ]),
        ),
        const SizedBox(height: 20),
        Center(
          child: SxTap(
            onTap: _rec,
            haptic: true,
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: listening ? const [SxColor.danger, Color(0xFFB0303C)] : const [SxColor.gold, SxColor.goldDeep]),
                boxShadow: [BoxShadow(color: (listening ? SxColor.danger : SxColor.gold).withAlpha(140), blurRadius: 26)],
              ),
              child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, size: 38, color: SxColor.goldInk),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(child: Text(listening ? 'دارم گوش می‌دهم…' : 'ضبط کن', style: SxText.caption)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: GlassButton('خودم درست گفتم', icon: Icons.thumb_up_alt_rounded, expand: true, onTap: s == null ? () => _next(self: true) : null)),
          const SizedBox(width: 8),
          Expanded(child: GoldButton('بعدی', onTap: () => _next())),
        ]),
      ]),
    );
  }
}

// ============================================================ WritePage («تعمیرگاه جمله»)
class WritePage extends StatefulWidget {
  final UniWorld world;
  final String title;
  const WritePage({super.key, required this.world, this.title = 'نوشتن'});
  @override
  State<WritePage> createState() => _WritePageState();
}

class _WritePageState extends State<WritePage> {
  final r = Random();
  late final List<UniWord> qs = _pool(widget.world, r).take(3).toList();
  final ctrl = TextEditingController();
  int i = 0, right = 0, streak = 0;
  List<String>? issues;
  String fixed = '';

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void _check() {
    final s = ctrl.text.trim();
    final word = qs[i].en.toLowerCase();
    final out = <String>[];
    var f = s.replaceAll(RegExp(r'\s+'), ' ');
    if (!s.toLowerCase().contains(word)) out.add('واژه‌ی «${qs[i].en}» در جمله نیست.');
    if (s.split(' ').where((e) => e.isNotEmpty).length < 4) out.add('جمله کوتاه است؛ دست‌کم ۴ واژه بنویس.');
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(s)) out.add('تله‌ی فینگلیش: فقط با حروف انگلیسی بنویس.');
    if (f.isNotEmpty && f[0] != f[0].toUpperCase()) {
      out.add('جمله با حرف بزرگ شروع می‌شود.');
      f = f[0].toUpperCase() + f.substring(1);
    }
    if (RegExp(r'(^| )i( |$)').hasMatch(f)) {
      out.add('«I» همیشه بزرگ نوشته می‌شود.');
      f = f.replaceAllMapped(RegExp(r'(^| )i( |$)'), (m) => '${m[1]}I${m[2]}');
    }
    if (f.isNotEmpty && !RegExp(r'[.!?]$').hasMatch(f)) {
      out.add('آخر جمله نقطه یا علامت سؤال بگذار.');
      f = '$f.';
    }
    setState(() {
      issues = out;
      fixed = f;
      if (out.isEmpty) {
        right++;
        streak++;
      } else {
        streak = 0;
      }
    });
  }

  Future<void> _next() async {
    if (i + 1 >= qs.length) {
      await _finish(context, widget.world, right: right, total: qs.length, title: 'تعمیرکار جمله!');
      return;
    }
    setState(() {
      i++;
      issues = null;
      ctrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = qs[i];
    final iss = issues;
    return ExerciseScaffold(
      world: widget.world.id,
      title: '${widget.title} · ${faNum(i + 1)}/${faNum(qs.length)}',
      progress: i / qs.length,
      bottom: GoldButton(iss == null ? 'بررسی' : 'بعدی', onTap: iss == null ? _check : _next),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        _QuestionCard(top: 'با این واژه یک جمله‌ی انگلیسی بنویس', main: q.en, extra: Text(q.fa, style: SxText.body.copyWith(color: SxColor.goldSoft))),
        const SizedBox(height: 14),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(controller: ctrl, minLines: 2, maxLines: 4, enabled: iss == null, style: SxText.body.copyWith(fontSize: 16), decoration: const InputDecoration(hintText: 'Write your sentence…')),
        ),
        if (iss != null) ...[
          const SizedBox(height: 12),
          Glass(
            glow: iss.isEmpty ? SxColor.live : SxColor.danger,
            radius: SxRadius.small,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (iss.isEmpty) Text('جمله‌ات سالم است ✓', style: SxText.label.copyWith(color: SxColor.live, fontWeight: FontWeight.w700)),
              for (final m in iss)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $m', style: SxText.label.copyWith(color: SxColor.ink, decoration: TextDecoration.underline, decorationColor: SxColor.danger)),
                ),
              if (iss.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(fixed, textDirection: TextDirection.ltr, style: SxText.heading.copyWith(color: SxColor.gold)),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          const GlassPill('تله‌ی فینگلیش ✓', emoji: '🪤'),
          GlassPill('${faNum(streak)} تعمیر پشت سر هم', emoji: '🔧'),
        ]),
      ]),
    );
  }
}

// ============================================================ DuelPage (S-08)
class DuelPage extends StatefulWidget {
  final UniWorld world;
  const DuelPage({super.key, required this.world});
  @override
  State<DuelPage> createState() => _DuelPageState();
}

class _DuelPageState extends State<DuelPage> with SingleTickerProviderStateMixin {
  final r = Random();
  late List<UniWord> qs;
  late final AnimationController timer = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  final _react = GlobalKey<ReactionBarState>();
  int i = 0, me = 0, bot = 0;
  String? picked;
  bool botDone = false, over = false;
  late List<String> opts;
  Timer? _botT;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    qs = _pool(widget.world, r).take(5).toList();
    i = 0;
    me = 0;
    bot = 0;
    over = false;
    _setup();
  }

  void _setup() {
    picked = null;
    botDone = false;
    opts = _options(widget.world, qs[i], r);
    timer.forward(from: 0).whenComplete(() {
      if (mounted && picked == null && !over) _pick('');
    });
    _botT?.cancel();
    _botT = Timer(Duration(milliseconds: 2500 + r.nextInt(7000)), () {
      if (!mounted || over) return;
      setState(() {
        botDone = true;
        if (r.nextDouble() < 0.68 && picked == null) bot++;
      });
    });
  }

  @override
  void dispose() {
    _botT?.cancel();
    timer.dispose();
    super.dispose();
  }

  Future<void> _pick(String o) async {
    if (picked != null) return;
    timer.stop();
    final ok = o == qs[i].fa;
    setState(() {
      picked = o;
      if (ok) me++;
    });
    if (ok) _react.currentState?.fly('🔥');
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    if (i + 1 >= qs.length) {
      _botT?.cancel();
      setState(() => over = true);
      final xp = me * 4 + (me > bot ? 10 : 2);
      await Store.addXp(xp, skill: skillOf(widget.world.id));
      return;
    }
    setState(() {
      i++;
      _setup();
    });
  }

  @override
  Widget build(BuildContext context) {
    final glow = Color(widget.world.glow);
    final name = Store.name.isEmpty ? 'تو' : Store.name;
    return ExerciseScaffold(
      world: widget.world.id,
      title: 'دوئل · ${widget.world.fa}',
      child: ListView(padding: const EdgeInsets.all(16), children: [
        // C19 DuelHud
        Glass(
          blur: true,
          radius: 22,
          glow: glow,
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
          child: Column(children: [
            Row(children: [
              Expanded(child: Column(children: [Astronaut(height: 64, suit: Uni.suit, avatar: Store.avatar), const SizedBox(height: 4), Text(name, maxLines: 1, style: SxText.label)])),
              Expanded(
                flex: 2,
                child: Column(children: [
                  Text('${faNum(me)} : ${faNum(bot)}', textDirection: TextDirection.ltr, style: SxText.display.copyWith(color: SxColor.gold)),
                  const SizedBox(height: 6),
                  Container(height: 3, decoration: BoxDecoration(gradient: LinearGradient(colors: [glow.withAlpha(0), glow, Colors.white, glow, glow.withAlpha(0)]), boxShadow: [BoxShadow(color: glow, blurRadius: 10)])),
                  const SizedBox(height: 6),
                  Text('$name در برابر شبح ${widget.world.bodyFa}', textAlign: TextAlign.center, maxLines: 2, style: SxText.caption),
                ]),
              ),
              Expanded(child: Column(children: [Opacity(opacity: 0.75, child: Astronaut(height: 64, suit: 5, avatar: '👻')), const SizedBox(height: 4), Text(botDone ? 'جواب داد' : 'در حال فکر…', style: SxText.caption)])),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        if (!over) ...[
          Row(children: [
            AnimatedBuilder(
              animation: timer,
              builder: (context, _) => GoldRing(1 - timer.value, size: 52, stroke: 4, color: Color.lerp(SxColor.gold, SxColor.danger, timer.value)!, child: Text(faNum((12 * (1 - timer.value)).ceil()), style: SxText.heading)),
            ),
            const SizedBox(width: 12),
            Expanded(child: _QuestionCard(top: 'دور ${faNum(i + 1)} از ${faNum(qs.length)} · معنی؟', main: qs[i].en)),
          ]),
          const SizedBox(height: 14),
          for (final o in opts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AnswerTile(o, state: picked == null ? AnswerState.idle : (o == qs[i].fa ? AnswerState.right : (o == picked ? AnswerState.wrong : AnswerState.idle)), onTap: () => _pick(o)),
            ),
        ] else ...[
          Glass(
            strong: true,
            radius: 22,
            child: Column(children: [
              Text(me > bot ? 'بردی! 🏆' : (me == bot ? 'مساوی!' : 'این بار شبح برد'), style: SxText.title),
              const SizedBox(height: 6),
              Text('امتیاز ${faNum(me)} : ${faNum(bot)}', style: SxText.body.copyWith(color: SxColor.soft)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: GoldButton('دوباره', icon: Icons.replay_rounded, onTap: () => setState(_start))),
                const SizedBox(width: 8),
                Expanded(child: GlassButton('تمام', expand: true, height: 48, onTap: () => Navigator.of(context).pop(true))),
              ]),
            ]),
          ),
        ],
        const SizedBox(height: 8),
        ReactionBar(key: _react),
      ]),
    );
  }
}

// ============================================================ WordRainPage (S-36 «باران گدازه»)
class WordRainPage extends StatefulWidget {
  final UniWorld world;
  const WordRainPage({super.key, required this.world});
  @override
  State<WordRainPage> createState() => _WordRainPageState();
}

class _Drop {
  final UniWord w;
  final double x, speed;
  final double born;
  bool hit = false;
  _Drop(this.w, this.x, this.speed, this.born);
}

class _WordRainPageState extends State<WordRainPage> with SingleTickerProviderStateMixin {
  final r = Random();
  late final Ticker _tk = createTicker(_tick);
  final drops = <_Drop>[];
  double t = 0, _lastSpawn = -10;
  int score = 0, combo = 0, caught = 0, missed = 0;
  late UniWord target;
  static const dur = 60.0;
  bool over = false;

  @override
  void initState() {
    super.initState();
    target = widget.world.words[r.nextInt(widget.world.words.length)];
    _tk.start();
  }

  @override
  void dispose() {
    _tk.dispose();
    super.dispose();
  }

  void _tick(Duration d) {
    t = d.inMicroseconds / 1e6;
    if (t >= dur && !over) {
      over = true;
      _tk.stop();
      _end();
      return;
    }
    if (t - _lastSpawn > 1.1) {
      _lastSpawn = t;
      final w = r.nextDouble() < 0.35 ? target : widget.world.words[r.nextInt(widget.world.words.length)];
      drops.add(_Drop(w, 0.08 + r.nextDouble() * 0.84, 0.10 + r.nextDouble() * 0.07 + t / dur * 0.06, t));
    }
    drops.removeWhere((d) {
      final y = (t - d.born) * d.speed;
      if (y > 1.05 && !d.hit) {
        if (d.w == target) {
          combo = 0;
          missed++;
        }
        return true;
      }
      return d.hit && t - d.born > 20;
    });
    setState(() {});
  }

  void _tap(_Drop d) {
    if (d.hit || over) return;
    d.hit = true;
    if (d.w == target) {
      combo++;
      caught++;
      score += 10 * combo;
      HapticFeedback.lightImpact();
      target = widget.world.words[r.nextInt(widget.world.words.length)];
    } else {
      combo = 0;
      score = max(0, score - 5);
      HapticFeedback.mediumImpact();
    }
    drops.remove(d);
  }

  Future<void> _end() async {
    if (score > Store.count('rain_best')) Store.bump('rain_best', score - Store.count('rain_best'));
    final xp = 5 + caught * 2;
    await Store.addXp(xp, skill: 'games');
    if (!mounted) return;
    await showSxReward(context, xp: xp, title: 'امتیاز ${faGroup(score)}', sub: '${faNum(caught)} قطره‌ی درست گرفتی');
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => ExerciseScaffold(
        world: widget.world.id,
        title: 'باران واژه · ${widget.world.bodyFa}',
        progress: (t / dur).clamp(0.0, 1.0),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: GlassPill('امتیاز ${faGroup(score)} · ترکیب x${faNum(max(1, combo))}', emoji: '🔥')),
            ]),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Glass(
              glow: SxColor.gold,
              radius: SxRadius.small,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              child: Row(children: [
                Text('قطره‌ی «', style: SxText.label),
                Text(target.fa, style: SxText.heading.copyWith(color: SxColor.gold)),
                Text('» را بگیر', style: SxText.label),
              ]),
            ),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              return Stack(children: [
                for (final d in drops)
                  Positioned(
                    left: d.x * (c.maxWidth - 120),
                    top: ((t - d.born) * d.speed) * c.maxHeight - 40,
                    child: GestureDetector(
                      onTapDown: (_) => _tap(d),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.only(topLeft: Radius.circular(22), topRight: Radius.circular(22), bottomLeft: Radius.circular(22), bottomRight: Radius.circular(6)),
                          gradient: const LinearGradient(colors: [Color(0xFFFFD36B), Color(0xFFFF6A1F), Color(0xFFB8260E)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                          boxShadow: const [BoxShadow(color: Color(0xAAFF6A1F), blurRadius: 14)],
                        ),
                        child: Text(d.w.en, textDirection: TextDirection.ltr, style: SxText.label.copyWith(color: const Color(0xFF2A0A02), fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
              ]);
            }),
          ),
        ]),
      );
}

// ============================================================ FocusPage
class FocusPage extends StatefulWidget {
  final UniWorld world;
  final String title;
  const FocusPage({super.key, required this.world, this.title = 'تمرکز'});
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  int minutes = 25;
  int left = 25 * 60;
  Timer? _t;
  bool running = false;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (running) {
      _t?.cancel();
      setState(() => running = false);
      return;
    }
    setState(() => running = true);
    _t = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;
      setState(() => left--);
      if (left <= 0) {
        _t?.cancel();
        await Store.addXp(minutes, skill: skillOf(widget.world.id));
        if (!mounted) return;
        await showSxReward(context, xp: minutes, title: 'جلسه‌ی تمرکز تمام شد', sub: '${faNum(minutes)} دقیقه بدون حواس‌پرتی');
        if (mounted) Navigator.of(context).pop(true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = minutes * 60;
    final mm = faNum((left ~/ 60).toString().padLeft(2, '0')), ss = faNum((left % 60).toString().padLeft(2, '0'));
    return ExerciseScaffold(
      world: widget.world.id,
      title: widget.title,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const SizedBox(height: 12),
        Center(
          child: GoldRing(1 - left / total, size: 230, stroke: 8, child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$mm:$ss', textDirection: TextDirection.ltr, style: SxText.display.copyWith(fontSize: 44)),
            Text(running ? 'در حال تمرکز…' : 'آماده', style: SxText.caption),
          ])),
        ),
        const SizedBox(height: 18),
        Center(child: GlassPill('اتاق مطالعه ۱/۶ · ${faNum(minutes)} دقیقه', emoji: '👥')),
        const SizedBox(height: 14),
        if (!running)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final m in const [10, 25, 45])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text('${faNum(m)} دقیقه'),
                  selected: minutes == m,
                  onSelected: (_) => setState(() {
                    minutes = m;
                    left = m * 60;
                  }),
                ),
              ),
          ]),
        const SizedBox(height: 18),
        GoldButton(running ? 'مکث' : 'شروع', icon: running ? Icons.pause_rounded : Icons.play_arrow_rounded, onTap: _toggle),
      ]),
    );
  }
}

// ============================================================ CapsulePage (time capsule)
class CapsulePage extends StatefulWidget {
  final UniWorld world;
  const CapsulePage({super.key, required this.world});
  @override
  State<CapsulePage> createState() => _CapsulePageState();
}

class _CapsulePageState extends State<CapsulePage> {
  final ctrl = TextEditingController();
  int days = 30;
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = Store.today();
    final mine = Uni.capsules.where((c) => c.world == widget.world.id).toList();
    return ExerciseScaffold(
      world: widget.world.id,
      title: 'کپسول زمان · ${widget.world.bodyFa}',
      bottom: GoldButton('دفن کپسول', icon: Icons.lock_clock_rounded, onTap: () async {
        if (ctrl.text.trim().length < 3) {
          toast(context, 'چند کلمه برای خودِ آینده‌ات بنویس.');
          return;
        }
        Uni.addCapsule(widget.world.id, ctrl.text.trim(), days);
        await Store.addXp(5, skill: 'writing');
        if (context.mounted) Navigator.of(context).pop(true);
      }),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Glass(
          blur: true,
          radius: 22,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('برای خودِ آینده‌ات (به انگلیسی) بنویس؛ کپسول بعد از مدتی باز می‌شود.', style: SxText.body),
            const SizedBox(height: 10),
            Directionality(textDirection: TextDirection.ltr, child: TextField(controller: ctrl, minLines: 3, maxLines: 6, decoration: const InputDecoration(hintText: 'Dear future me…'))),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final d in const [7, 30, 90]) ChoiceChip(label: Text('${faNum(d)} روز'), selected: days == d, onSelected: (_) => setState(() => days = d)),
            ]),
          ]),
        ),
        if (mine.isNotEmpty) const SxLabel('کپسول‌های این جهان'),
        for (final c in mine)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass(
              radius: SxRadius.small,
              child: Row(children: [
                Text(c.opensDay <= today ? '📜' : '🔒', style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: c.opensDay <= today
                      ? Text(c.text, textDirection: TextDirection.ltr, style: SxText.body)
                      : Text('کپسول زمان · ${faNum(c.opensDay - today)} روز تا باز شدن', style: SxText.label),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ============================================================ sheets (T-Sheet)
Future<bool> showFactSheet(BuildContext context, UniWorld w) async {
  final day = Store.today();
  final wonder = w.wonders[day % w.wonders.length];
  final body = Cosmos.body(w.bodyId);
  final facts = body.facts.take(4).toList();
  var heard = false;
  await showSxSheet<void>(context, builder: (ctx) => ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
        Text('دانستنی‌های ${w.bodyFa}', style: SxText.title),
        const SizedBox(height: 10),
        Glass(
          glow: Color(w.glow),
          radius: SxRadius.card,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${wonder.emoji} ${wonder.title}', style: SxText.heading.copyWith(color: Color(w.glow))),
            Text(wonder.en, textDirection: TextDirection.ltr, style: SxText.caption),
            const SizedBox(height: 6),
            Text(wonder.desc, style: SxText.body),
            const SizedBox(height: 8),
            GlassButton('شنیدن دانستنی', icon: Icons.volume_up_rounded, onTap: () {
              heard = true;
              Voice.say(wonder.en);
            }),
          ]),
        ),
        const SizedBox(height: 10),
        for (final f in facts)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Glass.flat(radius: SxRadius.small, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Row(children: [
              Expanded(child: Text(f.label, style: SxText.label.copyWith(color: SxColor.soft))),
              Text(f.value, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
            ])),
          ),
        const SizedBox(height: 8),
        Text(w.welEn, textDirection: TextDirection.ltr, style: SxText.heading.copyWith(color: SxColor.goldSoft)),
        Text(w.welFa, style: SxText.caption),
      ]));
  Store.bump('fact_$day');
  await Store.addXp(heard ? 3 : 1);
  return true;
}

Future<bool> showFlagSheet(BuildContext context, UniWorld w) async {
  var planted = false;
  await showSxSheet<void>(context, builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('پرچم فصل روی ${w.bodyFa}', style: SxText.title),
            const SizedBox(height: 8),
            Text(Uni.flagged(w.id) ? 'پرچمت این‌جا افراشته است 🏳️ — هر کس فرود بیاید آن را می‌بیند.' : 'با کاشتن پرچم، این جهان در گذرنامه‌ات طلایی می‌شود و هم‌سفرها می‌دانند تو این‌جا بوده‌ای.', style: SxText.body),
            const SizedBox(height: 14),
            if (!Uni.flagged(w.id))
              GoldButton('کاشتن پرچم', icon: Icons.flag_rounded, onTap: () {
                Uni.plantFlag(w.id);
                planted = true;
                set(() {});
              }),
          ]),
        ),
      ));
  if (planted) await Store.addXp(5);
  return planted || Uni.flagged(w.id);
}

Future<bool> showPostcard(BuildContext context, UniWorld w) async {
  final text = 'Greetings from ${w.bodyEn.toLowerCase().replaceFirstMapped(RegExp(r'^\w'), (m) => m[0]!.toUpperCase())}! ${w.welEn}\n«${w.welFa}» — Shavix';
  var sent = false;
  await showSxSheet<void>(context, builder: (ctx) => ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
        Text('کارت‌پستال ${w.bodyFa}', style: SxText.title),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(fit: StackFit.expand, children: [
              Image(image: Art.small(Art.thumb(w.id)), fit: BoxFit.cover),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)]))),
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(w.bodyEn, textDirection: TextDirection.ltr, style: SxText.planetEn.copyWith(color: Color(w.glow))),
                  Text(w.welEn, textDirection: TextDirection.ltr, style: SxText.label),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        GoldButton('کپی متن کارت‌پستال', icon: Icons.copy_rounded, onTap: () {
          Clipboard.setData(ClipboardData(text: text));
          sent = true;
          toast(ctx, 'متن کارت‌پستال کپی شد؛ برای دوستت بفرست.');
        }),
      ]));
  if (sent) await Store.addXp(3);
  return sent;
}

/// Missions sheet (part of S-11): fuel + 5 daily missions + weekly challenges.
Future<void> showMissionsSheet(BuildContext context) => showSxSheet<void>(context, builder: (ctx) => ValueListenableBuilder<int>(
      valueListenable: Uni.tick,
      builder: (ctx, _, __) {
        final ms = Uni.missions();
        final ch = Uni.challenges();
        return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
          Text('مأموریت‌های امروز', style: SxText.title),
          const SizedBox(height: 10),
          FuelGauge(Uni.fuel, 'سوخت امروز ${faNum(Store.todayXp)}/${faNum(Store.dailyGoal)} XP', length: double.infinity),
          const SizedBox(height: 12),
          for (var i = 0; i < ms.length; i++)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: MissionTile(title: ms[i].title, progress: ms[i].progress, total: ms[i].total, claimed: ms[i].claimed, xp: ms[i].xp, onClaim: () => Uni.claim(i))),
          const SxLabel('چالش‌های هفته'),
          for (var i = 0; i < ch.length; i++)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: MissionTile(title: ch[i].title, progress: ch[i].progress, total: ch[i].total, claimed: ch[i].claimed, xp: ch[i].xp, onClaim: () => Uni.claimChallenge(i))),
          const SizedBox(height: 6),
          Glass(
            glow: SxColor.gold,
            radius: SxRadius.small,
            child: Row(children: [
              const Text('🌠', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(child: Text('رویداد کهکشان امشب ۲۱:۰۰ روی ${Uni.eventHost.bodyFa} · XP دوبرابر', style: SxText.label.copyWith(fontWeight: FontWeight.w700))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: TazTip(text: Uni.missionsDone >= ms.length ? 'همه‌ی مأموریت‌ها انجام شد! فردا دوباره سر بزن.' : 'هر مأموریت سوخت سفینه را پر می‌کند.'),
          ),
        ]);
      },
    ));

class TazTip extends StatelessWidget {
  final String text;
  const TazTip({super.key, required this.text});
  @override
  Widget build(BuildContext context) => Align(alignment: AlignmentDirectional.centerStart, child: CompanionBubble(name: Uni.roverName, text: text, robot: 46));
}
