import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import '../core/store.dart';
import 'uni_data.dart';

export 'uni_data.dart';

// =====================================================================
//  Art – paths of the clean art + memory-friendly loading.
//   • full scene  assets/art/worlds/<id>.webp   (1536×2752, WebP q88)
//   • thumbnail   assets/art/worlds/<id>_t.webp (480×860)
//   • backdrop    assets/art/worlds/<id>_b.webp (pre-blurred & darkened,
//                 used behind every exercise – zero runtime blur cost)
//  Images are decoded at the size they are shown (ResizeImage), so a
//  phone never decodes the full 4.2-megapixel file twice.
// =====================================================================
class Art {
  static String world(String id) => 'assets/art/worlds/$id.webp';
  static String thumb(String id) => 'assets/art/worlds/${id}_t.webp';
  static String blur(String id) => 'assets/art/worlds/${id}_b.webp';
  static String screen(String name) => 'assets/art/screens/$name.webp';
  static String screenBlur(String name) => 'assets/art/screens/${name}_b.webp';

  /// Decode width for full-screen art on this device.
  static int fullWidth(BuildContext c) {
    final mq = MediaQuery.of(c);
    final w = mq.size.width * mq.devicePixelRatio;
    final h = mq.size.height * mq.devicePixelRatio;
    // cover-fit of a 1536×2752 image: width needed = max(w, h * 1536/2752)
    return min(1536, max(w, h * 0.558).ceil());
  }

  static ImageProvider full(BuildContext c, String path) => ResizeImage(AssetImage(path), width: fullWidth(c));
  static ImageProvider small(String path, {int width = 480}) => ResizeImage(AssetImage(path), width: width);

  static final Set<String> _warm = {};

  /// Pre-decodes a world (full scene + blurred backdrop) – used before a
  /// landing so the surface appears instantly.
  static Future<void> precacheWorld(BuildContext c, String id) async {
    if (_warm.contains(id)) return;
    _warm.add(id);
    if (_warm.length > 6) _warm.remove(_warm.first);
    try {
      await Future.wait([
        precacheImage(full(c, world(id)), c),
        precacheImage(AssetImage(blur(id)), c),
      ]);
    } catch (_) {}
  }

  static Future<void> precacheThumb(BuildContext c, String id) async {
    try {
      await precacheImage(small(thumb(id)), c);
    } catch (_) {}
  }
}

class UniMission {
  final String title;
  final int progress, total, xp;
  final bool claimed;
  const UniMission(this.title, this.progress, this.total, this.xp, this.claimed);
  bool get done => progress >= total;
}

class UniCapsule {
  final String world, text;
  final int day, opensDay;
  const UniCapsule(this.world, this.text, this.day, this.opensDay);
}

// =====================================================================
//  Uni – local state of the universe (all in shared prefs, synced to the
//  account by the existing cloud layer).
// =====================================================================
class Uni {
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  /// World whose (blurred) art is shown behind normal pages, or null for the
  /// animated deep-space backdrop.
  static final ValueNotifier<String?> ambient = ValueNotifier<String?>(null);

  static void _bump() => tick.value++;
  static int get _today => Store.today();

  // ------------------------------------------------------------ companion & suit
  static String get roverName {
    final n = Store.p.getString('uni_rover') ?? '';
    return n.trim().isEmpty ? 'تاز' : n;
  }

  static set roverName(String v) {
    Store.p.setString('uni_rover', v.trim());
    _bump();
  }

  static int get suit => (Store.p.getInt('uni_suit') ?? 0).clamp(0, 7);
  static set suit(int v) {
    Store.p.setInt('uni_suit', v.clamp(0, 7));
    _bump();
  }

  static bool get ambientSound => Store.p.getBool('uni_ambient') ?? true;
  static set ambientSound(bool v) {
    Store.p.setBool('uni_ambient', v);
    _bump();
  }

  // ------------------------------------------------------------ passport
  static bool stamped(String id) => Store.p.getInt('uni_stamp_$id') != null;
  static int get stampCount => kUni.where((w) => stamped(w.id)).length;
  static String stampDate(String id) {
    final d = Store.p.getInt('uni_stamp_$id');
    if (d == null) return '';
    final g = DateTime(2020, 1, 1).add(Duration(days: d));
    final j = toJalali(g);
    return '${j.$1}/${j.$2.toString().padLeft(2, '0')}/${j.$3.toString().padLeft(2, '0')}';
  }

