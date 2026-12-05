import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../account_status.dart';
import '../error_reporter.dart';
import '../mailbox_service.dart';
import '../models.dart';
import '../safe_dispose.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_accounts.dart';
import 'branding.dart';
import 'profile.dart';
import 'report_content.dart';

/// True for the main admin account.
bool isMainAdminUser(AppUser u) => u.authUid == kAdminUid;

class _Rep {
  final String id, by, against, reason;
  final DateTime time;
  _Rep(this.id, this.by, this.against, this.reason, this.time);
}

/// Main admin only: USER REPORTS and STORIES & MESSAGES, each with PROFILE, REPLY, SUSPEND / DISABLE and DISMISS.
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});
  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  List<_Rep> list = [];
  List<ContentReport> items = [];
  bool loading = true;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final snap = await FirebaseFirestore.instance.collection('reports').limit(200).get();
      final l = <_Rep>[];
      for (final d in snap.docs) {
        final j = d.data();
        l.add(_Rep(d.id, '${j['by'] ?? ''}', '${j['against'] ?? ''}', '${j['reason'] ?? ''}', parseStamp(j['time'])));
      }
      l.sort((a, b) => b.time.compareTo(a.time));
      final c = await contentReports.listAll();
      if (!mounted) return;
      setState(() {
        list = l;
        items = c;
        loading = false;
      });
    } catch (e, s) {
      reportError(e, s, where: 'admin reports load');
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _restrict(String username) async {
    final u = await accountStatus.findUser(username);
    if (!mounted) return;
    if (u == null) {
      toast(context, 'That account no longer exists.');
      return;
    }
    if (isMainAdminUser(u)) {
      toast(context, 'The main admin account cannot be restricted.');
      return;
    }
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => AccountActionScreen(u)));
    if (!mounted) return;
    if (done == true) toast(context, '@${u.username} was restricted.');
  }

  Future<void> _reply(String reporter) async {
    final ru = await accountStatus.findUser(reporter);
    if (!mounted) return;
    if (ru == null) {
      toast(context, 'The reporter no longer exists.');
      return;
    }
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Reply to @${ru.username}'),
        content: TextField(controller: c, maxLines: 4, maxLength: 400, decoration: const InputDecoration(hintText: 'Your answer (arrives in their Mailbox)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('CANCEL')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('SEND')),
        ],
      ),
    );
    final text = c.text.trim();
    disposeLater([
      c
    ]);
    if (ok != true || !mounted) return;
    if (text.length < 5) {
      toast(context, 'Write a short answer first.');
      return;
    }
    final e = await mailbox.sendAdminGiftMany(to: [
      (
        uid: ru.authUid,
        username: ru.username
      )
    ], coins: 0, message: text, reason: 'Custom');
    if (!mounted) return;
    toast(context, e ?? 'Reply sent to @${ru.username}.');
  }

  Future<void> _dismissUser(_Rep r) async {
    final ok = await confirmDialog(context, title: 'Dismiss this report?', message: 'It is removed from the list.', confirmLabel: 'Dismiss', danger: true);
    if (!ok || !mounted) return;
    try {
      await FirebaseFirestore.instance.collection('reports').doc(r.id).delete();
    } catch (e, s) {
      reportError(e, s, where: 'dismiss report');
    }
    _load();
  }

  Future<void> _dismissContent(ContentReport r) async {
    final ok = await confirmDialog(context, title: 'Dismiss this report?', message: 'It is removed from the list.', confirmLabel: 'Dismiss', danger: true);
    if (!ok || !mounted) return;
    await contentReports.dismiss(r.id);
    _load();
  }

  static const _redGrad = LinearGradient(colors: [
    Color(0xFFFF8A5B),
    Color(0xFFFF3B5C)
  ]);

  Widget _userTile(_Rep r) => GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.flag_rounded, color: Colors.red, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('@${r.against}', style: ts(16, w: FontWeight.w900))),
            Text(appTimeAgo(r.time), style: ts(11, c: C.sub, w: FontWeight.w600)),
          ]),
          const SizedBox(height: 2),
          Text('Reported by @${r.by}', style: ts(12, c: C.sub)),
          const SizedBox(height: 6),
          _reasonChip(r.reason),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: GradBtn('PROFILE', icon: Icons.person_rounded, gradient: C.cyanGrad, height: 40, fontSize: 12.5, onTap: () => push(context, UserProfileScreen(r.against)))),
            const SizedBox(width: 8),
            Expanded(child: GradBtn('REPLY', icon: Icons.reply_rounded, height: 40, fontSize: 12.5, onTap: () => _reply(r.by))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(flex: 2, child: GradBtn('SUSPEND / DISABLE', icon: Icons.gpp_bad_rounded, gradient: _redGrad, height: 40, fontSize: 12.5, onTap: () => _restrict(r.against))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () => _dismissUser(r), child: const Text('DISMISS'))),
          ]),
        ]),
      );

  Widget _reasonChip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: C.pink.withAlpha(25), borderRadius: BorderRadius.circular(12)),
        child: Text(t, style: ts(12.5, w: FontWeight.w800, c: C.pinkDark)),
      );

  Widget _contentTile(ContentReport r) => GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(r.kind == 'story' ? Icons.auto_awesome : Icons.chat_bubble_outline_rounded, color: Colors.red, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('${r.kindLabel} · @${r.against}', style: ts(15.5, w: FontWeight.w900))),
            Text(appTimeAgo(r.time), style: ts(11, c: C.sub, w: FontWeight.w600)),
          ]),
          const SizedBox(height: 2),
          Text('Reported by @${r.by}', style: ts(12, c: C.sub)),
          const SizedBox(height: 6),
          _reasonChip(r.reason),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.red.withAlpha(14), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red.withAlpha(60))),
            child: Text(r.preview.isEmpty ? '(no text — a photo or colour story)' : r.preview, style: ts(13, w: FontWeight.w600)),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: GradBtn('PROFILE', icon: Icons.person_rounded, gradient: C.cyanGrad, height: 40, fontSize: 12.5, onTap: () => push(context, UserProfileScreen(r.against)))),
            const SizedBox(width: 8),
            Expanded(child: GradBtn('REPLY', icon: Icons.reply_rounded, height: 40, fontSize: 12.5, onTap: () => _reply(r.by))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(flex: 2, child: GradBtn('SUSPEND / DISABLE', icon: Icons.gpp_bad_rounded, gradient: _redGrad, height: 40, fontSize: 12.5, onTap: () => _restrict(r.against))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () => _dismissContent(r), child: const Text('DISMISS'))),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (store.user?.authUid != kAdminUid) {
      return Scaffold(appBar: AppBar(title: const Text('Reports')), body: const EmptyNote('Only the admin can see this page.'));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Reports (Admin)'), actions: [
        IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _load)
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: PillTabs<int>(
            items: [
              (
                0,
                list.isEmpty ? 'USER REPORTS' : 'USERS (${list.length})',
                Icons.flag_rounded
              ),
              (
                1,
                items.isEmpty ? 'STORIES & MESSAGES' : 'STORIES & MSGS (${items.length})',
                Icons.chat_bubble_outline_rounded
              ),
            ],
            value: tab,
            onChanged: (v) => setState(() => tab = v),
          ),
        ),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : tab == 0
                  ? (list.isEmpty
                      ? const EmptyNote('No user reports.')
                      : ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 28), children: [
                          for (final r in list) _userTile(r)
                        ]))
                  : (items.isEmpty
                      ? const EmptyNote('No story or message reports.')
                      : ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 28), children: [
                          for (final r in items) _contentTile(r)
                        ])),
        ),
      ]),
    );
  }
}
