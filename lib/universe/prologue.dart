import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/store.dart';
import '../design/figures.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import '../ui/auth_ui.dart';
import '../ui/placement.dart';
import '../ui/space.dart';
import 'uni_state.dart';

/// S-13 · sign-in on the dusk farm with the glowing base hatch. The real
/// AuthPage (all its logic: Google, e-mail, teacher, reset, guest) is shown
/// on top of the scene – only the look changes.
class SpaceAuthGate extends StatelessWidget {
  final VoidCallback onDone;
  const SpaceAuthGate({super.key, required this.onDone});
  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: Image(image: Art.full(context, Art.screen('farm')), fit: BoxFit.cover)),
        const Positioned.fill(child: ColoredBox(color: Color(0x66000000))),
        Positioned.fill(child: AuthPage(gate: true, onDone: onDone)),
        PositionedDirectional(
          end: 12,
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
          child: CompanionBubble(name: Uni.roverName, text: 'اسمم را انتخاب کن!', robot: 50, onTap: () => renameRover(context)),
        ),
      ]);
}

Future<void> renameRover(BuildContext context) async {
  final c = TextEditingController(text: Uni.roverName);
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('اسم همراهت را انتخاب کن'),
      content: TextField(controller: c, autofocus: true, maxLength: 16, decoration: const InputDecoration(hintText: 'تاز')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بعداً')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('همین خوب است')),
      ],
    ),
  );
  if (v != null) Uni.roverName = v;
}

/// S-12 → S-14 · waking up in the cabin (2067), the farm, the launch pad.
class Prologue extends StatefulWidget {
  final VoidCallback onDone;
  const Prologue({super.key, required this.onDone});
  @override
  State<Prologue> createState() => _PrologueState();
}

class _PrologueState extends State<Prologue> with SingleTickerProviderStateMixin {
  int step = 0;
  final name = TextEditingController(text: Store.name);
  String avatar = Store.avatar;
  int goal = Store.dailyGoal;
  late final AnimationController launch = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  static const scenes = ['cabin', 'farm', 'launch'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final s in scenes) {
        precacheImage(Art.full(context, Art.screen(s)), context);
      }
    });
  }

  @override
  void dispose() {
    name.dispose();
    launch.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    Store.name = name.text.trim();
    Store.avatar = avatar;
    Store.dailyGoal = goal;
    HapticFeedback.heavyImpact();
    if (Space.animate.value) await launch.forward();
    Store.onboarded = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: SxColor.space0,
          body: AnimatedBuilder(
            animation: launch,
            builder: (context, child) {
              final q = Curves.easeInCubic.transform(launch.value);
              return Stack(fit: StackFit.expand, children: [
                Transform.translate(
                  offset: Offset(q > 0 ? (q * 37 % 2 - 1) * 3 : 0, q * 60),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    child: Image(key: ValueKey(step), image: Art.full(context, Art.screen(scenes[step])), fit: BoxFit.cover, gaplessPlayback: true),
                  ),
                ),
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x00000000), Color(0xCC000000)], stops: [0, 0.45, 1]))),
                Opacity(opacity: (1 - q * 1.5).clamp(0.0, 1.0), child: child),
                if (q > 0.6) ColoredBox(color: Colors.white.withAlpha(((q - 0.6) / 0.4 * 255).round().clamp(0, 255).toInt())),
              ]);
            },
            child: SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    child: AnimatedSwitcher(duration: SxMotion.quick, child: KeyedSubtree(key: ValueKey(step), child: _card())),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _card() {
    switch (step) {
      case 0:
        return Glass(
          blur: true,
          radius: 24,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('سال ۲۰۶۷', style: SxText.caption.copyWith(color: SxColor.goldSoft, letterSpacing: 1)),
            const SizedBox(height: 6),
            Text('زمین رو به خاموشی است.\nبیدار شو، کاوشگر.', textAlign: TextAlign.center, style: SxText.title.copyWith(height: 1.5)),
            const SizedBox(height: 16),
            GoldButton('بلند شو', icon: Icons.wb_twilight_rounded, onTap: () => setState(() => step = 1)),
          ]),
        );
      case 1:
        return Glass(
          blur: true,
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('خودت را معرفی کن', textAlign: TextAlign.center, style: SxText.title),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
              for (final a in Store.avatars)
                SxTap(
                  onTap: () => setState(() => avatar = a),
                  child: AnimatedContainer(
                    duration: SxMotion.quick,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: avatar == a ? SxColor.gold : Colors.transparent, width: 2)),
                    child: Text(a, style: const TextStyle(fontSize: 24)),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'اسمت چیست؟', prefixIcon: Icon(Icons.person_rounded))),
            const SizedBox(height: 10),
            Align(alignment: AlignmentDirectional.centerStart, child: CompanionBubble(name: Uni.roverName, text: 'اسمم را انتخاب کن!', robot: 46, onTap: () async {
              await renameRover(context);
              if (mounted) setState(() {});
            })),
            const SizedBox(height: 12),
            GoldButton('به سمت سکوی پرتاب', icon: Icons.arrow_back_rounded, onTap: () => setState(() => step = 2)),
          ]),
        );
      default:
        return Glass(
          blur: true,
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text('T-۳', textDirection: TextDirection.ltr, style: SxText.display.copyWith(color: SxColor.gold)),
              const SizedBox(width: 12),
              Expanded(child: FuelGauge(1, 'سوخت پرتاب ۱۰۰٪', length: double.infinity)),
            ]),
            const SizedBox(height: 12),
            _check(Store.placed, 'آزمون تعیین سطح', Store.placed ? 'سطح ${Store.levelName(Store.level)}' : null, Store.placed ? null : () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (ctx) => PlacementTest(onDone: () => Navigator.of(ctx).pop())));
              if (mounted) setState(() {});
            }),
            _check(true, 'هدف روزانه', null, null, trailing: Wrap(spacing: 4, children: [
              for (final g in const [30, 60, 100])
                ChoiceChip(label: Text('${faNum(g)} XP'), selected: goal == g, onSelected: (_) => setState(() => goal = g)),
            ])),
            _check(true, 'همراه: ${Uni.roverName}', null, null),
            const SizedBox(height: 12),
            GoldButton('ایستگاه بعد: مارپیچ یادگیری', icon: Icons.rocket_launch_rounded, onTap: _finish),
          ]),
        );
    }
  }

  Widget _check(bool ok, String title, String? sub, VoidCallback? todo, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? SxColor.gold : Colors.transparent, border: Border.all(color: SxColor.gold, width: 2)),
            child: ok ? const Icon(Icons.check_rounded, size: 16, color: SxColor.goldInk) : null,
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
            if (sub != null) Text(sub, style: SxText.caption),
          ])),
          if (trailing != null) trailing,
          if (todo != null) GlassButton('انجام بده', onTap: todo, height: 34),
        ]),
      );
}
