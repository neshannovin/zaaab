import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/cloud.dart';
import '../core/store.dart';
import 'uni_state.dart';

/// One fellow traveller on a world.
class Traveller {
  final String id, name, avatar, world;
  final int suit, wxp, streak;
  const Traveller(this.id, this.name, this.avatar, this.world, this.suit, this.wxp, this.streak);
  factory Traveller.fromJson(Map<String, dynamic> j) => Traveller(
        '${j['user'] ?? j['id'] ?? ''}',
        '${j['name'] ?? 'کاوشگر'}',
        '${j['avatar'] ?? '🧑‍🚀'}',
        '${j['world'] ?? ''}',
        (j['suit'] is num) ? (j['suit'] as num).toInt() : 0,
        (j['wxp'] is num) ? (j['wxp'] as num).toInt() : 0,
        (j['streak'] is num) ? (j['streak'] as num).toInt() : 0,
      );
}

class Ranked {
  final String id, name, avatar;
  final int wxp, rank;
  final bool me;
  const Ranked(this.id, this.name, this.avatar, this.wxp, this.rank, {this.me = false});
}

// =====================================================================
//  Social – presence on worlds + weekly leaderboard (server routes in
//  server/pb_hooks/shavix_worlds.pb.js). Every call is best-effort: when
//  the user is a guest, offline or the server is older, the UI simply
//  shows nobody (never fake people) and nothing throws.
// =====================================================================
class Social {
  static final ValueNotifier<Map<String, int>> counts = ValueNotifier<Map<String, int>>(const {});
  static final ValueNotifier<bool> available = ValueNotifier<bool>(false);
  static bool get online => Cloud.ready && Cloud.signedIn;
  static bool get invisible => Store.p.getBool('uni_invisible') ?? false;
  static set invisible(bool v) {
    Store.p.setBool('uni_invisible', v);
    if (v) leave();
  }

  static Timer? _beat;
  static String? _world;
  static int _lastCounts = 0;

  static int weekXp() => Store.week().fold<int>(0, (a, b) => a + b);

  static Future<Map<String, dynamic>?> _send(String path, {String method = 'POST', Map<String, dynamic> body = const {}, Map<String, dynamic> query = const {}}) async {
    if (!online) return null;
    try {
      final r = await Cloud.pb.send(path, method: method, body: body, query: query).timeout(const Duration(seconds: 8));
      available.value = true;
      if (r is Map) return Map<String, dynamic>.from(r);
      return const {};
    } catch (_) {
      return null;
    }
  }

  /// Counts per world (cached for 60 s).
  static Future<void> refreshCounts({bool force = false}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - _lastCounts < 60000) return;
    _lastCounts = now;
    final r = await _send('/api/shavix/world/stats', method: 'GET');
    final m = r?['counts'];
    if (m is Map) counts.value = {for (final e in m.entries) '${e.key}': (e.value is num) ? (e.value as num).toInt() : 0};
  }

  static Future<void> enter(String world) async {
    _world = world;
    await _ping();
    _beat?.cancel();
    _beat = Timer.periodic(const Duration(seconds: 60), (_) => _ping());
  }

  static Future<void> _ping() async {
    final w = _world;
    if (w == null || invisible) return;
    await _send('/api/shavix/world/presence', body: {
      'world': w,
      'name': Store.name.isEmpty ? Cloud.displayName : Store.name,
      'avatar': Store.avatar,
      'suit': Uni.suit,
      'wxp': weekXp(),
      'streak': Store.streak,
    });
  }

  static Future<void> leave() async {
    _beat?.cancel();
    _beat = null;
    final w = _world;
    _world = null;
    if (w != null) await _send('/api/shavix/world/leave', body: {'world': w});
  }

  static Future<List<Traveller>> here(String world) async {
    final r = await _send('/api/shavix/world/here/$world', method: 'GET');
    final l = r?['items'];
    if (l is! List) return const [];
    final me = Cloud.ready ? Cloud.userId : '';
    return [for (final j in l) if (j is Map) Traveller.fromJson(Map<String, dynamic>.from(j))].where((t) => t.id != me).toList();
  }

  /// scope: 'week' | 'friends'. Always returns the user's own row, computed
  /// from local data, so «تو» is never wrong (blueprint S-22 rule).
  static Future<(List<Ranked>, Ranked)> leaderboard(String scope, {List<String> ids = const []}) async {
    final mine = weekXp();
    final myName = Store.name.isEmpty ? 'تو' : Store.name;
    final r = await _send('/api/shavix/world/leaderboard', method: 'GET', query: {'scope': scope, if (ids.isNotEmpty) 'ids': ids.join(',')});
    final out = <Ranked>[];
    final seen = <String>{};
    final me = Cloud.ready ? Cloud.userId : '';
    final l = r?['top'];
    if (l is List) {
      for (final j in l) {
        if (j is! Map) continue;
        final id = '${j['user'] ?? ''}';
        if (id.isEmpty || seen.contains(id)) continue; // no duplicates
        seen.add(id);
        out.add(Ranked(id, id == me ? myName : '${j['name'] ?? 'کاوشگر'}', id == me ? Store.avatar : '${j['avatar'] ?? '🧑‍🚀'}', id == me ? mine : ((j['wxp'] as num?)?.toInt() ?? 0), 0, me: id == me));
      }
    }
    if (!seen.contains(me) || me.isEmpty) out.add(Ranked(me.isEmpty ? 'me' : me, myName, Store.avatar, mine, 0, me: true));
    out.sort((a, b) => b.wxp.compareTo(a.wxp));
    final ranked = <Ranked>[];
    for (var i = 0; i < out.length; i++) {
      final x = out[i];
      ranked.add(Ranked(x.id, x.name, x.avatar, x.wxp, i + 1, me: x.me));
    }
    final self = ranked.firstWhere((x) => x.me);
    return (ranked, self);
  }
}
