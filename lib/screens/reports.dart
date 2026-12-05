import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../clock.dart';
import '../safe_dispose.dart';
import '../models.dart';
import '../security.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'support_ui.dart';

const List<String> kReportTopics = [
  'Bug / crash',
  'Account',
  'Coins & rewards',
  'Abuse / safety',
  'Suggestion',
  'Other'
];

final _reports = FirebaseFirestore.instance.collection('problemReports');

/// The real moment of a stored time (for sorting).
int _ms(dynamic v) => (DateTime.tryParse('$v') ?? DateTime.fromMillisecondsSinceEpoch(0)).millisecondsSinceEpoch;

/// A stored time as plain wall-clock text in the reader's COUNTRY time.
String _localIso(dynamic v) => parseStamp(v).toIso8601String();

/// Report a Problem: your conversations with the Wish Finder Support Team.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final me = store.me;
    final uid = store.user!.authUid;
    return Scaffold(
      appBar: AppBar(title: const Text('Report a Problem')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _reports.where('authUid', isEqualTo: uid).snapshots(),
        builder: (c, snap) {
          final docs = [
            ...(snap.data?.docs ?? const [])
          ]..sort((a, b) => _ms(b.data()['time']).compareTo(_ms(a.data()['time'])));
          return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
            const SupportHeader(showToken: false, subtitle: 'Tell us what went wrong — we answer right here'),
            const SupportNotice(),
            const SizedBox(height: 12),
            GradBtn('NEW REPORT', icon: Icons.add_comment_rounded, height: 48, fontSize: 15, onTap: () => _newReport(context, me)),
            const SizedBox(height: 16),
            Text('Your conversations', style: ts(16, w: FontWeight.w900)),
            const SizedBox(height: 8),
            if (snap.connectionState == ConnectionState.waiting && docs.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
            if (snap.hasError) const EmptyNote('Could not load your reports.'),
            if (!snap.hasError && docs.isEmpty && snap.connectionState != ConnectionState.waiting) const EmptyNote('You have not sent any reports yet.'),
            for (final d in docs) _ReportTile(d),
          ]);
        },
      ),
    );
  }

  Future<void> _newReport(BuildContext context, AppUser me) async {
    final ctrl = TextEditingController();
    var topic = kReportTopics.first;
    var busy = false;
    String? error;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => StatefulBuilder(builder: (sheet, setSheet) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.of(sheet).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5)))),
              const SizedBox(height: 14),
              Text('New report', style: ts(22, w: FontWeight.w900)),
              const SizedBox(height: 10),
              Text('What is it about?', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in kReportTopics) ChoiceChip(label: Text(t), selected: topic == t, selectedColor: C.pink.withAlpha(55), onSelected: (_) => setSheet(() => topic = t)),
              ]),
              const SizedBox(height: 12),
              TextField(controller: ctrl, maxLines: 5, maxLength: 3000, decoration: const InputDecoration(hintText: 'Describe what went wrong…')),
              if (error != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800))),
              GradBtn(busy ? 'SENDING…' : 'SEND REPORT',
                  icon: Icons.send_rounded,
                  height: 50,
                  fontSize: 16,
                  onTap: busy
                      ? null
                      : () async {
                          final text = cleanText(ctrl.text, max: 3000);
                          if (text.length < 5) {
                            setSheet(() => error = 'Please describe the problem (at least 5 characters).');
                            return;
                          }
                          setSheet(() {
                            busy = true;
                            error = null;
                          });
                          try {
                            final token = await newTicketToken();
                            await _reports.add({
                              'authUid': store.user!.authUid,
                              'by': me.username,
                              'userId': me.userId,
                              'email': store.currentEmail,
                              'category': topic,
                              'text': text,
                              'token': token,
                              'status': 'open',
                              'time': clock.nowStamp.toIso8601String(),
                            });
                            if (sheet.mounted) Navigator.pop(sheet);
                            if (context.mounted) {
                              showDoneAlert(context, title: 'Report sent!', message: 'Thank you. The Wish Finder Support Team will reply here.\n\nYour Ticket ID: $token');
                            }
                          } catch (_) {
                            setSheet(() {
                              busy = false;
                              error = 'Could not send the report. Please try again.';
                            });
                          }
                        }),
            ]),
          ),
        );
      }),
    );
    disposeLater([
      ctrl
    ]);
  }
}

