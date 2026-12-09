import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'tokens.dart';

// =====================================================================
//  Shavix 5.1 component library (blueprint §3, C01 … C34).
//  Performance rules:
//   • a real backdrop blur only where the design needs it (nav bar,
//     sheets, a few cards) – everything else is «flat glass»
//   • SxPerf.blur turns every blur off on slow devices / «حرکت کم»
//   • no widget here runs a ticker unless it is visibly animating
// =====================================================================

class SxPerf {
  /// false → every Glass is drawn flat (no BackdropFilter).
  static final ValueNotifier<bool> blur = ValueNotifier<bool>(true);

  /// true when the first seconds showed slow frames (auto-detected).
  static bool lowEnd = false;
  static bool _probing = false;

  /// Measures the first ~3 s of frames; below ~45 fps the app switches to
  /// the light rendering path (flat glass, fewer particles).
  static void probe() {
    if (_probing) return;
    _probing = true;
    final samples = <int>[];
    late final TimingsCallback cb;
    final start = DateTime.now();
    cb = (List<FrameTiming> t) {
      for (final f in t) {
        samples.add(max(f.buildDuration.inMicroseconds, f.rasterDuration.inMicroseconds));
      }
      if (DateTime.now().difference(start).inMilliseconds > 3200) {
        SchedulerBinding.instance.removeTimingsCallback(cb);
        if (samples.length > 20) {
          samples.sort();
          final p75 = samples[(samples.length * 0.75).floor()];
          if (p75 > 22000) {
            lowEnd = true;
            blur.value = false;
          }
        }
      }
    };
    SchedulerBinding.instance.addTimingsCallback(cb);
  }
}

/// Press-to-shrink (tap token: 120 ms, 0.97).
class SxTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  const SxTap({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.97, this.haptic = false});
  @override
  State<SxTap> createState() => _SxTapState();
}

class _SxTapState extends State<SxTap> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active ? (_) => _set(true) : null,
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.lightImpact();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress,
      child: MouseRegion(
        cursor: active ? SystemMouseCursors.click : MouseCursor.defer,
        child: AnimatedScale(scale: _down ? widget.scale : 1, duration: SxMotion.tap, curve: Curves.easeOut, child: widget.child),
      ),
    );
  }
}

/// C01 · glass container.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? glow;
  final bool blur, strong, warm, glowShadow;
  final VoidCallback? onTap;
  final double? width, height;
  final Color? borderColor;
  final double borderWidth;
  const Glass({
    super.key,
    required this.child,
    this.radius = SxRadius.card,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
    this.glow,
    this.blur = false,
    this.strong = false,
    this.warm = false,
    this.glowShadow = false,
    this.onTap,
    this.width,
    this.height,
    this.borderColor,
    this.borderWidth = 1,
  });

  /// Flat (never blurred) strong glass – lists, tables, many tiles.
  const Glass.flat({super.key, required this.child, this.radius = SxRadius.card, this.padding = const EdgeInsets.all(14), this.margin = EdgeInsets.zero, this.glow, this.onTap, this.width, this.height, this.borderColor, this.borderWidth = 1})
      : blur = false,
        strong = true,
        warm = false,
        glowShadow = false;

  @override
  Widget build(BuildContext context) {
    final g = glow;
    final fill = strong ? SxColor.glassStrong : (g != null ? SxColor.tint(g, warm: warm) : (warm ? SxColor.glassWarm : SxColor.glassFill));
    final r = BorderRadius.circular(radius);
    Widget box = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.alphaBlend(SxColor.glassHi, fill), fill],
          stops: const [0, 0.4],
        ),
        border: Border.all(color: borderColor ?? (g == null ? SxColor.glassLine : g.withAlpha(80)), width: borderWidth),
      ),
      child: child,
    );
    if (blur) {
      box = ValueListenableBuilder<bool>(
        valueListenable: SxPerf.blur,
        child: box,
        builder: (context, on, child) => on
            ? ClipRRect(borderRadius: r, child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: child))
            : child!,
      );
    }
    box = DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: glowShadow && g != null ? sxGlow(g) : kSxShadow),
      child: box,
    );
    if (margin != EdgeInsets.zero) box = Padding(padding: margin, child: box);
    return onTap == null ? box : SxTap(onTap: onTap, child: box);
  }
}

