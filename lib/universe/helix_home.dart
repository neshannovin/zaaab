import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../core/store.dart';
import '../core/voice.dart';
import '../cosmos/cosmos_data.dart';
import '../cosmos/cosmos_render.dart';
import '../cosmos/galaxy_map.dart' show computeWorldStats, WorldStat;
import '../design/glass.dart';
import '../design/nav.dart';
import '../design/tokens.dart';
import '../groups/group_service.dart';
import '../ui/common.dart' show push, toast;
import '../ui/space.dart';
import 'inbox_page.dart';
import 'social.dart';
import 'uni_state.dart';
import 'world_landing.dart';
import 'world_page.dart';
import 'world_play.dart';
import 'worlds_gallery.dart';

// =====================================================================
//  S-01 · «مارپیچ یادگیری» – the home screen of the designs.
//   • a glowing double helix (gold + blue) winding from the top right to
//     the front; planets ride on it, the front one ≈160 dp with a gold
//     progress ring, five more behind it
//   • moons on their planet's orbit (Moon/Earth, Io+Europa/Jupiter,
//     Titan/Saturn), the Sun half-visible on the left edge, deep-sky
//     objects small above the helix
//   • drag / wheel / arrows turn the helix; tap = move 420 ms + land;
//     long-press = glass radial menu
//  Performance: every body is rendered ONCE into a GPU image (sprite) and
//  then only blitted; the deep-space background is a recorded Picture;
//  labels are cached TextPainters; the painter runs at 30 fps when idle
//  and 60 fps only while the helix moves. Nothing rebuilds per frame.
// =====================================================================

const _helix = ['accent', 'speaking', 'vocab', 'writing', 'grammar', 'series', 'skills', 'roleplay', 'placement'];
const _moons = <String, (String, double, double)>{
  // id: (parent, phase, distance factor)
  'tprs': ('vocab', 0.6, 1.75),
  'games': ('grammar', 2.2, 1.65),
  'listening': ('grammar', 4.4, 2.0),
  'reading': ('series', 1.3, 2.35),
};
const _deep = <String, (double, double, double)>{
  // id: (x, y, radius in dp)
  'review': (0.10, 0.185, 7),
  'atlas': (0.28, 0.215, 22),
  'achievements': (0.47, 0.175, 11),
  'labs': (0.66, 0.2, 22),
  'mailbox': (0.90, 0.175, 7),
};

class HelixHome extends StatefulWidget {
  const HelixHome({super.key});
  @override
  State<HelixHome> createState() => _HelixHomeState();
}

class _Hit {
  final String id;
  final Offset c;
  final double r;
  final int helixIndex;
  const _Hit(this.id, this.c, this.r, this.helixIndex);
}