  static void stamp(String id) {
    if (!stamped(id)) Store.p.setInt('uni_stamp_$id', _today);
    visit(id);
  }

  static void visit(String id) {
    Store.p.setInt('uni_seen_$id', _today);
    Store.p.setString('uni_last', id);
    final k = 'uni_wd_$_today';
    final s = (Store.p.getString(k) ?? '').split(',').where((e) => e.isNotEmpty).toSet()..add(id);
    Store.p.setString(k, s.join(','));
    _bump();
  }

  static String? get lastWorld => Store.p.getString('uni_last');
  static int worldsToday() => (Store.p.getString('uni_wd_$_today') ?? '').split(',').where((e) => e.isNotEmpty).length;

  // ------------------------------------------------------------ camps
  static int campRuns(String world, int i) => Store.p.getInt('uni_camp_${world}_$i') ?? 0;
  static bool campDone(String world, int i) => campRuns(world, i) > 0;
  static int campsDone(String world) => [for (var i = 0; i < 6; i++) campDone(world, i)].where((e) => e).length;
  static int currentCamp(String world) {
    for (var i = 0; i < 6; i++) {
      if (!campDone(world, i)) return i;
    }
    return 5;
  }

  static void markCamp(String world, int i) {
    Store.p.setInt('uni_camp_${world}_$i', campRuns(world, i) + 1);
    Store.p.setInt('uni_dc_$_today', campsToday + 1);
    Store.p.setInt('uni_wk_${_today ~/ 7}', campsWeek + 1);
    _bump();
  }

  static int get campsToday => Store.p.getInt('uni_dc_$_today') ?? 0;
  static int get campsWeek => Store.p.getInt('uni_wk_${_today ~/ 7}') ?? 0;
  static int get campsTotal {
    var n = 0;
    for (final w in kUni) {
      n += campsDone(w.id);
    }
    return n;
  }

  /// «واحد ۱ · واحد ۲» – unit 1 = camps 1-3, unit 2 = camps 4-6.
  static int unitOf(String world) => currentCamp(world) < 3 ? 1 : 2;

  // ------------------------------------------------------------ flags, capsules, pins
  static bool flagged(String world) => Store.p.getInt('uni_flag_$world') != null;
  static void plantFlag(String world) {
    Store.p.setInt('uni_flag_$world', _today);
    _bump();
  }

  static List<UniCapsule> get capsules {
    try {
      final l = jsonDecode(Store.p.getString('uni_caps') ?? '[]') as List;
      return [for (final m in l) UniCapsule('${m['w']}', '${m['t']}', (m['d'] as num).toInt(), (m['o'] as num).toInt())];
    } catch (_) {
      return const [];
    }
  }

  static void addCapsule(String world, String text, int days) {
    final l = [
      for (final c in capsules) {'w': c.world, 't': c.text, 'd': c.day, 'o': c.opensDay},
      {'w': world, 't': text, 'd': _today, 'o': _today + days},
    ];
    Store.p.setString('uni_caps', jsonEncode(l));
    _bump();
  }

  static Set<String> get pins => (Store.p.getString('uni_pins') ?? '').split(',').where((e) => e.isNotEmpty).toSet();
  static void togglePin(String fx) {
    final p = pins;
    p.contains(fx) ? p.remove(fx) : p.add(fx);
    Store.p.setString('uni_pins', p.join(','));
    _bump();
  }

  // ------------------------------------------------------------ ghost race
  static int ghostBest(String world) => Store.p.getInt('uni_ghost_$world') ?? 0;
  static void setGhost(String world, int score) {
    if (score > ghostBest(world)) Store.p.setInt('uni_ghost_$world', score);
  }

  // ------------------------------------------------------------ fuel & missions
  static double get fuel => (Store.todayXp / max(1, Store.dailyGoal)).clamp(0.0, 1.0);