/// C02 · glass pill.
class GlassPill extends StatelessWidget {
  final String text;
  final Widget? lead;
  final String? emoji;
  final Color? dot;
  final Color? glow;
  final Color textColor;
  final VoidCallback? onTap;
  final double height;
  final bool strong;
  const GlassPill(this.text, {super.key, this.lead, this.emoji, this.dot, this.glow, this.textColor = SxColor.ink, this.onTap, this.height = 32, this.strong = false});
  @override
  Widget build(BuildContext context) => Glass(
        radius: SxRadius.pill,
        strong: strong,
        glow: glow,
        onTap: onTap,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot != null) ...[
            Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle, boxShadow: [BoxShadow(color: dot!.withAlpha(160), blurRadius: 6)])),
            const SizedBox(width: 7),
          ],
          if (emoji != null) ...[Text(emoji!, style: const TextStyle(fontSize: 14)), const SizedBox(width: 6)],
          if (lead != null) ...[lead!, const SizedBox(width: 6)],
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 250), child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(color: textColor))),
        ]),
      );
}

/// C03 · primary gold button.
class GoldButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool expand;
  final double height;
  const GoldButton(this.label, {super.key, this.icon, this.onTap, this.expand = true, this.height = 48});
  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    final b = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SxRadius.pill),
        gradient: LinearGradient(colors: off ? const [Color(0xFF6B6250), Color(0xFF4A4232)] : const [SxColor.gold, SxColor.goldDeep], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        boxShadow: off ? null : const [BoxShadow(color: Color(0x88FFC85A), blurRadius: 20, spreadRadius: -4, offset: Offset(0, 4))],
      ),
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) ...[Icon(icon, size: 20, color: SxColor.goldInk), const SizedBox(width: 8)],
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.heading.copyWith(color: SxColor.goldInk, fontSize: 15.5))),
      ]),
    );
    return Semantics(button: true, label: label, child: SxTap(onTap: onTap, haptic: true, child: b));
  }
}

/// C04 · secondary glass button.
class GlassButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final String? emoji;
  final VoidCallback? onTap;
  final bool expand;
  final double height;
  final Color? glow;
  const GlassButton(this.label, {super.key, this.icon, this.emoji, this.onTap, this.expand = false, this.height = 40, this.glow});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Glass(
          radius: SxRadius.pill,
          height: height,
          glow: glow,
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (emoji != null) ...[Text(emoji!, style: const TextStyle(fontSize: 15)), const SizedBox(width: 6)],
            if (icon != null) ...[Icon(icon, size: 18, color: SxColor.ink), const SizedBox(width: 6)],
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 240), child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(fontWeight: FontWeight.w700))),
          ]),
        ),
      );
}

/// Round glass icon button (back, mail, guide …) with an optional badge.
class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final int badge;
  final String tooltip;
  final double size;
  final Color color;
  const GlassIconButton(this.icon, {super.key, this.onTap, this.badge = 0, this.tooltip = '', this.size = 40, this.color = SxColor.ink});
  @override
  Widget build(BuildContext context) {
    final b = Stack(clipBehavior: Clip.none, children: [
      Glass(
        radius: SxRadius.pill,
        width: size,
        height: size,
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Center(child: Icon(icon, size: size * 0.5, color: color)),
      ),
      if (badge > 0)
        Positioned(
          top: -3,
          right: -3,
          child: Container(
            constraints: const BoxConstraints(minWidth: 18),
            height: 18,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(color: SxColor.danger, borderRadius: BorderRadius.circular(9), border: Border.all(color: SxColor.space0, width: 1.5)),
            child: Center(child: Text(faNum(badge > 99 ? 99 : badge), style: const TextStyle(fontFamily: 'AppFont', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))),
          ),
        ),
    ]);
    return Semantics(button: true, label: tooltip, child: tooltip.isEmpty ? b : Tooltip(message: tooltip, child: b));
  }
}

/// Back button of every space page.
class SxBack extends StatelessWidget {
  final VoidCallback? onTap;
  const SxBack({super.key, this.onTap});
  @override
  Widget build(BuildContext context) => GlassIconButton(Icons.arrow_forward_rounded, tooltip: 'برگشت', onTap: onTap ?? () => Navigator.of(context).maybePop());
}

