import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';
import 'tokens.dart';

/// Lets any page (e.g. a world surface pushed above the shell) switch the
/// shell tab: pops back to the shell first, then selects the tab.
class ShellNav {
  static final ValueNotifier<int> tab = ValueNotifier<int>(0);
  static void go(BuildContext context, int i) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    tab.value = i;
  }
}

/// C14 · the 4-item glass bar of the designs (ت-۳).
class SxNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final Listenable? badges;
  final int Function(int i)? badgeOf;
  const SxNavBar({super.key, required this.index, required this.onTap, this.badges, this.badgeOf});

  static const items = <(IconData, String)>[
    (Icons.home_rounded, 'خانه'),
    (Icons.trending_up_rounded, 'پیشرفت'),
    (Icons.emoji_events_outlined, 'رتبه‌ها'),
    (Icons.settings_rounded, 'تنظیمات'),
  ];

  @override
  Widget build(BuildContext context) {
    Widget row() => Row(children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                label: items[i].$2,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTap(i);
                  },
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Stack(clipBehavior: Clip.none, children: [
                      AnimatedContainer(
                        duration: SxMotion.quick,
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                        decoration: BoxDecoration(
                          color: i == index ? const Color(0x22FFFFFF) : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(items[i].$1, size: 24, color: i == index ? Colors.white : SxColor.soft),
                      ),
                      if ((badgeOf?.call(i) ?? 0) > 0)
                        Positioned(
                          top: -2,
                          right: 6,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 16),
                            height: 16,
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(color: SxColor.danger, borderRadius: BorderRadius.circular(8)),
                            child: Center(child: Text(faNum(badgeOf!(i)), style: const TextStyle(fontFamily: 'AppFont', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700))),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 3),
                    Text(items[i].$2, style: TextStyle(fontFamily: 'AppFont', fontSize: 11, fontWeight: i == index ? FontWeight.w700 : FontWeight.w500, color: i == index ? Colors.white : SxColor.soft)),
                  ]),
                ),
              ),
            ),
        ]);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Glass(
          blur: true,
          radius: SxRadius.nav,
          height: 64,
          padding: EdgeInsets.zero,
          child: badges == null ? row() : ListenableBuilder(listenable: badges!, builder: (context, _) => row()),
        ),
      ),
    );
  }
}

/// Same 4 items as a vertical glass rail (width ≥ 900, ت-۷).
class SxSideRail extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final Listenable? badges;
  final int Function(int i)? badgeOf;
  const SxSideRail({super.key, required this.index, required this.onTap, this.badges, this.badgeOf});
  @override
  Widget build(BuildContext context) {
    Widget col() => Column(children: [
          const SizedBox(height: 16),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [Color(0xFF2C3A7A), Color(0xFF0B0E22)]),
              border: Border.all(color: SxColor.goldSoft.withAlpha(140)),
            ),
            child: const Center(child: Text('S', style: TextStyle(fontFamily: 'AppFont', color: SxColor.gold, fontSize: 22, fontWeight: FontWeight.w900))),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < SxNavBar.items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Tooltip(
                message: SxNavBar.items[i].$2,
                child: SxTap(
                  onTap: () => onTap(i),
                  child: Container(
                    width: 64,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(color: i == index ? const Color(0x22FFFFFF) : Colors.transparent, borderRadius: BorderRadius.circular(16)),
                    child: Column(children: [
                      Badge(
                        isLabelVisible: (badgeOf?.call(i) ?? 0) > 0,
                        label: Text(faNum(badgeOf?.call(i) ?? 0)),
                        child: Icon(SxNavBar.items[i].$1, color: i == index ? Colors.white : SxColor.soft),
                      ),
                      const SizedBox(height: 4),
                      Text(SxNavBar.items[i].$2, style: TextStyle(fontFamily: 'AppFont', fontSize: 11, color: i == index ? Colors.white : SxColor.soft, fontWeight: i == index ? FontWeight.w700 : FontWeight.w500)),
                    ]),
                  ),
                ),
              ),
            ),
          const Spacer(),
        ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
      child: Glass(
        blur: true,
        radius: SxRadius.nav,
        width: 84,
        padding: EdgeInsets.zero,
        child: badges == null ? col() : ListenableBuilder(listenable: badges!, builder: (context, _) => col()),
      ),
    );
  }
}
