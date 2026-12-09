import 'package:flutter/material.dart';
import '../core/cloud.dart';
import '../core/store.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import '../groups/group_service.dart';
import '../ui/auth_ui.dart';
import '../ui/common.dart' show push;
import 'social.dart';

/// S-22 · leaderboard: this week · friends · my class. Rules: no duplicate
/// names, continuous ranks, «تو» always from the user's own data.
class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});
  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  int tab = 0;
  Future<(List<Ranked>, Ranked)>? _f;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _f = switch (tab) {
        0 => Social.leaderboard('week'),
        1 => Social.leaderboard('friends'),
        _ => _classBoard(),
      };
    });
  }

  Future<(List<Ranked>, Ranked)> _classBoard() async {
    final me = Cloud.ready ? Cloud.userId : '';
    final out = <Ranked>[];
    final cs = Groups.classes.value;
    if (cs.isNotEmpty && Groups.ready) {
      try {
        final rows = await Groups.board(cs.first.id);
        final seen = <String>{};
        for (final r in rows) {
          final id = '${r['id']}';
          if (seen.contains(id)) continue;
          seen.add(id);
          final isMe = id == me || r['me'] == true;
          out.add(Ranked(id, isMe ? (Store.name.isEmpty ? 'تو' : Store.name) : '${r['name']}', isMe ? Store.avatar : '🧑‍🚀', isMe ? Store.xp : ((r['xp'] as num?)?.toInt() ?? 0), 0, me: isMe));
        }
      } catch (_) {}
    }
    if (!out.any((x) => x.me)) out.add(Ranked(me.isEmpty ? 'me' : me, Store.name.isEmpty ? 'تو' : Store.name, Store.avatar, Store.xp, 0, me: true));
    out.sort((a, b) => b.wxp.compareTo(a.wxp));
    final ranked = [for (var i = 0; i < out.length; i++) Ranked(out[i].id, out[i].name, out[i].avatar, out[i].wxp, i + 1, me: out[i].me)];
    return (ranked, ranked.firstWhere((x) => x.me));
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('LEADERBOARD', textDirection: TextDirection.ltr, style: SxText.micro.copyWith(letterSpacing: 2)),
                          Text('رتبه‌ها', style: SxText.title),
                        ]),
                      ),
                      GlassIconButton(Icons.refresh_rounded, tooltip: 'تازه کردن', onTap: _load),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Glass(
                      radius: SxRadius.pill,
                      padding: const EdgeInsets.all(4),
                      child: Row(children: [
                        for (final (i, l) in const [(0, 'این هفته'), (1, 'دوستان'), (2, 'کلاس من')])
                          Expanded(
                            child: SxTap(
                              onTap: () {
                                tab = i;
                                _load();
                              },
                              child: AnimatedContainer(
                                duration: SxMotion.quick,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(borderRadius: BorderRadius.circular(SxRadius.pill), color: tab == i ? SxColor.gold : Colors.transparent),
                                child: Text(l, textAlign: TextAlign.center, style: SxText.label.copyWith(fontWeight: FontWeight.w700, color: tab == i ? SxColor.goldInk : SxColor.soft)),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                  Expanded(
                    child: FutureBuilder<(List<Ranked>, Ranked)>(
                      future: _f,
                      builder: (context, snap) {
                        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: SxColor.gold));
                        final (list, me) = snap.data!;
                        return _board(context, list, me);
                      },
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _board(BuildContext context, List<Ranked> list, Ranked me) {
    final top = list.take(3).toList();
    final rest = list.skip(3).take(47).toList();
    final meVisible = me.rank <= 50;
    return Stack(children: [
      ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 180), children: [
        if (!Social.online && tab < 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Glass(
              radius: SxRadius.card,
              child: Column(children: [
                Text('برای دیدن رتبه‌ی بقیه وارد حساب شو', style: SxText.heading),
                const SizedBox(height: 10),
                GoldButton('ورود به حساب', onTap: () => push(context, const AuthPage())),
              ]),
            ),
          ),
        if (tab == 1 && list.length <= 1)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('هنوز دوستی اضافه نکرده‌ای؛ در جهان‌ها برای هم‌سفرها دست تکان بده و دوست شو.', textAlign: TextAlign.center, style: SxText.body.copyWith(color: SxColor.soft))),
        // podium
        SizedBox(
          height: 190,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: top.length > 1 ? _podium(top[1], 120, const Color(0xFFC9CDD8)) : const SizedBox()),
            Expanded(child: top.isNotEmpty ? _podium(top[0], 150, SxColor.gold) : const SizedBox()),
            Expanded(child: top.length > 2 ? _podium(top[2], 100, const Color(0xFFD9925A)) : const SizedBox()),
          ]),
        ),
        const SizedBox(height: 12),
        for (final r in rest) Padding(padding: const EdgeInsets.only(bottom: 6), child: _row(r)),
      ]),
      if (!meVisible) Positioned(left: 16, right: 16, bottom: 96, child: _row(me)),
    ]);
  }

  Widget _podium(Ranked r, double h, Color c) => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        Text(r.avatar, style: const TextStyle(fontSize: 28)),
        Text(r.me ? '${r.name} (تو)' : r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(fontWeight: FontWeight.w700, color: r.me ? SxColor.gold : SxColor.ink)),
        Text('${faGroup(r.wxp)} XP', style: SxText.micro),
        const SizedBox(height: 4),
        Container(
          height: h - 70,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.withAlpha(150), c.withAlpha(30)]),
            border: Border.all(color: c.withAlpha(160)),
          ),
          child: Center(child: Text(faNum(r.rank), style: SxText.display.copyWith(color: c))),
        ),
      ]);

  Widget _row(Ranked r) => Glass(
        radius: SxRadius.small,
        strong: r.me,
        borderColor: r.me ? SxColor.gold : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(children: [
          SizedBox(width: 30, child: Text('#${faNum(r.rank)}', style: SxText.label.copyWith(color: SxColor.soft))),
          Text(r.avatar, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(child: Text(r.me ? '${r.name} · تو' : r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: SxText.label.copyWith(fontWeight: FontWeight.w700, color: r.me ? SxColor.gold : SxColor.ink))),
          Text('${faGroup(r.wxp)} XP', style: SxText.label),
        ]),
      );
}
