import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../core/cloud.dart';
import '../core/store.dart';
import '../core/voice.dart';
import '../design/figures.dart';
import '../design/glass.dart';
import '../design/nav.dart';
import '../design/tokens.dart';
import '../groups/group_ui.dart';
import '../ui/auth_ui.dart';
import '../ui/common.dart' show push, toast;
import '../ui/space.dart';
import 'passport_page.dart';
import 'social.dart';
import 'uni_state.dart';
import 'world_fx.dart';
import 'world_landing.dart';
import 'world_play.dart';
import 'worlds_gallery.dart';
import 'wormhole_page.dart';

/// S-05 · the surface of a world (the base of all 19).
class WorldPage extends StatefulWidget {
  final UniWorld world;
  final bool arrive;
  const WorldPage({super.key, required this.world, this.arrive = false});
  @override
  State<WorldPage> createState() => _WorldPageState();
}

class _WorldPageState extends State<WorldPage> with SingleTickerProviderStateMixin {
  UniWorld get w => widget.world;
  List<Traveller> travellers = const [];
  Traveller? _pop;
  late final AnimationController _stamp = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  double _pan = 0;
  bool _covering = false;

  @override
  void initState() {
    super.initState();
    Uni.ambient.value = w.id;
    _cover(true);
    Uni.tick.addListener(_refresh);
    if (widget.arrive && Space.animate.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _stamp.forward());
    }
    _social();
  }

  void _cover(bool v) {
    if (v == _covering) return;
    _covering = v;
    Space.covered.value += v ? 1 : -1;
  }

  Future<void> _social() async {
    if (!Social.online) return;
    unawaited(Social.enter(w.id));
    unawaited(Social.refreshCounts());
    final l = await Social.here(w.id);
    if (mounted) setState(() => travellers = l.take(6).toList());
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _cover(false);
    Uni.tick.removeListener(_refresh);
    if (Uni.ambient.value == w.id) Uni.ambient.value = null;
    Social.leave();
    _stamp.dispose();
    super.dispose();
  }

  Future<void> _camp(int i) async {
    final c = w.camps[i];
    await runIdea(context, w, c.engine, camp: i, title: c.title);
    Uni.ambient.value = w.id;
  }

  void _sheet([int tab = 0]) {
    showSxSheet<void>(context, maxHeight: 0.86, builder: (ctx) => _WorldSheet(world: w, initial: tab, travellers: travellers, onRun: (engine, title, camp) async {
          Navigator.of(ctx).pop();
          await runIdea(context, w, engine, camp: camp, title: title);
          Uni.ambient.value = w.id;
        }, onFly: (x) {
          Navigator.of(ctx).pop();
          Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => WorldLanding(world: x)));
        }));
  }

  /// Camp position on screen (blueprint coordinates mapped into the band
  /// between the horizon and the hint bar).
  Offset _spot(UniCamp c, Size s, double bottom) {
    final top = s.height * max(0.40, w.horizonF - 0.02);
    final yb = s.height - bottom;
    final y = top + ((c.y - 0.5) / 0.4).clamp(0.0, 1.0) * (yb - top);
    return Offset(c.x * s.width, y);
  }

  @override
  Widget build(BuildContext context) {
    final glow = Color(w.glow);
    final cur = Uni.currentCamp(w.id);
    final done = Uni.campsDone(w.id);
    final count = Social.counts.value[w.id] ?? 0;
    final storm = Uni.stormy == w.id;
    final eventHere = Uni.eventHost.id == w.id && Uni.eventSoon;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: SxColor.space0,
        body: LayoutBuilder(builder: (context, cons) {
          final size = Size(cons.maxWidth, cons.maxHeight);
          final safeB = MediaQuery.paddingOf(context).bottom;
          final bottom = 150.0 + safeB;
          final sc = (size.width / 390).clamp(0.85, 1.35);
          final pts = [for (final c in w.camps) _spot(c, size, bottom)];
          final order = List<int>.generate(6, (i) => i)..sort((a, b) => pts[a].dy.compareTo(pts[b].dy));
          return GestureDetector(
            onHorizontalDragUpdate: (d) => setState(() => _pan = (_pan + d.delta.dx * 0.25).clamp(-14.0, 14.0)),
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) < -300) _sheet();
            },
            onTap: () {
              if (_pop != null) setState(() => _pop = null);
            },
            child: Stack(children: [
              // 1 · art (decoded at screen size, cached layer)
              Positioned(
                left: -16 + _pan,
                right: -16 - _pan,
                top: 0,
                bottom: 0,
                child: RepaintBoundary(child: Image(image: Art.full(context, Art.world(w.id)), fit: BoxFit.cover, gaplessPlayback: true, filterQuality: FilterQuality.medium)),
              ),
              // top & bottom scrims for legibility
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0xAA000000)], stops: [0, 0.2, 0.7, 1]),
                    ),
                  ),
                ),
              ),
              // 2 · live fx
              Positioned.fill(child: WorldFxLayer(world: w, tide: eventHere && w.floating)),
              if (storm) const Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Color(0x1A3A5BFF)))),
              // 3 · footprint trail
              Positioned.fill(child: FootprintTrail(points: pts, current: cur, glow: glow)),
              // 4 · camps (back to front)
              for (final i in order)
                Positioned(
                  left: pts[i].dx,
                  top: pts[i].dy,
                  child: FractionalTranslation(
                    translation: const Offset(-0.5, -0.62),
                    child: CampDome(
                      emoji: w.camps[i].emoji,
                      line1: 'درس ${faNum(i + 1)}:',
                      line2: w.camps[i].title,
                      glow: glow,
                      scale: w.camps[i].s * sc,
                      current: i == cur && done < 6,
                      done: Uni.campDone(w.id, i),
                      floating: w.floating,
                      onTap: () => _camp(i),
                    ),
                  ),
                ),
              // 5 · me + fellow travellers
              Positioned(
                left: (pts[cur].dx + 46 * sc).clamp(8.0, size.width - 50),
                top: pts[cur].dy - 30 * sc,
                child: Astronaut(height: 46 * sc, suit: Uni.suit, avatar: Store.avatar, waving: widget.arrive),
              ),
              for (var k = 0; k < travellers.length; k++)
                Builder(builder: (context) {
                  final t = travellers[k];
                  final p = pts[(k * 2 + 1) % 6];
                  final x = (p.dx + (k.isEven ? -58 : 52) * sc).clamp(8.0, size.width - 60);
                  return Positioned(
                    left: x,
                    top: p.dy - 34 * sc,
                    child: GestureDetector(
                      onTap: () => setState(() => _pop = t),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: const Color(0xA60A0C1C), borderRadius: BorderRadius.circular(8)),
                          child: Text(t.name, maxLines: 1, style: SxText.micro.copyWith(color: SxColor.ink)),
                        ),
                        Astronaut(height: 40 * sc, suit: t.suit, avatar: t.avatar),
                      ]),
                    ),
                  );
                }),
              // 6 · flag
              if (Uni.flagged(w.id))
                Positioned(left: pts[0].dx - 64 * sc, top: pts[0].dy - 52 * sc, child: const IgnorePointer(child: Text('🏳️', style: TextStyle(fontSize: 26)))),
              // wormhole gate at the horizon next to the last camp
              if (w.worm.isNotEmpty && uniWorld(w.worm) != null)
                Positioned(
                  left: (pts[5].dx + (pts[5].dx > size.width / 2 ? 54 : -94) * sc).clamp(6.0, size.width - 60),
                  top: pts[5].dy - 70 * sc,
                  child: Semantics(
                    button: true,
                    label: 'کرم‌چاله به ${uniWorld(w.worm)!.fa}',
                    child: SxTap(
                      onTap: () => push(context, WormholePage(from: w, to: uniWorld(w.worm)!)),
                      child: Column(children: [
                        Container(
                          width: 44 * sc,
                          height: 44 * sc,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(colors: [Colors.black, const Color(0xFF3A6BFF).withAlpha(200), const Color(0x007FC8FF)], stops: const [0.25, 0.6, 1]),
                            border: Border.all(color: const Color(0xAA9FD8FF)),
                            boxShadow: const [BoxShadow(color: Color(0x887FC8FF), blurRadius: 18)],
                          ),
                        ),
                        Text(uniWorld(w.worm)!.bodyFa, style: SxText.micro.copyWith(color: SxColor.ink)),
                      ]),
                    ),
                  ),
                ),
              // 7 · companion
              Positioned(
                left: 12,
                bottom: bottom - 46,
                child: CompanionBubble(
                  name: Uni.roverName,
                  pose: done >= 3 ? TazPose.happy : TazPose.stand,
                  robot: 52,
                  text: done >= 6 ? 'همه‌ی کمپ‌های ${w.bodyFa} را تمام کردی! 🌟' : (done >= 3 ? 'واحد ۱ را تمام کردی؛ حالا واحد ۲' : (done == 0 ? w.welFa : 'بعدی: ${w.camps[cur].title}')),
                  onTap: () => Voice.say(w.welEn),
                ),
              ),
              // traveller popover (C12)
              if (_pop != null) Positioned(left: 16, right: 16, top: size.height * 0.30, child: Center(child: _TravellerPopover(t: _pop!, onClose: () => setState(() => _pop = null)))),
              // top bar
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: SafeArea(
                  bottom: false,
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Row(children: [
                        const SxBack(),
                        const SizedBox(width: 10),
                        WorldTitle(w.bodyEn, w.fa, glow, pct: done / 6),
                        const Spacer(),
                        GoldRing(done / 6, size: 40, child: Text('${faNum(done)}/۶', style: SxText.micro.copyWith(color: SxColor.ink))),
                        const SizedBox(width: 8),
                        GlassIconButton(Icons.public_rounded, tooltip: 'همه‌ی جهان‌ها', onTap: () => push(context, const WorldsGalleryPage())),
                      ]),
                    ),
                    const SizedBox(height: 8),
                    if (Social.online && count > 0) GlassPill('${faNum(count)} نفر الان روی ${w.bodyFa}‌اند', dot: SxColor.live),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 34,
                      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                        if (Uni.eventHost.id == w.id) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: GlassPill('آزمون گروهی ۲۱:۰۰', emoji: '🌠', glow: SxColor.gold)),
                        if (Uni.flagged(w.id)) const Padding(padding: EdgeInsetsDirectional.only(end: 6), child: GlassPill('پرچمت این‌جاست', emoji: '🏳️')),
                        if (Uni.capsules.any((c) => c.world == w.id)) const Padding(padding: EdgeInsetsDirectional.only(end: 6), child: GlassPill('کپسول زمان', emoji: '💌')),
                        if (storm) const Padding(padding: EdgeInsetsDirectional.only(end: 6), child: GlassPill('توفان: مدتی سر نزدی', emoji: '⛈️', dot: SxColor.sky)),
                        if (Uni.stamped(w.id)) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: GlassPill('مهر گذرنامه ${Uni.stampDate(w.id)}', emoji: '🛂')),
                      ]),
                    ),
                    if (eventHere)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: CountdownBanner(
                          target: Uni.eventAt,
                          text: (mmss) => 'آزمونک موج تا $mmss؛ قبل از رسیدن موج جواب بده!',
                          onTap: () => runIdea(context, w, 'event', title: 'رویداد کهکشان'),
                        ),
                      ),
                  ]),
                ),
              ),
              // passport stamp on first arrival
              if (widget.arrive)
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _stamp,
                    builder: (context, _) {
                      final v = _stamp.value;
                      if (v <= 0 || v >= 1) return const SizedBox.shrink();
                      final s = v < 0.25 ? 2.4 - 1.4 * Curves.easeOutBack.transform(v / 0.25) : 1.0;
                      final o = v < 0.8 ? 1.0 : (1 - v) / 0.2;
                      return Center(
                        child: Opacity(opacity: o.clamp(0.0, 1.0), child: Transform.scale(scale: s, child: PassportStamp(en: w.bodyEn, fa: w.fa, glow: glow, stamped: true, date: Uni.stampDate(w.id), size: 150))),
                      );
                    },
                  ),
                ),
              // bottom: hint bar (sheet handle) + nav
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(40, 0, 40, 8),
                    child: HintBar(Uni.unitOf(w.id) == 1 ? 'واحد ۱ · واحد ۲   ▲ فعالیت‌ها، شگفتی‌ها، هم‌سفرها' : 'واحد ۲ · ${faNum(done)}/۶ کمپ   ▲ فعالیت‌ها', handle: true, onTap: _sheet),
                  ),
                  SxNavBar(index: 0, onTap: (i) => ShellNav.go(context, i)),
                ]),
              ),
            ]),
          );
        }),
      ),
    );
  }
}