class _HelixHomeState extends State<HelixHome> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  final ValueNotifier<int> frame = ValueNotifier<int>(0);
  final _focus = FocusNode();
  final hits = <_Hit>[];
  final sprites = _Sprites();

  double s = 0; // helix position (index of the front planet, fractional)
  double vel = 0;
  double t = 0;
  Duration _last = Duration.zero;
  int _lastPaintMs = 0;

  // animated move
  double? _from, _to;
  double _animT = 0;
  VoidCallback? _after;

  Map<String, WorldStat> stats = const {};
  bool _covering = false;
  (String, Offset)? _menu;
  int _front = -1;

  @override
  void initState() {
    super.initState();
    final last = Uni.lastWorld;
    final i = last == null ? -1 : _helix.indexOf(last);
    final parent = last == null ? null : _moons[last]?.$1;
    s = (i >= 0 ? i : (parent != null ? _helix.indexOf(parent) : _helix.indexOf('series'))).toDouble();
    stats = computeWorldStats();
    Store.tick.addListener(_statsChanged);
    Uni.tick.addListener(_statsChanged);
    Groups.classes.addListener(_statsChanged);
    Social.counts.addListener(_kick);
    Space.animate.addListener(_kick);
    CosmoTex.ready.addListener(_texReady);
    CosmoTex.prewarm([for (final w in kUni) Cosmos.body(w.bodyId)]);
    Social.refreshCounts();
    _kick();
  }

  void _texReady() {
    sprites.dropMissing();
    frame.value++;
  }

  void _setCover(bool v) {
    if (v == _covering) return;
    _covering = v;
    Space.covered.value += v ? 1 : -1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setCover(TickerMode.of(context));
  }

  @override
  void dispose() {
    _setCover(false);
    Store.tick.removeListener(_statsChanged);
    Uni.tick.removeListener(_statsChanged);
    Groups.classes.removeListener(_statsChanged);
    Social.counts.removeListener(_kick);
    Space.animate.removeListener(_kick);
    CosmoTex.ready.removeListener(_texReady);
    _ticker.dispose();
    frame.dispose();
    _focus.dispose();
    sprites.clear();
    super.dispose();
  }

  void _statsChanged() {
    if (!mounted) return;
    stats = computeWorldStats();
    setState(() {});
    frame.value++;
  }

  bool get _moving => _to != null || vel.abs() > 0.02;

  void _kick() {
    if (!_ticker.isActive && (Space.animate.value || _moving)) {
      _last = Duration.zero;
      _ticker.start();
    }
    frame.value++;
  }

  void _onTick(Duration now) {
    final dt = _last == Duration.zero ? 0.016 : ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (Space.animate.value) t += dt;
    if (_to != null) {
      _animT += dt / (SxMotion.move.inMilliseconds / 1000);
      final p = Curves.easeOutCubic.transform(_animT.clamp(0.0, 1.0));
      s = _from! + (_to! - _from!) * p;
      if (_animT >= 1) {
        s = _to!;
        _to = null;
        final a = _after;
        _after = null;
        a?.call();
      }
    } else if (vel.abs() > 0.02) {
      s += vel * dt;
      vel *= pow(0.02, dt).toDouble();
      if (vel.abs() <= 0.25) {
        vel = 0;
        _snap();
      }
    }
    s = s.clamp(-0.45, _helix.length - 0.55);
    _checkFront();
    final ms = (now.inMicroseconds / 1000).round();
    if (_moving || ms - _lastPaintMs >= 32) {
      _lastPaintMs = ms;
      frame.value++;
    }
    if (!_moving && !Space.animate.value) _ticker.stop();
  }

  void _checkFront() {
    final f = s.round().clamp(0, _helix.length - 1);
    if (f != _front) {
      _front = f;
      // decode the art of the front world in the background → instant landing
      final id = _helix[f];
      Art.precacheWorld(context, id);
      HapticFeedback.selectionClick();
      if (mounted) setState(() {});
    }
  }

  void _moveTo(double target, {VoidCallback? then}) {
    _from = s;
    _to = target.clamp(0, _helix.length - 1).toDouble();
    _animT = 0;
    vel = 0;
    _after = then;
    if (!Space.animate.value) {
      s = _to!;
      _to = null;
      _checkFront();
      frame.value++;
      then?.call();
      return;
    }
    _kick();
  }

  void _snap() => _moveTo(s.roundToDouble());

  // ------------------------------------------------------------ navigation
  void _land(String id) {
    final w = uniWorld(id);
    if (w == null) return;
    setState(() => _menu = null);
    push(context, WorldLanding(world: w));
  }

  void _tap(Offset p) {
    if (_menu != null) {
      setState(() => _menu = null);
      return;
    }
    final h = _hitTest(p);
    if (h == null) return;
    if (h.helixIndex >= 0 && h.helixIndex != s.round()) {
      _moveTo(h.helixIndex.toDouble(), then: () => _land(h.id));
    } else {
      _land(h.id);
    }
  }

  _Hit? _hitTest(Offset p) {
    _Hit? best;
    var bd = 1e9;
    for (final h in hits) {
      final d = (h.c - p).distance - max(h.r, 16.0);
      if (d < 14 && d < bd) {
        bd = d;
        best = h;
      }
    }
    return best;
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowRight) {
      _moveTo(s.round() + 1.0);
    } else if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.arrowLeft) {
      _moveTo(s.round() - 1.0);
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
      _land(_helix[s.round().clamp(0, _helix.length - 1)]);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  double pct(String id) {
    final st = stats[id]?.value ?? 0;
    return (Uni.campsDone(id) / 6 * 0.6 + st.clamp(0.0, 1.0) * 0.4).clamp(0.0, 1.0);
  }

  // ------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    final front = uniWorld(_helix[s.round().clamp(0, _helix.length - 1)])!;
    final firstVisit = !Uni.stamped(front.id);
    final word = Cosmos.wordOfDay(Cosmos.body(front.bodyId));
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final navSpace = wide ? 16.0 : 80.0 + bottomPad;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: SxColor.space0,
        body: LayoutBuilder(builder: (context, cons) {
          final size = Size(cons.maxWidth, cons.maxHeight);
          final r0 = min(size.width * 0.205, size.height * 0.105).clamp(54.0, 120.0);
          final frontC = Offset(size.width * 0.45, size.height * 0.56);
          return Stack(children: [
            Positioned.fill(
              child: Focus(
                focusNode: _focus,
                autofocus: true,
                onKeyEvent: _key,
                child: Listener(
                  onPointerSignal: (e) {
                    if (e is PointerScrollEvent) _moveTo(s.round() + (e.scrollDelta.dy > 0 ? 1.0 : -1.0));
                  },
                  onPointerDown: (_) {
                    if (!_focus.hasFocus) _focus.requestFocus();
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _tap(d.localPosition),
                    onLongPressStart: (d) {
                      final h = _hitTest(d.localPosition);
                      if (h != null) {
                        HapticFeedback.mediumImpact();
                        setState(() => _menu = (h.id, d.localPosition));
                      }
                    },
                    onPanStart: (_) {
                      _to = null;
                      vel = 0;
                    },
                    onPanUpdate: (d) {
                      s -= (d.delta.dy + d.delta.dx * 0.35) / (size.height * 0.11);
                      s = s.clamp(-0.45, _helix.length - 0.55);
                      _checkFront();
                      frame.value++;
                    },
                    onPanEnd: (d) {
                      vel = -d.velocity.pixelsPerSecond.dy / (size.height * 0.11);
                      if (vel.abs() < 0.6) {
                        vel = 0;
                        _snap();
                      } else {
                        _kick();
                      }
                    },
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _HelixPainter(this, r0, frontC, repaint: frame),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // header
            Positioned(left: 0, right: 0, top: 0, child: SafeArea(bottom: false, child: _BrandHeader())),
            // word of the day (right-middle) – a comet passes through it
            PositionedDirectional(
              start: 10,
              top: size.height * 0.60,
              width: min(150.0, size.width * 0.31),
              child: Glass(
                blur: true,
                radius: SxRadius.small,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                onTap: () => Voice.say(word.en),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('واژه‌ی روز', style: SxText.caption.copyWith(color: SxColor.goldSoft)),
                  Text(word.en, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.heading.copyWith(fontSize: 16)),
                  Text(word.fa, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.caption),
                ]),
              ),
            ),
            // start card next to the front planet
            PositionedDirectional(
              end: 10,
              top: frontC.dy + r0 * 0.62,
              width: min(200.0, size.width * 0.44),
              child: Glass(
                blur: true,
                radius: SxRadius.card,
                glow: Color(front.glow),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  Text('سفرت را از این‌جا شروع کن', style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('${front.bodyFa} · ${front.fa}', maxLines: 1, style: SxText.caption.copyWith(color: Color(front.glow))),
                  const SizedBox(height: 8),
                  GoldButton(firstVisit ? 'فرود' : 'ورود', icon: Icons.rocket_launch_rounded, height: 38, onTap: () => _land(front.id)),
                ]),
              ),
            ),
            // bottom: chips + hint
            Positioned(
              left: 12,
              right: 12,
              bottom: navSpace,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ValueListenableBuilder<int>(
                    valueListenable: Uni.tick,
                    builder: (context, _, __) => Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Expanded(child: ChipCard('🏆', 'چالش‌ها', '${faNum(Uni.challengesActive)} فعال', onTap: () => showMissionsSheet(context))),
                        const SizedBox(width: 6),
                        Expanded(child: ChipCard('🎯', 'مأموریت‌های روزانه', '${faNum(Uni.missionsDone)}/۵', onTap: () => showMissionsSheet(context))),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ChipCard('🌠', 'رویدادهای کهکشان', Uni.eventSoon ? 'الان روی ${Uni.eventHost.bodyFa}' : '${faNum(Uni.eventHoursLeft)} ساعت دیگر', badge: Uni.eventSoon ? 1 : 0, onTap: () {
                            if (Uni.eventSoon) {
                              _land(Uni.eventHost.id);
                            } else {
                              toast(context, 'رویداد امشب ساعت ۲۱:۰۰ روی ${Uni.eventHost.bodyFa} (${Uni.eventHost.fa}) · XP دوبرابر');
                            }
                          }),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      const HintBar('برای گشتن در کهکشان بکش 🚀 و مهارت‌های بیشتری پیدا کن'),
                    ]),
                  ),
                ),
              ),
            ),
            if (_menu != null) _radialMenu(context, _menu!.$1, _menu!.$2, size),
          ]);
        }),
      ),
    );
  }

  Widget _radialMenu(BuildContext context, String id, Offset at, Size size) {
    final w = uniWorld(id)!;
    final c = Offset(at.dx.clamp(90.0, size.width - 90), at.dy.clamp(140.0, size.height - 200));
    final items = <(IconData, String, VoidCallback)>[
      (Icons.rocket_launch_rounded, 'ورود', () => _land(id)),
      (Icons.bolt_rounded, 'درس سریع', () {
        setState(() => _menu = null);
        runIdea(context, w, 'quiz', title: 'درس سریع');
      }),
      (Icons.groups_rounded, 'چه کسانی این‌جا هستند', () {
        setState(() => _menu = null);
        push(context, WorldPage(world: w));
      }),
      (Icons.person_add_alt_1_rounded, 'دعوت دوست', () {
        setState(() => _menu = null);
        Clipboard.setData(ClipboardData(text: 'بیا با هم روی ${w.bodyFa} (${w.fa}) در Shavix انگلیسی تمرین کنیم! 🚀'));
        toast(context, 'متن دعوت کپی شد؛ برای دوستت بفرست.');
      }),
    ];
    return Positioned.fill(
      child: GestureDetector(
        onTap: () => setState(() => _menu = null),
        child: ColoredBox(
          color: const Color(0x66000000),
          child: Stack(children: [
            Positioned(
              left: c.dx - 40,
              top: c.dy - 40,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Color(w.glow), width: 2), boxShadow: sxGlow(Color(w.glow))),
              ),
            ),
            for (var i = 0; i < items.length; i++)
              Builder(builder: (context) {
                final a = -pi / 2 + i * pi / 2 + pi / 4;
                final p = c + Offset(cos(a), sin(a)) * 92;
                return Positioned(
                  left: p.dx - 55,
                  top: p.dy - 30,
                  width: 110,
                  child: Column(children: [
                    GlassIconButton(items[i].$1, size: 46, tooltip: items[i].$2, onTap: items[i].$3),
                    const SizedBox(height: 3),
                    Text(items[i].$2, textAlign: TextAlign.center, maxLines: 2, style: SxText.micro.copyWith(color: SxColor.ink)),
                  ]),
                );
              }),
          ]),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: Store.tick,
        builder: (context, _, __) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SxTap(
              onTap: () => ShellNav.go(context, 3),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33FFFFFF), border: Border.all(color: SxColor.goldSoft, width: 1.5)),
                child: Center(child: Text(Store.avatar, style: const TextStyle(fontSize: 22))),
              ),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('GALAXY', textDirection: TextDirection.ltr, style: SxText.brand.copyWith(fontSize: 17, letterSpacing: 2)),
              Text('ENGLISH', textDirection: TextDirection.ltr, style: SxText.brand.copyWith(fontSize: 12, letterSpacing: 4, color: SxColor.goldSoft)),
            ]),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Glass(
                blur: true,
                radius: SxRadius.small,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(Store.name.isEmpty ? 'کاوشگر' : Store.name, maxLines: 1, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
                  Text('${faGroup(Store.xp)} ★', style: SxText.caption.copyWith(color: SxColor.gold)),
                ]),
              ),
              const SizedBox(height: 6),
              Row(mainAxisSize: MainAxisSize.min, children: [
                ListenableBuilder(
                  listenable: Listenable.merge([Groups.classes, Groups.requests]),
                  builder: (context, _) => GlassIconButton(Icons.mail_outline_rounded, size: 34, tooltip: 'پیام‌ها و درخواست‌ها', badge: Groups.badge + Store.pendingCount, onTap: () => push(context, const InboxPage())),
                ),
                const SizedBox(width: 6),
                GlassIconButton(Icons.help_outline_rounded, size: 34, tooltip: 'راهنمای کهکشان', onTap: () => push(context, const WorldsGalleryPage())),
              ]),
            ]),
          ]),
        ),
      );
}