/// C06 · two-line world title: «SATURN» + «سینما» in the world colour.
class WorldTitle extends StatelessWidget {
  final String en, fa;
  final Color glow;
  final double? pct;
  final CrossAxisAlignment align;
  final double scale;
  const WorldTitle(this.en, this.fa, this.glow, {super.key, this.pct, this.align = CrossAxisAlignment.start, this.scale = 1});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: align, children: [
        Text(en, textDirection: TextDirection.ltr, style: SxText.planetEn.copyWith(fontSize: 15 * scale, shadows: const [Shadow(color: Colors.black87, blurRadius: 8)])),
        const SizedBox(height: 3),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text(fa, style: SxText.heading.copyWith(color: glow, fontSize: 15 * scale, shadows: const [Shadow(color: Colors.black87, blurRadius: 8)])),
          if (pct != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(9), border: Border.all(color: glow.withAlpha(90))),
              child: Text('${faNum((pct! * 100).round())}٪', style: SxText.caption.copyWith(color: SxColor.ink)),
            ),
          ],
        ]),
      ]);
}

/// C07 · gold progress ring painter (thickness 3, rest = 12% white).
class GoldRingPainter extends CustomPainter {
  final double value, stroke, spin;
  final Color color;
  GoldRingPainter(this.value, {this.stroke = 3, this.spin = 0, this.color = SxColor.gold});
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: min(size.width, size.height) / 2 - stroke);
    canvas.drawArc(r, 0, 2 * pi, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0x1FFFFFFF));
    final v = value.clamp(0.0, 1.0);
    if (v <= 0) return;
    canvas.drawArc(r, -pi / 2, 2 * pi * v, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color);
    final a = -pi / 2 + 2 * pi * v;
    final tip = r.center + Offset(cos(a), sin(a)) * r.width / 2;
    canvas.drawCircle(tip, stroke * 2.2, Paint()..shader = ui.Gradient.radial(tip, stroke * 2.2, [Colors.white, color.withAlpha(0)]));
  }

  @override
  bool shouldRepaint(covariant GoldRingPainter o) => o.value != value || o.spin != spin || o.color != color;
}

class GoldRing extends StatelessWidget {
  final double value, size, stroke;
  final Widget? child;
  final Color color;
  const GoldRing(this.value, {super.key, this.size = 44, this.stroke = 3, this.child, this.color = SxColor.gold});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: GoldRingPainter(value, stroke: stroke, color: color), child: Center(child: child)),
      );
}

/// C13 · hint bar above the nav bar (also the handle of a sheet).
class HintBar extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool handle;
  const HintBar(this.text, {super.key, this.onTap, this.handle = false});
  @override
  Widget build(BuildContext context) => Glass(
        blur: true,
        radius: SxRadius.pill,
        onTap: onTap,
        padding: EdgeInsets.fromLTRB(16, handle ? 6 : 10, 16, 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (handle) ...[
            Container(width: 36, height: 4, decoration: BoxDecoration(color: const Color(0x66FFFFFF), borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 6),
          ],
          Text(text, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(color: SxColor.soft)),
        ]),
      );
}

/// C15 · small chip card under the helix.
class ChipCard extends StatelessWidget {
  final String emoji, title, sub;
  final VoidCallback? onTap;
  final int badge;
  const ChipCard(this.emoji, this.title, this.sub, {super.key, this.onTap, this.badge = 0});
  @override
  Widget build(BuildContext context) => Glass(
        radius: SxRadius.small,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        child: Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [Color(0x55FFC85A), Color(0x10FFC85A)]),
              border: Border.all(color: const Color(0x55FFC85A)),
            ),
            child: Center(child: Text(emoji, style: const TextStyle(fontSize: 15))),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.caption.copyWith(fontSize: 10, color: badge > 0 ? SxColor.goldSoft : SxColor.soft)),
            ]),
          ),
        ]),
      );
}