class _TravellerPopover extends StatelessWidget {
  final Traveller t;
  final VoidCallback onClose;
  const _TravellerPopover({required this.t, required this.onClose});
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Glass(
          strong: true,
          radius: SxRadius.pop,
          padding: const EdgeInsets.all(12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Text(t.avatar, style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.name, style: SxText.heading),
                Text('🔥 ${faNum(t.streak)} روز · ${faGroup(t.wxp)} XP هفته', style: SxText.caption),
              ])),
              IconButton(onPressed: onClose, icon: const Icon(Icons.close_rounded, color: SxColor.soft)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: GlassButton('دست تکان بده', emoji: '👋', expand: true, onTap: () {
                onClose();
                toast(context, 'برای ${t.name} دست تکان دادی 👋');
              })),
              const SizedBox(width: 6),
              Expanded(child: GlassButton('خدمه‌ها', emoji: '👥', expand: true, onTap: () => push(context, const ClassesHome()))),
            ]),
          ]),
        ),
      );
}

/// GlassSheet of a world: فعالیت‌ها (۱۰) · شگفتی‌ها (۱۵) · هم‌سفرها · سفر
class _WorldSheet extends StatelessWidget {
  final UniWorld world;
  final int initial;
  final List<Traveller> travellers;
  final void Function(String engine, String title, int? camp) onRun;
  final void Function(UniWorld to) onFly;
  const _WorldSheet({required this.world, required this.initial, required this.travellers, required this.onRun, required this.onFly});