// ============================================================ sprites
/// Each body is rendered once (at the front size × device pixel ratio)
/// into a GPU image; afterwards it is only blitted (drawImageRect).
class _Sprites {
  final Map<String, ui.Image> _img = {};
  final Set<String> _fallback = {};
  int budget = 0;

  static double boxOf(Body b) {
    if (b.look.rings) return 2.45;
    switch (b.kind) {
      case BodyKind.star:
        return 3.0;
      case BodyKind.nebula:
      case BodyKind.galaxy:
        return 1.3;
      case BodyKind.blackHole:
        return 2.6;
      default:
        return 1.25;
    }
  }

  ui.Image? get(Body b, double r, double dpr) {
    final have = _img[b.id];
    if (have != null) return have;
    if (budget <= 0) return null;
    final needsTex = b.isSphere && CosmoTex.surface(b) == null;
    if (needsTex) {
      _fallback.add(b.id);
      return null;
    }
    budget--;
    final box = boxOf(b);
    final scale = min(dpr, 2.0);
    final px = (2 * box * r * scale).ceil();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.scale(scale);
    CosmoPaint.body(c, b, Offset(box * r, box * r), r, 0, detail: true, moonPhase: b.id == 'moon' ? Cosmos.moonPhase() : null);
    final pic = rec.endRecording();
    final im = pic.toImageSync(px, px);
    pic.dispose();
    _img[b.id] = im;
    return im;
  }