/// C16 · fuel gauge (vertical for landings, horizontal for S-11).
class FuelGauge extends StatelessWidget {
  final double value;
  final String label;
  final bool vertical;
  final double length, thickness;
  const FuelGauge(this.value, this.label, {super.key, this.vertical = false, this.length = 170, this.thickness = 12});
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(thickness),
      child: Container(
        width: vertical ? thickness : length,
        height: vertical ? length : thickness,
        decoration: BoxDecoration(color: const Color(0x22FFFFFF), border: Border.all(color: SxColor.glassLine)),
        alignment: vertical ? Alignment.bottomCenter : AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: vertical ? 1 : v,
          heightFactor: vertical ? v : 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: const [SxColor.goldDeep, SxColor.gold, Color(0xFFFFF0C2)],
                begin: vertical ? Alignment.bottomCenter : AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
                end: vertical ? Alignment.topCenter : AlignmentDirectional.centerEnd.resolve(Directionality.of(context)),
              ),
              boxShadow: const [BoxShadow(color: Color(0x88FFC85A), blurRadius: 10)],
            ),
          ),
        ),
      ),
    );
    final text = Text(label, style: SxText.caption.copyWith(color: SxColor.goldSoft, fontWeight: FontWeight.w700));
    if (vertical) return Column(mainAxisSize: MainAxisSize.min, children: [text, const SizedBox(height: 6), bar]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [text, const SizedBox(height: 6), bar]);
  }
}

/// C17 · countdown banner (amber blinking border in the last 30 s).
class CountdownBanner extends StatefulWidget {
  final DateTime target;
  final String Function(String mmss) text;
  final VoidCallback? onTap;
  const CountdownBanner({super.key, required this.target, required this.text, this.onTap});
  @override
  State<CountdownBanner> createState() => _CountdownBannerState();
}

class _CountdownBannerState extends State<CountdownBanner> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.target.difference(DateTime.now());
    final s = max(0, left.inSeconds);
    final mmss = '${faNum((s ~/ 60).toString().padLeft(2, '0'))}:${faNum((s % 60).toString().padLeft(2, '0'))}';
    final hot = s <= 30 && s % 2 == 0;
    return Glass(
      blur: true,
      radius: SxRadius.small,
      onTap: widget.onTap,
      borderColor: hot ? const Color(0xFFFFB547) : const Color(0x66FFB547),
      borderWidth: hot ? 2 : 1,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(children: [
        const Text('🌊', style: TextStyle(fontSize: 18)),
        const SizedBox(width: 8),
        Expanded(child: Text(widget.text(mmss), style: SxText.label.copyWith(fontWeight: FontWeight.w700))),
        const Icon(Icons.chevron_left_rounded, color: SxColor.goldSoft),
      ]),
    );
  }
}

/// C18 · mission tile with a round gold check.
class MissionTile extends StatelessWidget {
  final String title;
  final int progress, total;
  final bool claimed;
  final int xp;
  final VoidCallback? onClaim;
  const MissionTile({super.key, required this.title, required this.progress, required this.total, this.claimed = false, this.xp = 10, this.onClaim});
  @override
  Widget build(BuildContext context) {
    final done = progress >= total;
    return Glass(
      radius: SxRadius.small,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(shape: BoxShape.circle, color: done ? SxColor.gold : Colors.transparent, border: Border.all(color: SxColor.gold, width: 2)),
          child: done ? const Icon(Icons.check_rounded, size: 17, color: SxColor.goldInk) : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: total == 0 ? 0 : (progress / total).clamp(0.0, 1.0), minHeight: 5, backgroundColor: const Color(0x22FFFFFF), color: SxColor.gold),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        if (claimed)
          Text('گرفتی ✓', style: SxText.caption.copyWith(color: SxColor.live))
        else if (done)
          SxTap(
            onTap: onClaim,
            haptic: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(SxRadius.pill), gradient: const LinearGradient(colors: [SxColor.gold, SxColor.goldDeep])),
              child: Text('بگیر +${faNum(xp)}', style: SxText.label.copyWith(color: SxColor.goldInk, fontWeight: FontWeight.w700)),
            ),
          )
        else
          Text('${faNum(progress)}/${faNum(total)}', style: SxText.caption),
      ]),
    );
  }
}

enum AnswerState { idle, picked, right, wrong }

/// C20 · glass answer tile with right / wrong feedback and a 300 ms shake.
class AnswerTile extends StatefulWidget {
  final String text;
  final AnswerState state;
  final VoidCallback? onTap;
  final bool ltr;
  const AnswerTile(this.text, {super.key, this.state = AnswerState.idle, this.onTap, this.ltr = false});
  @override
  State<AnswerTile> createState() => _AnswerTileState();
}

