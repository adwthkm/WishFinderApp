import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../clock.dart';
import '../mailbox_service.dart';
import '../models.dart';
import '../security.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_gift.dart';
import 'support_ui.dart';

final _db = FirebaseFirestore.instance;
bool? _adminCache;
String? _adminFor;

int _ms(dynamic v) => (DateTime.tryParse('$v') ?? DateTime.fromMillisecondsSinceEpoch(0)).millisecondsSinceEpoch;
String _localIso(dynamic v) => parseStamp(v).toIso8601String();

/// Is the signed-in account the main admin, or listed in `meta/admins` → `uids`?
/// Only a real answer from the server is remembered (a failed lookup is not).
Future<bool> isSupportAdmin() async {
  final uid = store.user?.authUid;
  if (uid == null) return false;
  if (uid == kAdminUid) return true;
  if (_adminFor == uid && _adminCache != null) return _adminCache!;
  try {
    final d = await _db.collection('meta').doc('admins').get();
    final l = ((d.data()?['uids'] as List?) ?? const []).cast<String>();
    _adminFor = uid;
    _adminCache = l.contains(uid);
    return _adminCache!;
  } catch (_) {
    return false;
  }
}

/// All conversations — for the Wish Finder Support Team only.
class SupportInboxScreen extends StatefulWidget {
  const SupportInboxScreen({super.key});
  @override
  State<SupportInboxScreen> createState() => _SupportInboxScreenState();
}

class _SupportInboxScreenState extends State<SupportInboxScreen> {
  String filter = 'Open';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Support Inbox')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _db.collection('problemReports').orderBy('time', descending: true).limit(150).snapshots(),
          builder: (c, snap) {
            if (snap.hasError) return const EmptyNote('You are not allowed to open the Support Inbox.');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snap.data!.docs.where((d) {
              final s = (d.data()['status'] ?? 'open') as String;
              return filter == 'All' || (filter == 'Closed' ? s == 'closed' : s != 'closed');
            }).toList()
              ..sort((a, b) => _ms(b.data()['time']).compareTo(_ms(a.data()['time'])));
            return Column(children: [
              const Padding(padding: EdgeInsets.fromLTRB(14, 8, 14, 0), child: SupportHeader(showToken: false, subtitle: 'Read and answer user conversations')),
              SizedBox(
                height: 50,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
                  for (final f in const [
                    'Open',
                    'Closed',
                    'All'
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      child: ChoiceChip(label: Text(f), selected: filter == f, selectedColor: C.pink.withAlpha(60), onSelected: (_) => setState(() => filter = f)),
                    ),
                ]),
              ),
              Expanded(
                child: docs.isEmpty
                    ? const EmptyNote('No conversations here.')
                    : ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 24), children: [
                        for (final d in docs) _InboxTile(d)
                      ]),
              ),
            ]);
          },
        ),
      );
}

class _InboxTile extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> d;
  const _InboxTile(this.d);
  @override
  Widget build(BuildContext context) {
    final j = d.data();
    final closed = j['status'] == 'closed';
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: d.reference.collection('replies').snapshots(),
      builder: (c, rs) {
        final replies = [
          ...(rs.data?.docs ?? const [])
        ]..sort((a, b) => _ms(a.data()['time']).compareTo(_ms(b.data()['time'])));
        final waiting = !closed && (replies.isEmpty || replies.last.data()['by'] != 'support');
        final color = closed ? C.sub : (waiting ? C.pinkDark : C.green);
        return GlassCard(
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => push(context, SupportThreadScreen(d.id)),
          child: Row(children: [
            CircleAvatar(backgroundColor: color.withAlpha(30), child: Icon(closed ? Icons.check_circle_outline : (waiting ? Icons.mark_email_unread_rounded : Icons.done_all_rounded), color: color)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${j['category'] ?? 'Report'} · @${j['by'] ?? '?'}', style: ts(14.5, w: FontWeight.w800)),
                Text((j['text'] ?? '') as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.sub)),
                const SizedBox(height: 5),
                Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  TicketChip(j['token'] as String?, light: false),
                  Text('${appTimeAgo(parseStamp(j['time']))} · ${replies.length} repl${replies.length == 1 ? 'y' : 'ies'}', style: ts(11, c: C.sub, w: FontWeight.w600)),
                ]),
              ]),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: color.withAlpha(32), borderRadius: BorderRadius.circular(10)),
              child: Text(closed ? 'Closed' : (waiting ? 'Needs reply' : 'Answered'), style: ts(11, w: FontWeight.w900, c: color)),
            ),
          ]),
        );
      },
    );
  }
}

