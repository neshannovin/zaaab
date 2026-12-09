import 'package:flutter/material.dart';
import '../cosmos/galaxy_map.dart' show worldById;
import '../design/glass.dart';
import '../design/tokens.dart';
import '../ui/common.dart' show push;
import 'exercise.dart';
import 'inbox_page.dart';
import 'uni_state.dart';
import 'world_landing.dart';

/// S-24 · overview of all worlds (19 + the Endurix ship), sun → black hole.
class WorldsGalleryPage extends StatelessWidget {
  const WorldsGalleryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: SxColor.space0,
        body: Stack(children: [
          const Positioned.fill(child: WorldBlurBackdrop('assets/art/screens/wormhole_b.webp', dim: 0.45)),
          SafeArea(
            child: CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(children: [
                    const SxBack(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('PLANET SURFACES', textDirection: TextDirection.ltr, style: SxText.micro.copyWith(letterSpacing: 2)),
                        Text('نمای کلی جهان‌ها · ${faNum(Uni.stampCount)}/۱۹', style: SxText.heading),
                      ]),
                    ),
                  ]),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: wide ? 5 : 2, childAspectRatio: 10 / 16 * 1.0, crossAxisSpacing: 10, mainAxisSpacing: 10),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => i < kUni.length ? _WorldCard(w: kUni[i]) : const _ShipCard(),
                    childCount: kUni.length + 1,
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _WorldCard extends StatelessWidget {
  final UniWorld w;
  const _WorldCard({required this.w});
  @override
  Widget build(BuildContext context) {
    final glow = Color(w.glow);
    final seen = Uni.stamped(w.id);
    final blurb = worldById(w.id)?.blurb ?? w.mood;
    return SxTap(
      onTap: () => push(context, WorldLanding(world: w)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(SxRadius.card),
        child: Stack(fit: StackFit.expand, children: [
          Image(image: Art.small(Art.thumb(w.id), width: 360), fit: BoxFit.cover, gaplessPlayback: true),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x00000000), Color(0xE6000000)], stops: [0, 0.45, 1]))),
          PositionedDirectional(
            top: 8,
            start: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: const Color(0x990A0C1C), borderRadius: BorderRadius.circular(10), border: Border.all(color: glow.withAlpha(110))),
              child: Text('${w.bodyEn} · ${w.fa}', style: SxText.micro.copyWith(color: SxColor.ink)),
            ),
          ),
          if (!seen)
            Center(
              child: Transform.rotate(
                angle: -0.25,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0x88FFFFFF), width: 1.5)),
                  child: Text('هنوز نرفته‌ای', style: SxText.label.copyWith(color: const Color(0xAAFFFFFF), fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(w.scene, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(color: glow, fontWeight: FontWeight.w700)),
              Text(blurb, maxLines: 2, overflow: TextOverflow.ellipsis, style: SxText.caption.copyWith(color: SxColor.ink.withAlpha(210))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ShipCard extends StatelessWidget {
  const _ShipCard();
  @override
  Widget build(BuildContext context) => SxTap(
        onTap: () => push(context, const InboxPage()),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(SxRadius.card),
          child: Stack(fit: StackFit.expand, children: [
            Image(image: Art.small(Art.screen('cockpit'), width: 360), fit: BoxFit.cover),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xE6000000)]))),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('ENDURIX', textDirection: TextDirection.ltr, style: SxText.label.copyWith(color: SxColor.gold, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
                Text('سفینه‌ی تو: پیام‌ها و درخواست‌ها', style: SxText.caption.copyWith(color: SxColor.ink)),
              ]),
            ),
          ]),
        ),
      );
}