  static List<UniMission> missions() {
    final t = _today;
    bool c(int i) => Store.p.getBool('uni_mc_${t}_$i') ?? false;
    final goal = max(1, Store.dailyGoal);
    return [
      UniMission('۳ کمپ را تمام کن', min(3, campsToday), 3, 15, c(0)),
      UniMission('${_fa(goal)} XP امروز بگیر', min(goal, Store.todayXp), goal, 20, c(1)),
      UniMission('در ۲ جهان فرود بیا', min(2, worldsToday()), 2, 10, c(2)),
      UniMission('۱۰ کارت را مرور کن', min(10, Store.count('rev_$t')), 10, 15, c(3)),
      UniMission('یک دانستنی بشنو', min(1, Store.count('fact_$t')), 1, 5, c(4)),
    ];
  }

  static int get missionsDone => missions().where((m) => m.done).length;

  static Future<void> claim(int i) async {
    final m = missions()[i];
    if (!m.done || m.claimed) return;
    await Store.p.setBool('uni_mc_${_today}_$i', true);
    await Store.addXp(m.xp);
    _bump();
  }

  /// Weekly challenges («چالش‌ها»).
  static List<UniMission> challenges() {
    final w = _today ~/ 7;
    bool c(int i) => Store.p.getBool('uni_ch_${w}_$i') ?? false;
    final xpWeek = Store.week().fold<int>(0, (a, b) => a + b);
    return [
      UniMission('۲۰ کمپ در این هفته', min(20, campsWeek), 20, 60, c(0)),
      UniMission('۵۰۰ XP در هفته', min(500, xpWeek), 500, 80, c(1)),
      UniMission('۷ روز پیاپی', min(7, Store.streak), 7, 100, c(2)),
    ];
  }

  static Future<void> claimChallenge(int i) async {
    final m = challenges()[i];
    if (!m.done || m.claimed) return;
    await Store.p.setBool('uni_ch_${_today ~/ 7}_$i', true);
    await Store.addXp(m.xp);
    _bump();
  }

  static int get challengesActive => challenges().where((m) => !m.claimed).length;

  // ------------------------------------------------------------ events
  /// Tonight's galaxy event: a different host world every day at 21:00.
  static UniWorld get eventHost => kUni[(_today * 7 + 3) % kUni.length];
  static DateTime get eventAt {
    final n = DateTime.now();
    final at = DateTime(n.year, n.month, n.day, 21);
    return n.isAfter(at.add(const Duration(minutes: 30))) ? at.add(const Duration(days: 1)) : at;
  }

  /// True from 15 minutes before until 30 minutes after the event.
  static bool get eventSoon {
    final d = eventAt.difference(DateTime.now());
    return d.inMinutes <= 15 && d.inMinutes >= -30;
  }

  static int get eventHoursLeft => max(0, (eventAt.difference(DateTime.now()).inMinutes / 60).ceil());

  /// A visited world that was not opened for more than 3 days → «stormy».
  static String? get stormy {
    String? best;
    var oldest = _today;
    for (final w in kUni) {
      final s = Store.p.getInt('uni_seen_${w.id}');
      if (s == null) continue;
      if (_today - s > 3 && s < oldest) {
        oldest = s;
        best = w.id;
      }
    }
    return best;
  }

  static String _fa(int n) {
    const d = '۰۱۲۳۴۵۶۷۸۹';
    return n.toString().split('').map((c) => d[c.codeUnitAt(0) - 48]).join();
  }

  /// Gregorian → Jalali (year, month, day).
  static (int, int, int) toJalali(DateTime g) {
    final gy = g.year, gm = g.month, gd = g.day;
    const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    final gy2 = gm > 2 ? gy + 1 : gy;
    var days = 355666 + (365 * gy) + ((gy2 + 3) ~/ 4) - ((gy2 + 99) ~/ 100) + ((gy2 + 399) ~/ 400) + gd + gdm[gm - 1];
    var jy = -1595 + (33 * (days ~/ 12053));
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    final jm = days < 186 ? 1 + days ~/ 31 : 7 + (days - 186) ~/ 30;
    final jd = 1 + (days < 186 ? days % 31 : (days - 186) % 30);
    return (jy, jm, jd);
  }
}
