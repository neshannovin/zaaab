import 'package:flutter/material.dart';
import '../classroom/class_ui.dart';
import '../core/store.dart';
import '../cosmos/cosmos_ui.dart';
import '../data/vocab.dart';
import '../design/glass.dart';
import '../groups/group_ui.dart';
import '../groups/share.dart' show hubPage;
import '../series/series_ui.dart';
import '../ui/achievements.dart';
import '../ui/common.dart';
import '../ui/labs_v3.dart';
import '../ui/mailbox.dart';
import '../ui/pages.dart';
import '../ui/placement.dart';
import '../ui/vocab_ui.dart';
import 'review_page.dart';
import 'uni_state.dart';

/// Wraps a former tab page (it has no AppBar) with a floating glass back
/// button, so it works when opened from a world.
class SpaceTabPage extends StatelessWidget {
  final Widget child;
  const SpaceTabPage({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: child),
        PositionedDirectional(top: MediaQuery.paddingOf(context).top + 8, end: 12, child: const SxBack()),
      ]);
}

class LabsPage extends StatelessWidget {
  const LabsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('آزمایشگاه‌ها')),
        body: ListView(padding: const EdgeInsets.all(16), children: const [LabsV3Section()]),
      );
}

/// Section page of a world (the «open» idea = enter the main part).
Widget? sectionPage(String id) {
  switch (id) {
    case 'classes':
      return const ClassesHome();
    case 'vocab':
      return const SpaceTabPage(child: VocabHome());
    case 'series':
      return const SeriesHub(standalone: true);
    case 'skills':
      return const SpaceTabPage(child: SkillsPage());
    case 'placement':
      return const PlacementTest();
    case 'review':
      return const TodayReviewPage();
    case 'mailbox':
      return const MailboxPage();
    case 'labs':
      return const LabsPage();
    case 'atlas':
      return const CosmosExplorer();
    case 'achievements':
      return const AchievementsPage();
  }
  return hubPage(id);
}

Future<void> openSection(BuildContext context, String id) async {
  if (id == 'review' && Store.dueIds().where((e) => Vocab.byId.containsKey(e)).isEmpty) {
    toast(context, 'امروز کارتی برای مرور نمانده ✓ از ساحل واژه‌ها درس تازه بگیر.');
    return;
  }
  final p = sectionPage(id);
  if (p == null) return;
  final prev = Uni.ambient.value;
  Uni.ambient.value = id;
  await push(context, p);
  Uni.ambient.value = prev;
}

/// Shortcuts of the progress page (old tabs: vocab, cinema, skills, class).
Future<void> openClassLobby(BuildContext context) => push(context, const ClassLobby());