class _AnswerTileState extends State<AnswerTile> with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  @override
  void didUpdateWidget(covariant AnswerTile old) {
    super.didUpdateWidget(old);
    if (widget.state == AnswerState.wrong && old.state != AnswerState.wrong) {
      _shake.forward(from: 0);
      HapticFeedback.mediumImpact();
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final edge = switch (s) {
      AnswerState.right => SxColor.live,
      AnswerState.wrong => SxColor.danger,
      AnswerState.picked => SxColor.gold,
      AnswerState.idle => SxColor.glassLine,
    };
    final tile = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: s == AnswerState.right ? const Color(0x332BD982) : (s == AnswerState.wrong ? const Color(0x33FF5D6C) : SxColor.glassFill),
        borderRadius: BorderRadius.circular(SxRadius.small),
        border: Border.all(color: edge, width: s == AnswerState.idle ? 1 : 2),
        boxShadow: s == AnswerState.right ? const [BoxShadow(color: Color(0x667DFFB0), blurRadius: 16, spreadRadius: -2)] : null,
      ),
      child: Row(children: [
        Expanded(
          child: Text(widget.text,
              textDirection: widget.ltr ? TextDirection.ltr : null,
              textAlign: widget.ltr ? TextAlign.left : TextAlign.start,
              style: SxText.body.copyWith(fontWeight: FontWeight.w600, fontSize: 15)),
        ),
        if (s == AnswerState.right) const Icon(Icons.check_circle_rounded, color: SxColor.live, size: 20),
        if (s == AnswerState.wrong) const Icon(Icons.cancel_rounded, color: SxColor.danger, size: 20),
      ]),
    );
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) => Transform.translate(offset: Offset(sin(_shake.value * pi * 6) * 6 * (1 - _shake.value), 0), child: child),
      child: SxTap(onTap: widget.onTap, child: tile),
    );
  }
}

/// C34 · waveform (gold = native, blue = you).
class WaveformView extends StatelessWidget {
  final List<double> values;
  final Color color;
  final double height;
  final double progress;
  const WaveformView(this.values, {super.key, this.color = SxColor.gold, this.height = 40, this.progress = 1});

  static List<double> seeded(String seed, [int n = 48]) {
    final r = Random(seed.hashCode);
    return List<double>.generate(n, (i) => 0.18 + 0.82 * (0.5 + 0.5 * sin(i * 0.55 + r.nextDouble())) * (0.55 + 0.45 * r.nextDouble()));
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: height, child: CustomPaint(painter: _WavePainter(values, color, progress), size: Size.infinite));
}

class _WavePainter extends CustomPainter {
  final List<double> v;
  final Color c;
  final double progress;
  _WavePainter(this.v, this.c, this.progress);
  @override
  void paint(Canvas canvas, Size size) {
    if (v.isEmpty) return;
    final step = size.width / v.length;
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = max(1.5, step * 0.55);
    for (var i = 0; i < v.length; i++) {
      final x = step * (i + 0.5);
      final h = v[i].clamp(0.05, 1.0) * size.height;
      p.color = (i / v.length) <= progress ? c : c.withAlpha(70);
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), p);
    }
  }

  @override
  bool shouldRepaint(covariant _WavePainter o) => o.v != v || o.c != c || o.progress != progress;
}

/// C26 · glowing hexagon badge (grey when locked).
class BadgeHex extends StatelessWidget {
  final String emoji, title;
  final bool unlocked;
  final double progress;
  final double size;
  const BadgeHex(this.emoji, this.title, {super.key, this.unlocked = true, this.progress = 1, this.size = 74});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _HexPainter(unlocked, progress),
            child: Center(child: Opacity(opacity: unlocked ? 1 : 0.35, child: Text(emoji, style: TextStyle(fontSize: size * 0.38)))),
          ),
        ),
        const SizedBox(height: 6),
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.caption.copyWith(color: unlocked ? SxColor.ink : SxColor.soft)),
      ]);
}