class _ReportTile extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> d;
  const _ReportTile(this.d);

  @override
  Widget build(BuildContext context) {
    final j = d.data();
    final status = (j['status'] ?? 'open') as String;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: d.reference.collection('replies').snapshots(),
      builder: (c, rs) {
        final replies = rs.data?.docs ?? const [];
        final answered = replies.any((r) => r.data()['by'] == 'support');
        final label = status == 'closed' ? 'Closed' : (answered ? 'Replied' : 'Open');
        final color = status == 'closed' ? C.sub : (answered ? C.green : C.cyanDark);
        return GlassCard(
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => push(context, ReportThreadScreen(d.id)),
          gradient: answered && status != 'closed'
              ? const LinearGradient(colors: [
                  Color(0xFFE6F9EC),
                  Color(0xFFD9F6FF)
                ])
              : null,
          child: Row(children: [
            CircleAvatar(backgroundColor: color.withAlpha(30), child: Icon(answered ? Icons.mark_chat_read_rounded : Icons.hourglass_top_rounded, color: color)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((j['category'] ?? 'Report') as String, style: ts(14.5, w: FontWeight.w800)),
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
              child: Text(label, style: ts(11.5, w: FontWeight.w900, c: color)),
            ),
          ]),
        );
      },
    );
  }
}

/// One conversation with the Wish Finder Support Team.
class ReportThreadScreen extends StatefulWidget {
  final String id;
  const ReportThreadScreen(this.id, {super.key});
  @override
  State<ReportThreadScreen> createState() => _ReportThreadScreenState();
}

class _ReportThreadScreenState extends State<ReportThreadScreen> {
  final ctrl = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = cleanText(ctrl.text, max: 2000);
    if (text.isEmpty || busy) return;
    setState(() => busy = true);
    try {
      await _reports.doc(widget.id).collection('replies').add({
        'by': 'user',
        'authUid': store.user!.authUid,
        'text': text,
        'time': clock.nowStamp.toIso8601String(),
      });
      ctrl.clear();
    } catch (_) {
      if (mounted) toast(context, 'Could not send. Please try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Support chat')),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _reports.doc(widget.id).snapshots(),
          builder: (c, rep) {
            if (rep.hasError) return const EmptyNote('Could not open this conversation.');
            final j = rep.data?.data();
            if (j == null) return const Center(child: CircularProgressIndicator());
            final closed = j['status'] == 'closed';
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Column(children: [
                  SupportHeader(token: j['token'] as String?, subtitle: closed ? 'This conversation is closed' : 'We usually reply within 24 hours'),
                  const SupportNotice(),
                ]),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _reports.doc(widget.id).collection('replies').snapshots(),
                  builder: (c, rs) {
                    final docs = [
                      ...(rs.data?.docs ?? const [])
                    ]..sort((a, b) => _ms(a.data()['time']).compareTo(_ms(b.data()['time'])));
                    return ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), children: [
                      Center(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(color: C.cyan.withAlpha(28), borderRadius: BorderRadius.circular(12)),
                          child: Text('${j['category'] ?? 'Report'} · ${closed ? 'Closed' : 'Open'}', style: ts(11.5, w: FontWeight.w800, c: C.cyanDark)),
                        ),
                      ),
                      SupportBubble(text: (j['text'] ?? '') as String, time: _localIso(j['time']), team: false, right: true),
                      for (final r in docs)
                        SupportBubble(
                          text: (r.data()['text'] ?? '') as String,
                          time: _localIso(r.data()['time']),
                          team: r.data()['by'] == 'support',
                          right: r.data()['by'] != 'support',
                          who: r.data()['by'] == 'support' ? 'Wish Finder Support Team' : null,
                        ),
                      if (docs.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text('No reply yet. Our team will answer here soon.', textAlign: TextAlign.center, style: ts(12.5, c: C.sub))),
                    ]);
                  },
                ),
              ),
              if (closed) Padding(padding: const EdgeInsets.all(14), child: Text('This conversation is closed.', style: ts(13, c: C.sub, w: FontWeight.w700))) else SupportInputBar(controller: ctrl, onSend: busy ? null : _send, hint: 'Write a reply…'),
            ]);
          },
        ),
      );
}
