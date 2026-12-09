import 'package:flutter/material.dart';
import '../core/store.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import '../ui/space.dart';
import 'uni_state.dart';
import 'world_landing.dart';

/// S-11 · wormhole between related worlds + daily fuel + missions.
class WormholePage extends StatefulWidget {
  final UniWorld from, to;
  const WormholePage({super.key, required this.from, required this.to});
  @override
  State<WormholePage> createState() => _WormholePageState();
}

class _WormholePageState extends State<WormholePage> with SingleTickerProviderStateMixin {
  late final AnimationController jump = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Art.precacheWorld(context, widget.to.id));
  }

  @override
  void dispose() {
    jump.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (Space.animate.value) await jump.forward();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (_, __, ___) => WorldLanding(world: widget.to),
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final ms = Uni.missions().take(3).toList();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: SxColor.space0,
        body: AnimatedBuilder(
          animation: jump,
          builder: (context, child) {
            final q = Curves.easeInCubic.transform(jump.value);
            return Stack(fit: StackFit.expand, children: [
              Transform.scale(
                scale: 1 + q * 2.2,
                child: Image(image: Art.full(context, Art.screen('wormhole')), fit: BoxFit.cover, alignment: const Alignment(0, -0.35), gaplessPlayback: true),
              ),
              Opacity(opacity: (1 - q * 1.6).clamp(0.0, 1.0), child: child),
              if (q > 0.7) ColoredBox(color: Colors.white.withAlpha(((q - 0.7) / 0.3 * 255).round().clamp(0, 255).toInt())),
            ]);
          },
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                  Row(children: [
                    const SxBack(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('WORMHOLE', textDirection: TextDirection.ltr, style: SxText.micro.copyWith(letterSpacing: 2)),
                        Text('کرم‌چاله · ${widget.from.bodyFa} ← ${widget.to.bodyFa}', maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.heading),
                      ]),
                    ),
                  ]),
                  SizedBox(height: MediaQuery.sizeOf(context).height * 0.30),
                  Glass(
                    blur: true,
                    radius: SxRadius.card,
                    glow: Color(widget.to.glow),
                    child: Row(children: [
                      const Text('🌀', style: TextStyle(fontSize: 26)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('میان‌بر بین جهان‌های مرتبط', style: SxText.heading),
                          Text('${widget.from.fa} و ${widget.to.fa} به هم راه دارند؛ بدون برگشت به مارپیچ سفر کن.', style: SxText.caption),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Glass(
                    radius: SxRadius.card,
                    child: FuelGauge(Uni.fuel, 'سوخت امروز ${faNum(Store.todayXp)} / ${faNum(Store.dailyGoal)} XP', length: double.infinity),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < ms.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: MissionTile(title: ms[i].title, progress: ms[i].progress, total: ms[i].total, claimed: ms[i].claimed, xp: ms[i].xp, onClaim: () async {
                        await Uni.claim(i);
                        if (mounted) setState(() {});
                      }),
                    ),
                  const SizedBox(height: 4),
                  Glass(
                    glow: SxColor.gold,
                    radius: SxRadius.small,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Text('رویداد امشب ۲۱:۰۰ · XP دوبرابر', textAlign: TextAlign.center, style: SxText.label.copyWith(fontWeight: FontWeight.w700, color: SxColor.goldSoft)),
                  ),
                  const SizedBox(height: 16),
                  GoldButton('عبور', icon: Icons.rocket_launch_rounded, onTap: _go),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