  @override
  Widget build(BuildContext context) {
    final w = world;
    final glow = Color(w.glow);
    return DefaultTabController(
      length: 4,
      initialIndex: initial,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Row(children: [
            WorldTitle(w.bodyEn, w.fa, glow),
            const Spacer(),
            Text(w.scene, textDirection: TextDirection.ltr, style: SxText.caption),
          ]),
        ),
        TabBar(
          isScrollable: false,
          indicatorColor: SxColor.gold,
          labelColor: SxColor.ink,
          unselectedLabelColor: SxColor.soft,
          dividerColor: SxColor.glassLine,
          labelStyle: SxText.label.copyWith(fontWeight: FontWeight.w700),
          tabs: const [Tab(text: 'فعالیت‌ها'), Tab(text: 'شگفتی‌ها'), Tab(text: 'هم‌سفرها'), Tab(text: 'سفر')],
        ),
        Flexible(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.62,
            child: TabBarView(children: [
              _activities(context),
              _wonders(context),
              _travellers(context),
              _travel(context),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _tile(BuildContext context, String emoji, String title, String sub, bool done, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Glass(
          radius: SxRadius.small,
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
              Text(sub, style: SxText.caption),
            ])),
            if (done) const Icon(Icons.check_circle_rounded, color: SxColor.gold, size: 20) else const Icon(Icons.chevron_left_rounded, color: SxColor.soft),
          ]),
        ),
      );

  Widget _activities(BuildContext context) {
    final w = world;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
      for (var i = 0; i < w.camps.length; i++) _tile(context, w.camps[i].emoji, w.camps[i].title, 'کمپ ${faNum(i + 1)} · ${engineFa(w.camps[i].engine)}', Uni.campDone(w.id, i), () => onRun(w.camps[i].engine, w.camps[i].title, i)),
      const SxLabel('فعالیت‌های بیشتر'),
      for (final a in w.acts)
        _tile(context, a.emoji, a.title, engineFa(a.engine), false, () => onRun(a.engine, a.title, null)),
    ]);
  }

  Widget _wonders(BuildContext context) {
    final w = world;
    final pins = Uni.pins;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 190, mainAxisExtent: 118, crossAxisSpacing: 8, mainAxisSpacing: 8),
        itemCount: w.wonders.length,
        itemBuilder: (context, i) {
          final x = w.wonders[i];
          return Glass(
            radius: SxRadius.small,
            padding: const EdgeInsets.all(10),
            onTap: () => showSxSheet<void>(context, builder: (ctx) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${x.emoji} ${x.title}', style: SxText.title),
                    Text(x.en, textDirection: TextDirection.ltr, style: SxText.caption),
                    const SizedBox(height: 8),
                    Text(x.desc, style: SxText.body),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: GlassButton('بشنو', icon: Icons.volume_up_rounded, expand: true, onTap: () => Voice.say(x.en))),
                      const SizedBox(width: 8),
                      Expanded(child: GlassButton(pins.contains(x.fx) ? 'برداشتن سنجاق' : 'همیشه روشن', icon: Icons.push_pin_rounded, expand: true, onTap: () {
                        Uni.togglePin(x.fx);
                        Navigator.of(ctx).pop();
                      })),
                    ]),
                  ]),
                )),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(x.emoji, style: const TextStyle(fontSize: 20)),
                const Spacer(),
                if (pins.contains(x.fx)) const Icon(Icons.push_pin_rounded, size: 14, color: SxColor.gold),
              ]),
              const SizedBox(height: 4),
              Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
              Text(x.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: SxText.caption),
            ]),
          );
        },
      ),
      const SxLabel('نماهای دیدنی'),
      Row(children: [
        for (var v = 0; v < w.views.length; v++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SxTap(
                onTap: () => push(context, ViewModePage(world: w, view: v)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(SxRadius.small),
                  child: AspectRatio(
                    aspectRatio: 0.8,
                    child: Stack(fit: StackFit.expand, children: [
                      Image(image: Art.small(Art.thumb(w.id), width: 300), fit: BoxFit.cover, alignment: Alignment(-0.8 + v * 0.8, -0.3)),
                      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)]))),
                      Positioned(left: 6, right: 6, bottom: 6, child: Text(w.views[v], maxLines: 2, overflow: TextOverflow.ellipsis, style: SxText.micro.copyWith(color: SxColor.ink))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }

  Widget _travellers(BuildContext context) {
    if (!Social.online) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        Glass(
          radius: SxRadius.card,
          child: Column(children: [
            const Text('🧑‍🚀', style: TextStyle(fontSize: 38)),
            const SizedBox(height: 6),
            Text('برای دیدن هم‌سفرها وارد شو', style: SxText.heading),
            const SizedBox(height: 4),
            Text('با حساب Shavix می‌بینی چه کسانی الان روی همین جهان‌اند.', textAlign: TextAlign.center, style: SxText.caption),
            const SizedBox(height: 12),
            GoldButton('ورود به حساب', onTap: () => push(context, const AuthPage())),
          ]),
        ),
      ]);
    }
    return StatefulBuilder(
      builder: (context, set) => ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
        Glass.flat(
          radius: SxRadius.small,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: Social.invisible,
            onChanged: (v) => set(() => Social.invisible = v),
            title: Text('حالت نامرئی', style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
            subtitle: Text('دیگران تو را نمی‌بینند، ولی تو آن‌ها را می‌بینی.', style: SxText.caption),
          ),
        ),
        const SizedBox(height: 10),
        if (travellers.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text('فعلاً هم‌سفری این‌جا نیست؛ دوستت را دعوت کن!', textAlign: TextAlign.center, style: SxText.body.copyWith(color: SxColor.soft))),
        for (final t in travellers)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass(
              radius: SxRadius.small,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                Astronaut(height: 40, suit: t.suit, avatar: t.avatar),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.name, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
                  Text('${faGroup(t.wxp)} XP این هفته', style: SxText.caption),
                ])),
                const Text('👋', style: TextStyle(fontSize: 20)),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        GlassButton('خدمه‌ها و اتاق‌های مطالعه', emoji: '👥', expand: true, onTap: () => push(context, const ClassesHome())),
        if (Cloud.signedIn) const SizedBox(height: 4),
      ]),
    );
  }

  Widget _travel(BuildContext context) {
    final w = world;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
      _tile(context, '🛂', 'گذرنامه‌ی کیهانی ${faNum(Uni.stampCount)}/۱۹', 'مهرها و صورت فلکی دوستان', false, () => push(context, const PassportPage())),
      if (w.worm.isNotEmpty && uniWorld(w.worm) != null) _tile(context, '🌀', 'کرم‌چاله به ${uniWorld(w.worm)!.fa}', 'میان‌بر بین جهان‌های مرتبط', false, () => push(context, WormholePage(from: w, to: uniWorld(w.worm)!))),
      _tile(context, '🪐', 'نمای کلی جهان‌ها', '۱۹ جهان + سفینه‌ی اندوریکس', false, () => push(context, const WorldsGalleryPage())),
      _tile(context, '🎯', 'مأموریت‌های امروز', '${faNum(Uni.missionsDone)}/۵ انجام شد', false, () => showMissionsSheet(context)),
      const SxLabel('پرواز به جهان دیگر'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final x in kUni)
          if (x.id != w.id)
            GlassPill(x.fa, dot: Color(x.glow), onTap: () => onFly(x)),
      ]),
    ]);
  }
}