  void dropMissing() => _fallback.clear();

  void clear() {
    for (final i in _img.values) {
      i.dispose();
    }
    _img.clear();
  }
}

// ============================================================ painter
class _HelixPainter extends CustomPainter {
  final _HelixHomeState st;
  final double r0;
  final Offset frontC;
  _HelixPainter(this.st, this.r0, this.frontC, {super.repaint});

  static ui.Picture? _bg;
  static Size _bgSize = Size.zero;
  static final Map<String, TextPainter> _tp = {};

  static TextPainter _text(String key, String s, TextStyle style, {TextDirection dir = TextDirection.rtl}) {
    return _tp.putIfAbsent(key, () => TextPainter(text: TextSpan(text: s, style: style), textDirection: dir, maxLines: 1)..layout());
  }

  // ---------------- geometry
  double _depth(double u) => u >= 0 ? 1 / (1 + 0.45 * u) : 1 + (-u) * 0.55;
  Offset _pos(double u, Size size) {
    final d = _depth(u);
    u = max(u, -1.5);
    final k = 1 - 1 / (1 + 0.35 * u);
    final y = frontC.dy - size.height * 0.46 * k;
    final x = frontC.dx + size.width * 0.36 * k + size.width * 0.2 * sin(u * 1.6) * sqrt(d);
    return Offset(x, y);
  }