class _HexPainter extends CustomPainter {
  final bool on;
  final double progress;
  _HexPainter(this.on, this.progress);
  Path _hex(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = pi / 6 + i * pi / 3;
      final o = c + Offset(cos(a), sin(a)) * r;
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    final hex = _hex(c, r);
    if (on) canvas.drawPath(hex, Paint()..color = const Color(0x55FFC85A)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawPath(
        hex,
        Paint()
          ..shader = ui.Gradient.linear(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r),
              on ? const [Color(0xFF3A2A10), Color(0xFF1A1206)] : const [Color(0xFF2A2C38), Color(0xFF15161E)]));
    canvas.drawPath(
        hex,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = on ? SxColor.gold : const Color(0x55B9B8D8));
    if (!on && progress > 0) {
      final m = (hex.computeMetrics()).first;
      canvas.drawPath(m.extractPath(0, m.length * progress.clamp(0.0, 1.0)), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = SxColor.goldSoft);
    }
  }

  @override
  bool shouldRepaint(covariant _HexPainter o) => o.on != on || o.progress != progress;
}

/// C27 · passport stamp (dashed «؟» when not visited yet).
class PassportStamp extends StatelessWidget {
  final String en, fa, date;
  final Color glow;
  final bool stamped;
  final double size;
  const PassportStamp({super.key, required this.en, required this.fa, required this.glow, required this.stamped, this.date = '', this.size = 70});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StampPainter(glow, stamped, en.hashCode),
          child: Center(
            child: stamped
                ? Transform.rotate(
                    angle: -0.18 + (en.hashCode % 7) * 0.04,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(en, textDirection: TextDirection.ltr, maxLines: 1, style: SxText.micro.copyWith(color: glow, fontSize: 8.5, letterSpacing: 0.8)),
                      Text(fa, maxLines: 1, style: SxText.caption.copyWith(color: glow, fontWeight: FontWeight.w700, fontSize: 10)),
                      if (date.isNotEmpty) Text(date, style: SxText.micro.copyWith(color: glow.withAlpha(200), fontSize: 7.5)),
                    ]),
                  )
                : Text('؟', style: SxText.title.copyWith(color: SxColor.faint)),
          ),
        ),
      );
}

class _StampPainter extends CustomPainter {
  final Color c;
  final bool on;
  final int seed;
  _StampPainter(this.c, this.on, this.seed);
  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    if (!on) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = SxColor.faint;
      for (var i = 0; i < 24; i++) {
        canvas.drawArc(Rect.fromCircle(center: ctr, radius: r), i * pi / 12, pi / 24, false, p);
      }
      return;
    }
    final rnd = Random(seed);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..color = c.withAlpha(220);
    canvas.drawCircle(ctr, r, ink..strokeWidth = 2.2);
    canvas.drawCircle(ctr, r - 5, ink..strokeWidth = 0.9);
    // ink texture: a few missing specks
    final hole = Paint()..color = const Color(0xFF1C140C);
    for (var i = 0; i < 14; i++) {
      final a = rnd.nextDouble() * 2 * pi;
      canvas.drawCircle(ctr + Offset(cos(a), sin(a)) * (r - rnd.nextDouble() * 5), 0.8 + rnd.nextDouble(), hole);
    }
  }

  @override
  bool shouldRepaint(covariant _StampPainter o) => o.on != on || o.c != c;
}

/// Glass bottom sheet with the design handle (C32 / T-Sheet).
Future<T?> showSxSheet<T>(BuildContext context, {required Widget Function(BuildContext) builder, double maxHeight = 0.86}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x99000000),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * maxHeight, maxWidth: 640),
        child: Container(
          decoration: const BoxDecoration(
            color: SxColor.glassStrong,
            borderRadius: BorderRadius.vertical(top: Radius.circular(SxRadius.sheet)),
            border: Border(top: BorderSide(color: SxColor.glassLine)),
          ),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 10),
              Container(width: 36, height: 4, decoration: BoxDecoration(color: const Color(0x66FFFFFF), borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 6),
              Flexible(child: builder(ctx)),
            ]),
          ),
        ),
      ),
    ),
  );
}