/// «نماهای دیدنی»: the camera glides to a part of the scene, fx on, back.
class ViewModePage extends StatefulWidget {
  final UniWorld world;
  final int view;
  const ViewModePage({super.key, required this.world, required this.view});
  @override
  State<ViewModePage> createState() => _ViewModePageState();
}

class _ViewModePageState extends State<ViewModePage> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 9));
  @override
  void initState() {
    super.initState();
    if (Space.animate.value) c.repeat(reverse: true);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.world;
    final focus = [const Alignment(0, -0.45), const Alignment(-0.7, 0.1), const Alignment(0.7, -0.1)][widget.view % 3];
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Stack(fit: StackFit.expand, children: [
          AnimatedBuilder(
            animation: c,
            builder: (context, child) => Transform.scale(scale: 1.35 + 0.12 * Curves.easeInOut.transform(c.value), alignment: focus, child: child),
            child: Image(image: Art.full(context, Art.world(w.id)), fit: BoxFit.cover, alignment: focus),
          ),
          WorldFxLayer(world: w),
          Positioned(
            left: 16,
            right: 16,
            bottom: 40,
            child: SafeArea(
              child: Glass(
                blur: true,
                radius: SxRadius.card,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(w.bodyEn, textDirection: TextDirection.ltr, style: SxText.planetEn.copyWith(color: Color(w.glow))),
                  Text(w.views[widget.view], style: SxText.heading),
                  Text('برای برگشت بزن', style: SxText.caption),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