  ui.Picture _background(Size size) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final w = size.width, h = size.height;
    c.drawRect(Offset.zero & size, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(w * 0.3, h), const [SxColor.space0, SxColor.space1, Color(0xFF05040C)], const [0, 0.55, 1]));
    const neb = [(0.85, 0.18, 0.55, Color(0x3348307A)), (0.12, 0.62, 0.6, Color(0x2A1F4D8A)), (0.7, 0.78, 0.5, Color(0x22702A55)), (0.35, 0.3, 0.45, Color(0x1F2A5B8A))];
    for (final n in neb) {
      final o = Offset(w * n.$1, h * n.$2);
      final rr = max(w, h) * n.$3;
      c.drawCircle(o, rr, Paint()..shader = ui.Gradient.radial(o, rr, [n.$4, n.$4.withAlpha(0)]));
    }
    // small spiral galaxy, top-left
    final g = Offset(w * 0.16, h * 0.15);
    c.save();
    c.translate(g.dx, g.dy);
    c.rotate(-0.5);
    c.scale(1, 0.42);
    c.drawCircle(Offset.zero, 34, Paint()..shader = ui.Gradient.radial(Offset.zero, 34, const [Color(0xCCFFF0D0), Color(0x55B9A8FF), Color(0x00B9A8FF)], const [0, 0.35, 1]));
    c.restore();
    final r = Random(7);
    for (var i = 0; i < 260; i++) {
      final p = Offset(r.nextDouble() * w, r.nextDouble() * h);
      final b = r.nextDouble();
      final col = [Colors.white, const Color(0xFFCFE0FF), const Color(0xFFFFE6C8)][r.nextInt(3)];
      c.drawCircle(p, 0.4 + b * b * 1.6, Paint()..color = col.withAlpha((60 + 190 * b).round()));
    }
    return rec.endRecording();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = st.t;
    final s = st.s;
    final w = size.width, h = size.height;
    final dpr = ui.PlatformDispatcher.instance.views.isEmpty ? 2.0 : ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    st.hits.clear();
    st.sprites.budget = 2; // at most two new sprites per frame → no jank

    if (_bg == null || _bgSize != size) {
      _bg?.dispose();
      _bg = _background(size);
      _bgSize = size;
    }
    // parallax: the background slides slightly with the helix
    canvas.save();
    canvas.translate(0, (s * 6) % 12 - 6);
    canvas.drawPicture(_bg!);
    canvas.restore();

    // ---- the Sun, half visible on the left edge
    final sunBody = Cosmos.body('sun');
    final sunR = w * 0.2;
    final sunC = Offset(-sunR * 0.35, h * 0.46);
    canvas.drawCircle(sunC, sunR * 2.6, Paint()..shader = ui.Gradient.radial(sunC, sunR * 2.6, [const Color(0x66FFB547), const Color(0x14FF8A1E), const Color(0x00FF8A1E)], const [0, 0.4, 1]));
    _body(canvas, sunBody, sunC, sunR, dpr, 1);
    st.hits.add(_Hit('classes', sunC + Offset(sunR * 0.5, 0), sunR * 0.7, -1));
    _label(canvas, 'classes', Offset(6, sunC.dy + sunR + 10), 0.8, size, <Rect>[]);

    // ---- deep-sky objects above the helix
    final placed = <Rect>[];
    for (final e in _deep.entries) {
      final b = Cosmos.body(uniWorld(e.key)!.bodyId);
      final c = Offset(w * e.value.$1, h * e.value.$2);
      final rr = e.value.$3 * (w / 390).clamp(0.9, 1.4);
      _body(canvas, b, c, rr, dpr, 0.95);
      st.hits.add(_Hit(e.key, c, max(rr, 14.0), -1));
      final tp = _text('deep_${e.key}', uniWorld(e.key)!.bodyEn, SxText.micro.copyWith(color: SxColor.soft, letterSpacing: 0.8), dir: TextDirection.ltr);
      final at = Offset(c.dx - tp.width / 2, c.dy + max(rr, 8.0) + 3);
      tp.paint(canvas, at);
      placed.add(at & tp.size);
    }

    // ---- the double helix
    _strands(canvas, size, s, t);

    // ---- planets, far → near
    final order = <int>[];
    for (var i = 0; i < _helix.length; i++) {
      final u = i - s;
      if (u > -1.0 && u < 6.5) order.add(i);
    }
    order.sort((a, b) => (b - s).compareTo(a - s));
    final frontIdx = s.round();
    // labels are placed near → far so the closest wins
    final labelQueue = <(String, Offset, double, double)>[];
    for (final i in order) {
      final id = _helix[i];
      final world = uniWorld(id)!;
      final u = i - s;
      final d = _depth(u);
      final c = _pos(u, size);
      final alpha = u < 0 ? (1 + u).clamp(0.0, 1.0) : (u > 5.5 ? (6.5 - u).clamp(0.0, 1.0) : 1.0);
      final b = Cosmos.body(world.bodyId);
      final rr = r0 * d * (u < 0.5 ? 1.0 : _sizeOf(id));
      // event pill / storm
      if (Uni.stormy == id) _storm(canvas, c, rr, t);
      _body(canvas, b, c, rr, dpr, alpha);
      // gold progress ring on the front planet
      if (i == frontIdx) {
        final ring = Rect.fromCircle(center: c, radius: rr * 1.13);
        canvas.drawArc(ring, 0, 2 * pi, false, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x1FFFFFFF));
        final p = st.pct(id);
        canvas.drawArc(ring, -pi / 2, 2 * pi * max(0.02, p), false, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = SxColor.gold);
      }
      // orbit labels (3 first camps) on the front planet and the next two
      if (u >= -0.3 && u < 2.5 && alpha > 0.3) _orbit(canvas, world, c, rr, t, (i - frontIdx).abs() == 0, alpha);
      // moons on their planet's orbit
      for (final m in _moons.entries) {
        if (m.value.$1 != id) continue;
        final a = m.value.$2 + t * 0.22;
        final mc = c + Offset(cos(a) * rr * m.value.$3, sin(a) * rr * m.value.$3 * 0.32);
        final mr = max(5.0, rr * 0.24);
        _body(canvas, Cosmos.body(uniWorld(m.key)!.bodyId), mc, mr, dpr, alpha);
        st.hits.add(_Hit(m.key, mc, mr, -1));
        if (d > 0.5) labelQueue.add((m.key, mc + Offset(0, mr + 2), 0.62, alpha));
      }
      st.hits.add(_Hit(id, c, rr, i));
      labelQueue.add((id, Offset(c.dx + rr * 0.72, c.dy - rr * 0.95), i == frontIdx ? 1.0 : (0.55 + 0.4 * d), alpha));
    }
    // labels near → far with overlap avoidance (G-13)
    labelQueue.sort((a, b) => b.$3.compareTo(a.$3));
    for (final l in labelQueue) {
      if (l.$4 < 0.25) continue;
      _label(canvas, l.$1, l.$2, l.$3, size, placed);
    }

    // ---- comet through the word card (every 14 s)
    final cp = (t % 14) / 14;
    if (cp < 0.18) {
      final q = cp / 0.18;
      final head = Offset(w * (1.05 - 0.5 * q), h * (0.30 + 0.22 * q));
      final tail = head + Offset(w * 0.22, -h * 0.09);
      canvas.drawLine(head, tail, Paint()
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(head, tail, [Colors.white.withAlpha(230), Colors.white.withAlpha(0)]));
      canvas.drawCircle(head, 3, Paint()..color = Colors.white);
    }
  }

  double _sizeOf(String id) => const {'grammar': 1.25, 'series': 1.2, 'skills': 1.0, 'roleplay': 1.0, 'vocab': 0.95, 'speaking': 0.9, 'writing': 0.82, 'accent': 0.7, 'placement': 0.6}[id] ?? 0.9;

  void _body(Canvas canvas, Body b, Offset c, double r, double dpr, double alpha) {
    if (alpha <= 0.01 || r < 1) return;
    final box = _Sprites.boxOf(b);
    final big = b.kind == BodyKind.star ? r : r0 * 1.25;
    final im = st.sprites.get(b, big, dpr);
    final dst = Rect.fromCircle(center: c, radius: box * r);
    if (im != null) {
      canvas.drawImageRect(im, Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()), dst, Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alpha));
    } else {
      if (alpha < 1) canvas.saveLayer(dst, Paint()..color = Color.fromRGBO(255, 255, 255, alpha));
      CosmoPaint.body(canvas, b, c, r, st.t, detail: false);
      if (alpha < 1) canvas.restore();
    }
  }

  void _strands(Canvas canvas, Size size, double s, double t) {
    const step = 0.06;
    for (var k = 0; k < 2; k++) {
      final col = k == 0 ? SxColor.gold : SxColor.blueHelix;
      Offset? prev;
      for (var u = -0.7; u <= 6.6; u += step) {
        final c = _pos(u, size);
        final c2 = _pos(u + 0.01, size);
        final tan = c2 - c;
        final len = tan.distance;
        final nrm = len == 0 ? const Offset(1, 0) : Offset(-tan.dy / len, tan.dx / len);
        final d = _depth(u).clamp(0.0, 1.6);
        final amp = r0 * 1.4 * d;
        final p = c + nrm * amp * sin(u * pi + pi / 2 + k * pi + t * 0.25);
        if (prev != null) {
          final fade = u < 0 ? (1 + u / 0.7).clamp(0.0, 1.0) : (u > 5.6 ? (6.6 - u).clamp(0.0, 1.0) : 1.0);
          final a = (fade * (0.35 + 0.65 * min(1.0, d))).clamp(0.0, 1.0);
          final wdt = 0.8 + 3.0 * min(1.3, d);
          canvas.drawLine(prev, p, Paint()
            ..strokeWidth = wdt * 4
            ..strokeCap = StrokeCap.round
            ..color = col.withAlpha((28 * a).round()));
          canvas.drawLine(prev, p, Paint()
            ..strokeWidth = wdt
            ..strokeCap = StrokeCap.round
            ..color = col.withAlpha((210 * a).round()));
        }
        prev = p;
      }
    }
    // sparkles riding on the helix
    final rnd = Random(3);
    for (var i = 0; i < 36; i++) {
      final u = ((rnd.nextDouble() * 7.4 - 1) + t * 0.05) % 7.4 - 0.9;
      final c = _pos(u, size);
      final d = _depth(u);
      final o = c + Offset(rnd.nextDouble() - 0.5, rnd.nextDouble() - 0.5) * r0 * 2.2 * min(1.0, d);
      final tw = 0.5 + 0.5 * sin(t * 2 + i);
      canvas.drawCircle(o, 0.6 + 1.2 * min(1.0, d), Paint()..color = Colors.white.withAlpha((80 + 150 * tw * min(1.0, d)).round()));
    }
  }

  void _orbit(Canvas canvas, UniWorld world, Offset c, double r, double t, bool front, double alpha) {
    final rx = r * 1.75, ry = r * 0.42;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.22);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withAlpha((50 * alpha).round()));
    canvas.restore();
    for (var k = 0; k < 3; k++) {
      final a = t * 0.12 + k * 2.09 + world.id.length;
      final local = Offset(cos(a) * rx, sin(a) * ry);
      final rot = Offset(local.dx * cos(-0.22) - local.dy * sin(-0.22), local.dx * sin(-0.22) + local.dy * cos(-0.22));
      final p = c + rot;
      canvas.drawCircle(p, 2.2, Paint()..color = Color(world.glow).withAlpha((220 * alpha).round()));
      if (!front) continue;
      final tp = _text('orb_${world.id}_$k', world.camps[k].title, SxText.micro.copyWith(color: SxColor.ink, fontSize: 9.5));
      final box = Rect.fromLTWH(p.dx - tp.width / 2 - 5, p.dy - 20, tp.width + 10, tp.height + 4);
      canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = const Color(0xA60A0C1C));
      tp.paint(canvas, Offset(box.left + 5, box.top + 2));
    }
  }

  void _storm(Canvas canvas, Offset c, double r, double t) {
    if ((t * 1.7) % 3 > 0.5) return;
    final rnd = Random((t * 3).floor());
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xCC8FB8FF);
    for (var k = 0; k < 2; k++) {
      final a0 = rnd.nextDouble() * 2 * pi;
      final path = Path()..moveTo(c.dx + cos(a0) * r * 1.15, c.dy + sin(a0) * r * 1.15);
      for (var j = 1; j < 6; j++) {
        final a = a0 + j * 0.18;
        final rr = r * (1.15 + (rnd.nextDouble() - 0.5) * 0.2);
        path.lineTo(c.dx + cos(a) * rr, c.dy + sin(a) * rr);
      }
      canvas.drawPath(path, p);
    }
  }

  void _label(Canvas canvas, String id, Offset at, double scale, Size size, List<Rect> placed) {
    final world = uniWorld(id)!;
    final glow = Color(world.glow);
    final front = scale >= 0.99;
    final en = _text('en_${id}_$front', world.bodyEn, SxText.planetEn.copyWith(fontSize: front ? 15 : 11.5, shadows: const [Shadow(color: Colors.black, blurRadius: 6)]), dir: TextDirection.ltr);
    final fa = _text('fa_${id}_$front', world.fa, SxText.heading.copyWith(fontSize: front ? 15 : 11.5, color: glow, shadows: const [Shadow(color: Colors.black, blurRadius: 6)]));
    final pctV = st.pct(id);
    final pctT = _text('pct_${id}_${(pctV * 100).round()}', '${faNum((pctV * 100).round())}٪', SxText.micro.copyWith(color: SxColor.ink));
    final cnt = Social.online ? (Social.counts.value[id] ?? 0) : 0;
    final cntT = cnt > 0 ? _text('cnt_${id}_$cnt', '${faNum(cnt)} نفر این‌جا', SxText.micro.copyWith(color: SxColor.ink)) : null;
    final event = Uni.eventHost.id == id;
    final evT = event ? _text('ev', 'آزمون گروهی ۲۱:۰۰', SxText.micro.copyWith(color: SxColor.goldInk)) : null;
    final wdt = [en.width, fa.width, pctT.width + 14 + (cntT == null ? 0 : cntT.width + 24)].reduce(max);
    final hgt = en.height + fa.height + pctT.height + 8 + (evT == null ? 0 : evT.height + 8);
    var x = at.dx;
    if (x + wdt > size.width - 6) x = size.width - 6 - wdt;
    if (x < 6) x = 6;
    var y = at.dy - hgt / 2;
    var rect = Rect.fromLTWH(x, y, wdt, hgt);
    for (var tries = 0; tries < 3 && placed.any((p) => p.overlaps(rect)); tries++) {
      y += 14;
      rect = Rect.fromLTWH(x, y, wdt, hgt);
    }
    if (placed.any((p) => p.overlaps(rect))) return; // hide rather than overlap
    placed.add(rect);
    en.paint(canvas, Offset(x, y));
    fa.paint(canvas, Offset(x, y + en.height));
    var py = y + en.height + fa.height + 3;
    // percent pill
    final pr = Rect.fromLTWH(x, py, pctT.width + 12, pctT.height + 3);
    canvas.drawRRect(RRect.fromRectAndRadius(pr, const Radius.circular(8)), Paint()..color = const Color(0x8C0E1220));
    canvas.drawRRect(RRect.fromRectAndRadius(pr, const Radius.circular(8)), Paint()
      ..style = PaintingStyle.stroke
      ..color = glow.withAlpha(90));
    pctT.paint(canvas, Offset(pr.left + 6, pr.top + 1.5));
    if (cntT != null) {
      final cr = Rect.fromLTWH(pr.right + 6, py, cntT.width + 22, cntT.height + 3);
      canvas.drawRRect(RRect.fromRectAndRadius(cr, const Radius.circular(8)), Paint()..color = const Color(0x8C0E1220));
      canvas.drawCircle(Offset(cr.left + 8, cr.center.dy), 3, Paint()..color = SxColor.live);
      cntT.paint(canvas, Offset(cr.left + 15, cr.top + 1.5));
    }
    if (evT != null) {
      py += pctT.height + 8;
      final er = Rect.fromLTWH(x, py, evT.width + 14, evT.height + 4);
      canvas.drawRRect(RRect.fromRectAndRadius(er, const Radius.circular(9)), Paint()..color = SxColor.gold);
      evT.paint(canvas, Offset(er.left + 7, er.top + 2));
    }
  }

  @override
  bool shouldRepaint(covariant _HelixPainter old) => old.r0 != r0 || old.frontC != frontC;
}