/// Reward card with gold particles (end of every T-Exercise).
Future<void> showSxReward(BuildContext context, {required int xp, required String title, String? sub}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'reward',
    barrierColor: const Color(0xAA000000),
    transitionDuration: SxMotion.quick,
    pageBuilder: (ctx, a, b) => Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Glass(
              strong: true,
              glow: SxColor.gold,
              glowShadow: true,
              radius: 24,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(height: 70, child: _GoldBurst()),
                Text(title, textAlign: TextAlign.center, style: SxText.title),
                if (sub != null) ...[const SizedBox(height: 6), Text(sub, textAlign: TextAlign.center, style: SxText.body.copyWith(color: SxColor.soft))],
                const SizedBox(height: 10),
                Text('+${faNum(xp)} XP', style: SxText.display.copyWith(color: SxColor.gold)),
                const SizedBox(height: 16),
                GoldButton('ادامه', onTap: () => Navigator.of(ctx).pop()),
              ]),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (ctx, a, b, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child)),
  );
}

class _GoldBurst extends StatefulWidget {
  const _GoldBurst();
  @override
  State<_GoldBurst> createState() => _GoldBurstState();
}

class _GoldBurstState extends State<_GoldBurst> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..forward();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: c, builder: (context, _) => CustomPaint(painter: _BurstPainter(c.value), size: Size.infinite));
}

class _BurstPainter extends CustomPainter {
  final double t;
  _BurstPainter(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = Random(5);
    final e = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(c, 22 + 6 * sin(t * pi), Paint()..shader = ui.Gradient.radial(c, 30, const [Color(0xFFFFF3C4), Color(0x00FFC85A)]));
    canvas.drawCircle(c, 15, Paint()..color = SxColor.gold);
    const star = '★';
    final tp = TextPainter(text: const TextSpan(text: star, style: TextStyle(fontSize: 18, color: SxColor.goldInk)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    for (var i = 0; i < 26; i++) {
      final a = r.nextDouble() * 2 * pi;
      final d = (30 + r.nextDouble() * 90) * e;
      final p = c + Offset(cos(a), sin(a)) * d + Offset(0, 20 * t * t);
      canvas.drawCircle(p, (1.2 + r.nextDouble() * 2) * (1 - t * 0.7), Paint()..color = (i.isEven ? SxColor.gold : const Color(0xFFFFF0C2)).withAlpha((255 * (1 - t)).round()));
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter o) => o.t != t;
}

/// C21 · floating reaction emojis.
class ReactionBar extends StatefulWidget {
  final List<String> emojis;
  final void Function(String e)? onReact;
  const ReactionBar({super.key, this.emojis = const ['👏', '🔥', '😂', '😮', '❤️', '🚀'], this.onReact});
  @override
  State<ReactionBar> createState() => ReactionBarState();
}

class ReactionBarState extends State<ReactionBar> with SingleTickerProviderStateMixin {
  final _live = <(String, double, int)>[];
  late final Ticker _tk = createTicker((_) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _live.removeWhere((e) => now - e.$3 > 1800);
    if (_live.isEmpty) _tk.stop();
    setState(() {});
  });

  void fly(String e) {
    _live.add((e, Random().nextDouble(), DateTime.now().millisecondsSinceEpoch));
    if (!_tk.isActive) _tk.start();
  }

  @override
  void dispose() {
    _tk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return SizedBox(
      height: 150,
      child: Stack(clipBehavior: Clip.none, children: [
        for (final e in _live)
          Builder(builder: (context) {
            final q = ((now - e.$3) / 1800).clamp(0.0, 1.0);
            return Positioned(
              left: 20 + e.$2 * 220 + sin(q * 6 + e.$2 * 9) * 12,
              bottom: 44 + q * 100,
              child: Opacity(opacity: 1 - q, child: Text(e.$1, style: TextStyle(fontSize: 26 + 8 * (1 - q)))),
            );
          }),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Center(
            child: Glass(
              radius: SxRadius.pill,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final e in widget.emojis)
                  SxTap(
                    onTap: () {
                      fly(e);
                      widget.onReact?.call(e);
                    },
                    scale: 0.85,
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: Text(e, style: const TextStyle(fontSize: 22))),
                  ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Small section label used in sheets and pages.
class SxLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SxLabel(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(children: [
          Container(width: 4, height: 16, decoration: BoxDecoration(color: SxColor.gold, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: SxText.heading)),
          if (trailing != null) trailing!,
        ]),
      );
}
