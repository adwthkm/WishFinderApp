import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'branding.dart';
import '../refer_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// INVITE & EARN: share your random code, enter a friend's code (once).
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key});
  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final ctrl = TextEditingController();
  String? code;
  bool redeemed = false, busy = false, loading = true, codeFailed = false;
  int invited = 0;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    String? c;
    var failed = false;
    try {
      c = await myInviteCode();
    } catch (_) {
      failed = true;
    }
    final r = await hasRedeemed();
    final n = await invitedCount();
    if (!mounted) return;
    setState(() {
      code = c;
      codeFailed = failed;
      redeemed = r;
      invited = n;
      loading = false;
    });
  }

  Future<void> _apply() async {
    setState(() {
      busy = true;
      error = null;
    });
    final e = await redeemInvite(ctrl.text);
    if (!mounted) return;
    if (e != null) {
      setState(() {
        busy = false;
        error = e;
      });
      return;
    }
    showDoneAlert(context, emoji: '🎁', title: 'Code applied!', message: '+$kReferBonus Coins were added to your account.');
    setState(() {
      busy = false;
      redeemed = true;
    });
  }

  Widget _step(String n, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          CircleAvatar(radius: 13, backgroundColor: C.pink, child: Text(n, style: ts(13, w: FontWeight.w900, c: Colors.white))),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: ts(13.5, w: FontWeight.w600))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final me = store.me;
    return Scaffold(
      appBar: AppBar(title: const AppTitle('Invite & Earn', Icons.person_add_alt_1_rounded)),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: C.heroGrad,
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(color: C.pink.withAlpha(60), blurRadius: 18, offset: const Offset(0, 8))
            ],
          ),
          child: Column(children: [
            const Text('🎁', style: TextStyle(fontSize: 40)),
            Text('Invite friends, get $kReferBonus Coins each', textAlign: TextAlign.center, style: ts(19, w: FontWeight.w900, c: Colors.white)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(20)),
              child: loading
                  ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(code ?? '— — — —', style: ts(26, w: FontWeight.w900, c: C.pinkDark).copyWith(letterSpacing: 3)),
                      if (code != null)
                        IconButton(
                          tooltip: 'Copy code',
                          icon: const Icon(Icons.copy_rounded, color: C.cyanDark),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: code!));
                            toast(context, 'Code copied: $code');
                          },
                        ),
                    ]),
            ),
            if (codeFailed) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Could not create your code. Check your connection and reopen this page.', textAlign: TextAlign.center, style: ts(12, c: Colors.white, w: FontWeight.w700))),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: GradBtn('SHARE', icon: Icons.share_rounded, height: 46, fontSize: 15, gradient: C.cyanGrad, onTap: code == null ? null : () => Share.share(inviteMessage(me, code!))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GradBtn('COPY LINK',
                    icon: Icons.link_rounded,
                    height: 46,
                    fontSize: 15,
                    onTap: code == null
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: inviteLink(code!)));
                            toast(context, 'Link copied');
                          }),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('How it works', style: ts(17, w: FontWeight.w900)),
            const SizedBox(height: 6),
            _step('1', 'Share your code or link with a friend.'),
            _step('2', 'They sign up and enter your code (once).'),
            _step('3', 'You both get $kReferBonus Coins instantly.'),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.people_alt_rounded, color: C.cyanDark, size: 20),
              const SizedBox(width: 8),
              Text(loading ? 'Counting…' : 'You invited $invited friend${invited == 1 ? '' : 's'}', style: ts(14, w: FontWeight.w800, c: C.cyanDark)),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Got a code from a friend?', style: ts(17, w: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('You can enter an invite code only once.', style: ts(12, c: C.sub)),
            const SizedBox(height: 10),
            if (loading)
              const Center(child: CircularProgressIndicator())
            else if (redeemed)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: C.green.withAlpha(32), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Icon(Icons.check_circle, color: C.green),
                  const SizedBox(width: 8),
                  Expanded(child: Text('You already used an invite code.', style: ts(13, w: FontWeight.w800, c: C.green))),
                ]),
              )
            else ...[
              TextField(
                controller: ctrl,
                maxLength: 8,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                decoration: const InputDecoration(hintText: 'Example: K7••••2X', counterText: '', prefixIcon: Icon(Icons.card_giftcard)),
              ),
              if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800))),
              const SizedBox(height: 10),
              GradBtn(busy ? 'CHECKING…' : 'APPLY CODE', height: 46, fontSize: 15, onTap: busy ? null : _apply),
            ],
          ]),
        ),
      ]),
    );
  }
}
