import 'package:flutter/material.dart';
import '../core/cloud.dart';
import '../core/store.dart';
import '../design/figures.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import '../ui/auth_ui.dart';
import '../ui/common.dart' show push;
import '../ui/pages.dart';
import '../ui/placement.dart';
import '../ui/space.dart';
import 'progress_page.dart' show rankFa;
import 'social.dart';
import 'uni_state.dart';
import 'worlds_gallery.dart';

/// S-37 · profile & settings (all old options stay one tap away).
class SpaceSettingsPage extends StatefulWidget {
  const SpaceSettingsPage({super.key});
  @override
  State<SpaceSettingsPage> createState() => _SpaceSettingsPageState();
}

class _SpaceSettingsPageState extends State<SpaceSettingsPage> {
  Future<void> _renameRover() async {
    final c = TextEditingController(text: Uni.roverName);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اسم همراهت'),
        content: TextField(controller: c, autofocus: true, maxLength: 16, decoration: const InputDecoration(hintText: 'تاز')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بی‌خیال')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('ذخیره')),
        ],
      ),
    );
    if (v != null) setState(() => Uni.roverName = v);
  }

  Widget _row(String emoji, String title, {String? sub, Widget? trailing, VoidCallback? onTap}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Glass(
          radius: SxRadius.small,
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
              if (sub != null) Text(sub, style: SxText.caption),
            ])),
            trailing ?? (onTap != null ? const Icon(Icons.chevron_left_rounded, color: SxColor.soft) : const SizedBox()),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: Store.tick,
        builder: (context, _, __) => Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 110), children: [
                    // helmet header with a gold visor reflection
                    Center(
                      child: Container(
                        width: 128,
                        height: 128,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(colors: [Color(0xFFFFFFFF), Color(0xFFC9CDD8), Color(0xFF6B7080)], stops: [0, 0.7, 1]),
                          boxShadow: sxGlow(SxColor.gold),
                        ),
                        child: Center(
                          child: Container(
                            width: 96,
                            height: 82,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(44),
                              gradient: const LinearGradient(colors: [Color(0xFFFFE9A8), Color(0xFFE0A63A), Color(0xFF6B4410)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                            ),
                            child: Center(child: Text(Store.avatar, style: const TextStyle(fontSize: 44))),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(child: Text('${Store.name.isEmpty ? 'کاوشگر' : Store.name} · ${rankFa(Store.xp)}', style: SxText.title)),
                    Center(child: Text(Cloud.signedIn ? (Cloud.email.isEmpty ? 'حساب Shavix' : Cloud.email) : 'مهمان (بدون حساب)', textDirection: TextDirection.ltr, style: SxText.caption)),
                    const SizedBox(height: 14),
                    const SxLabel('هم‌سفرها'),
                    _row('🫥', 'حالت نامرئی', sub: 'دیگران تو را روی جهان‌ها نمی‌بینند', trailing: Switch(value: Social.invisible, onChanged: (v) => setState(() => Social.invisible = v))),
                    _row('🎨', 'رنگ لباس فضانورد', trailing: Wrap(spacing: 4, children: [
                      for (var i = 0; i < kSuitColors.length; i++)
                        GestureDetector(
                          onTap: () => setState(() => Uni.suit = i),
                          child: Container(width: 20, height: 20, decoration: BoxDecoration(color: kSuitColors[i], shape: BoxShape.circle, border: Border.all(color: Uni.suit == i ? Colors.white : Colors.transparent, width: 2))),
                        ),
                    ])),
                    _row('🤖', 'همراه: ${Uni.roverName}', sub: 'اسمش را خودت انتخاب کن', onTap: _renameRover),
                    const SxLabel('یادگیری'),
                    _row('🗣️', 'صدا', trailing: SegmentedButton<String>(
                      segments: const [ButtonSegment(value: 'en-GB', label: Text('بریتانیایی')), ButtonSegment(value: 'en-US', label: Text('آمریکایی'))],
                      selected: {Store.accent},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) => setState(() => Store.accent = s.first),
                    )),
                    _row('⛽', 'هدف روزانه: ${faNum(Store.dailyGoal)} XP', trailing: Wrap(spacing: 4, children: [
                      for (final g in const [30, 60, 100, 150])
                        ChoiceChip(label: Text(faNum(g)), selected: Store.dailyGoal == g, onSelected: (_) => setState(() => Store.dailyGoal = g)),
                    ])),
                    _row('🧭', 'آزمون تعیین سطح', sub: Store.placed ? 'سطح فعلی: ${Store.levelName(Store.level)}' : 'هنوز انجام نشده', onTap: () => push(context, const PlacementTest())),
                    const SxLabel('ظاهر'),
                    _row('🪐', 'ظاهر برنامه', trailing: DropdownButton<String>(
                      value: Store.theme.value,
                      underline: const SizedBox(),
                      dropdownColor: SxColor.glassStrong,
                      items: const [
                        DropdownMenuItem(value: 'space', child: Text('فضا')),
                        DropdownMenuItem(value: 'autumn', child: Text('پاییز')),
                        DropdownMenuItem(value: 'winter', child: Text('زمستان')),
                        DropdownMenuItem(value: 'light', child: Text('روشن')),
                        DropdownMenuItem(value: 'dark', child: Text('تیره')),
                      ],
                      onChanged: (v) {
                        if (v != null) Store.setTheme(v);
                      },
                    )),
                    _row('🐢', 'حرکت کم', sub: 'انیمیشن‌های بی‌پایان، لرزش و تونل نور خاموش می‌شوند', trailing: ValueListenableBuilder<bool>(
                      valueListenable: Space.animate,
                      builder: (context, on, _) => Switch(value: !on, onChanged: (v) => Space.setAnimate(!v)),
                    )),
                    _row('✨', 'شیشه‌ی مات (blur)', sub: 'در گوشی‌های ضعیف خاموش کن تا سریع‌تر شود', trailing: ValueListenableBuilder<bool>(
                      valueListenable: SxPerf.blur,
                      builder: (context, on, _) => Switch(value: on, onChanged: (v) => SxPerf.blur.value = v),
                    )),
                    _row('🏠', 'خانه‌ی مارپیچ کهکشانی', sub: 'خاموش = فهرست ساده', trailing: ValueListenableBuilder<bool>(
                      valueListenable: Store.galaxyView,
                      builder: (context, on, _) => Switch(value: on, onChanged: Store.setGalaxyView),
                    )),
                    _row('📖', 'راهنمای کهکشان', sub: 'هر جهان کدام بخش برنامه است', onTap: () => push(context, const WorldsGalleryPage())),
                    const SxLabel('حساب'),
                    _row('👤', Cloud.signedIn ? 'حساب و خروج' : 'ورود یا ساخت حساب', onTap: () => push(context, const AuthPage())),
                    _row('⚙️', 'همه‌ی تنظیمات دیگر', sub: 'نام، آواتار، پشتیبان‌گیری، ابزار استاد و …', onTap: () => push(context, const ProfilePage())),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}
