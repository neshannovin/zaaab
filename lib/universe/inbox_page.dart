import 'package:flutter/material.dart';
import '../core/cloud.dart';
import '../core/store.dart';
import '../design/glass.dart';
import '../design/tokens.dart';
import '../groups/group_chat.dart';
import '../groups/group_service.dart';
import '../groups/group_ui.dart';
import '../ui/auth_ui.dart';
import '../ui/common.dart' show push, toast;
import '../ui/mailbox.dart';
import 'exercise.dart';

/// S-09 · ship inbox: requests | chats | rooms (on the real class data).
class InboxPage extends StatefulWidget {
  const InboxPage({super.key});
  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  @override
  void initState() {
    super.initState();
    if (Groups.ready) Groups.refresh();
  }

  Future<void> _respond(SxRequest r, bool ok) async {
    try {
      await Groups.respond(r.id, ok);
      await Groups.refresh();
      if (mounted) toast(context, ok ? 'پذیرفته شد ✓' : 'رد شد');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: DefaultTabController(
          length: 3,
          child: Scaffold(
            backgroundColor: SxColor.space0,
            body: Stack(children: [
              const Positioned.fill(child: WorldBlurBackdrop('assets/art/screens/cockpit_b.webp', dim: 0.2)),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Row(children: [
                          const SxBack(),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('ENDURIX · INBOX', textDirection: TextDirection.ltr, style: SxText.micro.copyWith(letterSpacing: 2, color: SxColor.goldSoft)),
                              Text('پیام‌ها و درخواست‌ها', style: SxText.heading),
                            ]),
                          ),
                        ]),
                      ),
                      TabBar(
                        indicatorColor: SxColor.gold,
                        labelColor: SxColor.ink,
                        unselectedLabelColor: SxColor.soft,
                        dividerColor: SxColor.glassLine,
                        labelStyle: SxText.label.copyWith(fontWeight: FontWeight.w700),
                        tabs: const [Tab(text: 'درخواست‌ها'), Tab(text: 'گفتگوها'), Tab(text: 'اتاق‌ها')],
                      ),
                      Expanded(
                        child: !Cloud.signedIn
                            ? _login(context)
                            : AnimatedBuilder(
                                animation: Listenable.merge([Groups.classes, Groups.requests]),
                                builder: (context, _) => TabBarView(children: [_requests(), _chats(), _rooms()]),
                              ),
                      ),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _login(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        Glass(
          radius: SxRadius.card,
          child: Column(children: [
            Text('برای دیدن پیام‌ها و درخواست‌ها وارد شو', style: SxText.heading, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            GoldButton('ورود به Shavix', onTap: () => push(context, const AuthPage())),
            const SizedBox(height: 8),
            GlassButton('تکالیف (بدون حساب هم کار می‌کند)', emoji: '📬', expand: true, onTap: () => push(context, const MailboxPage())),
          ]),
        ),
      ]);

  Widget _empty(String t) => Padding(padding: const EdgeInsets.all(28), child: Text(t, textAlign: TextAlign.center, style: SxText.body.copyWith(color: SxColor.soft)));

  Widget _requests() {
    final mine = Groups.requests.value.where((r) => r.forMe).toList();
    final other = Groups.requests.value.where((r) => !r.forMe).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      if (mine.isEmpty && other.isEmpty) _empty('درخواست تازه‌ای نداری ✓'),
      for (final r in mine)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Glass(
            radius: SxRadius.card,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(radius: 20, backgroundColor: const Color(0x22FFFFFF), child: Text(r.isInvite ? '🎓' : '🙋', style: const TextStyle(fontSize: 20))),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.isInvite ? '${r.teacherName} · دعوت به ${r.className}' : '${r.userName} · درخواست عضویت در ${r.className}', style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
                    if (r.note.isNotEmpty) Text(r.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: SxText.caption),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: GoldButton('قبول', height: 40, onTap: () => _respond(r, true))),
                const SizedBox(width: 8),
                Expanded(child: GlassButton('رد', expand: true, onTap: () => _respond(r, false))),
              ]),
            ]),
          ),
        ),
      if (other.isNotEmpty) const SxLabel('درخواست‌های فرستاده‌شده'),
      for (final r in other)
        Opacity(
          opacity: 0.7,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass.flat(radius: SxRadius.small, child: Row(children: [
              Expanded(child: Text('${r.className} · در انتظار پاسخ', style: SxText.label)),
              TextButton(
                onPressed: () async {
                  try {
                    await Groups.cancelRequest(r.id);
                    await Groups.refresh();
                  } catch (e) {
                    if (mounted) toast(context, '$e');
                  }
                },
                child: const Text('لغو'),
              ),
            ])),
          ),
        ),
    ]);
  }

  Widget _chats() {
    final cs = Groups.classes.value;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      if (cs.isEmpty) _empty('هنوز عضو خدمه‌ای نیستی؛ یکی پیدا کن یا بساز.'),
      for (final c in cs)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Glass(
            radius: SxRadius.small,
            onTap: () => push(context, ClassChatPage(classId: c.id)).then((_) => setState(() {})),
            child: Row(children: [
              Text(c.emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.name, style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
                Text('${c.teacherName} · ${faNum(c.members.length)} عضو', style: SxText.caption),
              ])),
              if (c.unread > 0) Container(width: 10, height: 10, decoration: const BoxDecoration(color: SxColor.gold, shape: BoxShape.circle)),
            ]),
          ),
        ),
      const SizedBox(height: 6),
      GlassButton('خدمه‌های من', emoji: '👥', expand: true, onTap: () => push(context, const ClassesHome())),
    ]);
  }

  Widget _rooms() => ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Glass(
          radius: SxRadius.card,
          onTap: () => push(context, const MailboxPage()),
          child: Row(children: [
            const Text('📬', style: TextStyle(fontSize: 26)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('تکالیف و آزمون‌ها', style: SxText.label.copyWith(fontWeight: FontWeight.w700)),
              Text(Store.pendingCount == 0 ? 'تکلیف انجام‌نشده‌ای نداری' : '${faNum(Store.pendingCount)} تکلیف منتظر توست', style: SxText.caption),
            ])),
            const Icon(Icons.chevron_left_rounded, color: SxColor.soft),
          ]),
        ),
        const SizedBox(height: 8),
        for (final c in Groups.classes.value)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass(
              radius: SxRadius.small,
              onTap: () => push(context, ClassChatPage(classId: c.id)),
              child: Row(children: [
                Text(c.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(child: Text('اتاق ${c.name} · ${faNum(c.members.length + 1)} نفر', style: SxText.label)),
                Text('بپیوند', style: SxText.label.copyWith(color: SxColor.gold, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
      ]);
}
