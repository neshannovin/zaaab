import 'package:flutter/material.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import 'uni_state.dart';

/// Pre-blurred, darkened world backdrop (T-Exercise / T-Chat). No runtime
/// blur: the *_b.webp files are blurred offline, so this costs nothing.
class WorldBlurBackdrop extends StatelessWidget {
  final String path;
  final double dim;
  const WorldBlurBackdrop(this.path, {super.key, this.dim = 0.25});
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: SxColor.space0),
        Image.asset(path, fit: BoxFit.cover, filterQuality: FilterQuality.low, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox()),
        ColoredBox(color: Colors.black.withAlpha((255 * dim).round())),
      ]);
}

/// T-Exercise: blurred world sky, gold progress bar + close, glass content.
class ExerciseScaffold extends StatelessWidget {
  final String world;
  final String title;
  final double progress;
  final Widget child;
  final Widget? bottom;
  final List<Widget> actions;
  final String? backdrop;
  const ExerciseScaffold({super.key, required this.world, required this.title, required this.child, this.progress = -1, this.bottom, this.actions = const [], this.backdrop});

  @override
  Widget build(BuildContext context) {
    final w = uniWorld(world);
    final glow = w == null ? SxColor.gold : Color(w.glow);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: SxColor.space0,
        resizeToAvoidBottomInset: true,
        body: Stack(children: [
          Positioned.fill(child: WorldBlurBackdrop(backdrop ?? Art.blur(world))),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(children: [
                      GlassIconButton(Icons.close_rounded, tooltip: 'بستن', onTap: () => Navigator.of(context).maybePop()),
                      const SizedBox(width: 10),
                      Expanded(
                        child: progress < 0
                            ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                if (w != null) Text(w.bodyEn, textDirection: TextDirection.ltr, style: SxText.micro.copyWith(color: glow, letterSpacing: 1.2)),
                                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.heading),
                              ])
                            : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(color: SxColor.soft)),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(end: progress.clamp(0.0, 1.0)),
                                    duration: SxMotion.quick,
                                    builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: const Color(0x26FFFFFF), color: SxColor.gold),
                                  ),
                                ),
                              ]),
                      ),
                      ...actions,
                    ]),
                  ),
                  Expanded(child: child),
                  if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: bottom!),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// C31 · image header of hub pages (T-Hub): a slice of the world art,
/// gradient to dark, title + optional trailing widget.
class SectionHero extends StatelessWidget {
  final String world;
  final String? image;
  final String title;
  final String? subtitle;
  final double height;
  final bool back;
  final Widget? trailing;
  const SectionHero({super.key, required this.world, required this.title, this.image, this.subtitle, this.height = 200, this.back = true, this.trailing});
  @override
  Widget build(BuildContext context) {
    final w = uniWorld(world);
    final glow = w == null ? SxColor.gold : Color(w.glow);
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height + top,
      child: Stack(fit: StackFit.expand, children: [
        Image(image: Art.small(image ?? Art.thumb(world), width: 720), fit: BoxFit.cover, alignment: const Alignment(0, -0.35), gaplessPlayback: true, errorBuilder: (_, __, ___) => const ColoredBox(color: SxColor.space1)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x55000000), Color(0x00000000), Color(0xE6020309)], stops: [0, 0.35, 1]),
          ),
        ),
        if (back) PositionedDirectional(top: top + 8, start: 12, child: const SxBack()),
        if (trailing != null) PositionedDirectional(top: top + 8, end: 12, child: trailing!),
        PositionedDirectional(
          start: 16,
          end: 16,
          bottom: 12,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (w != null) Text(w.bodyEn, textDirection: TextDirection.ltr, style: SxText.planetEn.copyWith(fontSize: 12, color: SxColor.ink.withAlpha(220))),
            Text(title, style: SxText.display.copyWith(fontSize: 26, color: glow, shadows: const [Shadow(color: Colors.black, blurRadius: 10)])),
            if (subtitle != null) Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: SxText.body.copyWith(color: SxColor.soft, height: 1.4)),
          ]),
        ),
      ]),
    );
  }
}

/// Scrollable T-Hub page: hero + content on the blurred world backdrop.
class HubScaffold extends StatelessWidget {
  final String world;
  final String title;
  final String? subtitle;
  final String? image;
  final List<Widget> children;
  final Widget? trailing;
  final Widget? bottom;
  const HubScaffold({super.key, required this.world, required this.title, required this.children, this.subtitle, this.image, this.trailing, this.bottom});
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: SxColor.space0,
          body: Stack(children: [
            Positioned.fill(child: WorldBlurBackdrop(Art.blur(world), dim: 0.35)),
            CustomScrollView(slivers: [
              SliverToBoxAdapter(child: SectionHero(world: world, title: title, subtitle: subtitle, image: image, trailing: trailing)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                sliver: SliverToBoxAdapter(
                  child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1080), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))),
                ),
              ),
            ]),
            if (bottom != null) Positioned(left: 16, right: 16, bottom: 16, child: SafeArea(top: false, child: bottom!)),
          ]),
        ),
      );
}
