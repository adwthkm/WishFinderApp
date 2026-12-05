import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import '../account_status.dart';
import '../theme.dart';
import '../widgets.dart';

/// The blocked user explains why the decision should be changed.
class AppealScreen extends StatefulWidget {
  final String username;
  const AppealScreen(this.username, {super.key});
  @override
  State<AppealScreen> createState() => _AppealScreenState();
}

class _AppealScreenState extends State<AppealScreen> {
  final text = TextEditingController();
  bool busy = false, loading = true, sent = false;
  String? error;
  Appeal? old;

  @override
  void initState() {
    super.initState();
    accountStatus.myAppeal(widget.username).then((a) {
      if (!mounted) return;
      setState(() {
        old = a;
        loading = false;
      });
    });
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      busy = true;
      error = null;
    });
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final e = await accountStatus.sendAppeal(widget.username, uid, text.text);
    if (!mounted) return;
    setState(() {
      busy = false;
      error = e;
      sent = e == null;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Appeal')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (loading) const Center(child: CircularProgressIndicator()),
          if (!loading && sent)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: C.green.withAlpha(30), borderRadius: BorderRadius.circular(16)),
              child: Text('Your appeal was sent. The Support Team will look at it. Log in again later to see the answer.', style: ts(14, c: C.green, w: FontWeight.w800)),
            ),
          if (!loading && !sent) ...[
            Text('Appeal for @${widget.username}', style: ts(20, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('Tell the Support Team why you think the decision is a mistake. Be honest and polite.', style: ts(13, c: C.sub, w: FontWeight.w600)),
            if (old != null && old!.status == 'open') ...[
              const SizedBox(height: 10),
              Text('You already sent an appeal. Sending a new one replaces it.', style: ts(12.5, c: C.pinkDark, w: FontWeight.w800)),
            ],
            if (old != null && old!.status == 'rejected') ...[
              const SizedBox(height: 10),
              Text('Your last appeal was rejected${old!.reply.trim().isEmpty ? '' : ': ${old!.reply.trim()}'}', style: ts(12.5, c: Colors.red.shade700, w: FontWeight.w800)),
            ],
            const SizedBox(height: 14),
            TextField(controller: text, maxLines: 6, maxLength: 600, decoration: const InputDecoration(hintText: 'Write your appeal here…')),
            if (error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800))),
            GradBtn(busy ? 'SENDING…' : 'SEND APPEAL', icon: Icons.send_rounded, height: 52, fontSize: 16, onTap: busy ? null : _send),
          ],
        ]),
      );
}
