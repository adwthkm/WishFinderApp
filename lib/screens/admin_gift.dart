import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../mailbox_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';

const Map<String, String> _templates = {
  'Report reward': 'Thank you for your genuine report! As a token of our appreciation, here is a special reward from the Wish Finder Support Team.',
  'Compensation': 'We are sorry for the trouble you faced. Please accept this compensation from the Wish Finder Support Team.',
  'Event reward': 'Congratulations! Here is a special reward from the Wish Finder Support Team.',
  'Special thanks': 'Thank you for being part of Wish Finder. Here is a little gift from the Support Team.',
  'Custom': '',
};

/// Main admin only: send coins to a user's Mailbox —
/// to one user, to several users, or to everybody.
class AdminGiftScreen extends StatefulWidget {
  final String? username;
  final String reason;
  const AdminGiftScreen({super.key, this.username, this.reason = 'Report reward'});
  @override
  State<AdminGiftScreen> createState() => _AdminGiftScreenState();
}

class _AdminGiftScreenState extends State<AdminGiftScreen> {
  late final user = TextEditingController(text: widget.username ?? '');
  final many = TextEditingController(), amount = TextEditingController(), message = TextEditingController();
  late String reason = widget.reason;
  int mode = 0; // 0 single · 1 multiple · 2 all
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    message.text = _templates[reason] ?? '';
  }

  @override
  void dispose() {
    user.dispose();
    many.dispose();
    amount.dispose();
    message.dispose();
    super.dispose();
  }

  List<String> _names(String raw) => raw.toLowerCase().split(RegExp(r'[\s,;]+')).map((e) => e.replaceAll('@', '').trim()).where((e) => e.isNotEmpty).toSet().toList();

  void _fail(String m) {
    if (!mounted) return;
    setState(() {
      busy = false;
      error = m;
    });
  }

  Future<void> _send() async {
    final coins = int.tryParse(amount.text.trim()) ?? 0;
    setState(() {
      busy = true;
      error = null;
    });

    if (coins < 0 || coins > 100000) {
      _fail('Enter an amount between 0 and 100000 (0 = message only).');
      return;
    }
    if (message.text.trim().length < 5) {
      _fail('Write a short message explaining the reason.');
      return;
    }
    if (message.text.trim().length > 1000) {
      _fail('The message can have at most 1000 characters.');
      return;
    }
    // ---- who gets it ----
    final targets = <({
      String uid,
      String username
    })>[];
    if (mode == 0) {
      final name = user.text.trim().toLowerCase().replaceAll('@', '');
      final u = name.isEmpty ? null : await store.fetchUser(name);
      if (u == null) {
        _fail('No user with that username.');
        return;
      }
      targets.add((
        uid: u.authUid,
        username: u.username
      ));
    } else if (mode == 1) {
      final names = _names(many.text);
      if (names.isEmpty) {
        _fail('Type at least one username.');
        return;
      }
      if (names.length > 200) {
        _fail('Please send to at most 200 users at a time (or choose All users).');
        return;
      }
      await store.ensureUsers(names);
      final missing = <String>[];
      for (final n in names) {
        final u = store.users[n];
        if (u == null) {
          missing.add(n);
        } else {
          targets.add((
            uid: u.authUid,
            username: u.username
          ));
        }
      }
      if (missing.isNotEmpty) {
        _fail('These usernames were not found: ${missing.take(8).join(', ')}${missing.length > 8 ? '…' : ''}');
        return;
      }
    } else {
      final all = await mailbox.allUsers();
      targets.addAll(all.where((e) => e.username != kMainAdmin));
      if (targets.isEmpty) {
        _fail('There are no users to send to.');
        return;
      }
    }
    if (!mounted) return;
    if (mode != 0) {
      final ok = await confirmDialog(context, title: mode == 2 ? 'Send to ALL users?' : 'Send to ${targets.length} users?', message: '$coins Coins will be sent to ${targets.length} user${targets.length == 1 ? '' : 's'} (${coins * targets.length} Coins in total). This cannot be undone.', confirmLabel: 'Send');
      if (!ok) {
        if (mounted) setState(() => busy = false);
        return;
      }
    }
    final e = await mailbox.sendAdminGiftMany(to: targets, coins: coins, message: message.text, reason: reason);
    if (!mounted) return;
    if (e != null) {
      _fail(e);
      return;
    }
    setState(() {
      busy = false;
      amount.clear();
    });
    await showDoneAlert(
      context,
      emoji: '🎁',
      title: coins == 0 ? 'Message sent!' : 'Gift sent!',
      message: targets.length == 1 ? (coins == 0 ? 'Your message is waiting in @${targets.first.username}\'s Mailbox.' : '$coins Coins are waiting in @${targets.first.username}\'s Mailbox.') : '$coins Coins were sent to ${targets.length} users. They can claim them in their Mailbox.',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (store.user?.authUid != kAdminUid) {
      return Scaffold(appBar: AppBar(title: const Text('Send Coins Gift')), body: const EmptyNote('Only the main admin can send gifts.'));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Send Coins Gift')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            const Text('💌', style: TextStyle(fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(child: Text('Gifts arrive in the Mailbox with your message. Each person claims theirs once.', style: ts(13, w: FontWeight.w700, c: Colors.white))),
          ]),
        ),
        const SizedBox(height: 14),
        PillTabs<int>(
          items: const [
            (
              0,
              'SINGLE',
              Icons.person_rounded
            ),
            (
              1,
              'MULTIPLE',
              Icons.groups_rounded
            ),
            (
              2,
              'ALL USERS',
              Icons.public_rounded
            )
          ],
          value: mode,
          onChanged: (v) => setState(() => mode = v),
        ),
        const SizedBox(height: 14),
        if (mode == 0) TextField(controller: user, autocorrect: false, decoration: const InputDecoration(hintText: 'Username (e.g. james45)', prefixIcon: Icon(Icons.alternate_email_rounded))),
        if (mode == 1)
          TextField(
            controller: many,
            maxLines: 4,
            autocorrect: false,
            decoration: const InputDecoration(hintText: 'Usernames separated by commas, spaces or new lines\n(e.g. james45, rahul07, anita)', prefixIcon: Icon(Icons.groups_rounded)),
          ),
        if (mode == 2)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: C.pink.withAlpha(22), borderRadius: BorderRadius.circular(18), border: Border.all(color: C.pink.withAlpha(80))),
            child: Row(children: [
              const Icon(Icons.public_rounded, color: C.pinkDark),
              const SizedBox(width: 10),
              Expanded(child: Text('Every user of Wish Finder will receive this gift. You will be asked to confirm before it is sent.', style: ts(12.5, w: FontWeight.w700, c: C.pinkDark))),
            ]),
          ),
        const SizedBox(height: 10),
        TextField(
          controller: amount,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly
          ],
          decoration: InputDecoration(hintText: mode == 0 ? 'Coins (0 = message only, up to 100000)' : 'Coins for EACH user (0 = message only)', prefixIcon: const Icon(Icons.monetization_on_outlined)),
        ),
        const SizedBox(height: 14),
        Text('Reason', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in _templates.keys)
            ChoiceChip(
              label: Text(r),
              selected: reason == r,
              selectedColor: C.pink.withAlpha(55),
              onSelected: (_) => setState(() {
                reason = r;
                message.text = _templates[r] ?? '';
              }),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: message, minLines: 4, maxLines: 10, maxLength: 1000, decoration: const InputDecoration(hintText: 'Message the users will read (up to 1000 characters)…')),
        if (error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800))),
        GradBtn(busy ? 'SENDING…' : 'SEND GIFT', icon: Icons.card_giftcard_rounded, height: 52, fontSize: 16, onTap: busy ? null : _send),
      ]),
    );
  }
}