/// One conversation — reply as "Wish Finder Support Team".
class SupportThreadScreen extends StatefulWidget {
  final String id;
  const SupportThreadScreen(this.id, {super.key});
  @override
  State<SupportThreadScreen> createState() => _SupportThreadScreenState();
}

class _SupportThreadScreenState extends State<SupportThreadScreen> {
  final ctrl = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _send(Map<String, dynamic> report) async {
    final text = cleanText(ctrl.text, max: 2000);
    if (text.isEmpty || busy) return;
    setState(() => busy = true);
    try {
      final ref = _db.collection('problemReports').doc(widget.id);
      await ref.collection('replies').add({
        'by': 'support',
        'authUid': store.user!.authUid,
        'text': text,
        'time': clock.nowStamp.toIso8601String(),
      });
      if (report['status'] != 'closed') {
        await ref.update({
          'status': 'answered'
        });
      }
      final to = report['by'] as String?;
      if (to != null) {
        await _db.collection('notifications').add(AppNotification(to: to, category: 'Events', title: 'Support replied to your report', body: text, time: clock.nowStamp).toJson());
      }
      ctrl.clear();
    } catch (_) {
      if (mounted) toast(context, 'Could not send the reply. Are you listed in meta/admins?');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _setStatus(bool close) async {
    try {
      await _db.collection('problemReports').doc(widget.id).update({
        'status': close ? 'closed' : 'open'
      });
    } catch (_) {
      if (mounted) toast(context, 'Could not update the report.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Support chat')),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _db.collection('problemReports').doc(widget.id).snapshots(),
          builder: (c, rep) {
            if (rep.hasError) return const EmptyNote('You are not allowed to open this conversation.');
            final j = rep.data?.data();
            if (j == null) return const Center(child: CircularProgressIndicator());
            final closed = j['status'] == 'closed';
            final canGift = store.me.username == kMainAdmin;
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Column(children: [
                  SupportHeader(token: j['token'] as String?, subtitle: 'From @${j['by'] ?? '?'} · ID ${j['userId'] ?? '?'}'),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: GradBtn(closed ? 'REOPEN' : 'CLOSE', icon: closed ? Icons.lock_open_rounded : Icons.check_circle_outline, height: 38, fontSize: 12.5, gradient: closed ? C.cyanGrad : C.pinkGrad, onTap: () => _setStatus(!closed))),
                    if (canGift) ...[
                      const SizedBox(width: 8),
                      Expanded(child: GradBtn('SEND COINS', icon: Icons.card_giftcard_rounded, height: 38, fontSize: 12.5, gradient: C.goldGrad, onTap: () => push(context, AdminGiftScreen(username: j['by'] as String?)))),
                    ],
                  ]),
                ]),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _db.collection('problemReports').doc(widget.id).collection('replies').snapshots(),
                  builder: (c, rs) {
                    final docs = [
                      ...(rs.data?.docs ?? const [])
                    ]..sort((a, b) => _ms(a.data()['time']).compareTo(_ms(b.data()['time'])));
                    return ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), children: [
                      SupportBubble(text: (j['text'] ?? '') as String, time: _localIso(j['time']), team: false, right: false, who: '@${j['by'] ?? 'user'} · ${j['category'] ?? 'Report'}'),
                      for (final r in docs)
                        SupportBubble(
                          text: (r.data()['text'] ?? '') as String,
                          time: _localIso(r.data()['time']),
                          team: r.data()['by'] == 'support',
                          right: r.data()['by'] == 'support',
                          who: r.data()['by'] == 'support' ? 'Wish Finder Support Team (you)' : '@${j['by'] ?? 'user'}',
                        ),
                    ]);
                  },
                ),
              ),
              SupportInputBar(controller: ctrl, onSend: busy ? null : () => _send(j), hint: 'Reply as Support Team…'),
            ]);
          },
        ),
      );
}
