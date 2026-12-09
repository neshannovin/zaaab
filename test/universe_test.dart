import 'package:flutter_test/flutter_test.dart';
import 'package:shavix/universe/uni_data.dart';

/// Blueprint §11-2: 19 worlds, 6 camps, 10 ideas, 15 wonders, 12 words and
/// 3 views each; every wormhole / travel target exists.
void main() {
  test('19 worlds with complete data', () {
    expect(kUni.length, 19);
    final ids = <String>{};
    for (final w in kUni) {
      expect(ids.add(w.id), isTrue, reason: 'duplicate ${w.id}');
      expect(w.camps.length, 6, reason: w.id);
      expect(w.camps.length + w.acts.length, 10, reason: w.id);
      expect(w.wonders.length, 15, reason: w.id);
      expect(w.words.length, 12, reason: w.id);
      expect(w.views.length, 3, reason: w.id);
      for (final c in w.camps) {
        expect(c.x, inInclusiveRange(0.0, 1.0));
        expect(c.y, inInclusiveRange(0.0, 1.0));
      }
    }
  });

  test('wormholes and travel ideas point to real worlds', () {
    for (final w in kUni) {
      if (w.worm.isNotEmpty) expect(kUniById.containsKey(w.worm), isTrue, reason: '${w.id} → ${w.worm}');
      for (final e in [...w.camps.map((c) => c.engine), ...w.acts.map((a) => a.engine)]) {
        if (e.startsWith('travel:')) expect(kUniById.containsKey(e.split(':')[1]), isTrue, reason: '${w.id}: $e');
      }
    }
  });

  test('all idea engines are implemented', () {
    const known = {'open', 'quiz', 'ghost', 'rain', 'say', 'listen', 'spell', 'write', 'duel', 'focus', 'capsule', 'fact', 'flag', 'postcard', 'mission', 'pod', 'beacon', 'travel'};
    for (final w in kUni) {
      for (final e in [...w.camps.map((c) => c.engine), ...w.acts.map((a) => a.engine)]) {
        expect(known.contains(e.split(':').first), isTrue, reason: '${w.id}: $e');
      }
    }
  });
}
