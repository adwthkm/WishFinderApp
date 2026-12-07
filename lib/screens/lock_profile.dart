import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../minor.dart';
import '../models.dart';
import '../profile_lock.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile.dart';

class _Upper extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) => n.copyWith(text: n.text.toUpperCase());
}

/// The small "?" window: how the key lock works.
Future<void> showKeyHelp(BuildContext context, {required bool forViewer}) => showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('How the profile key works'),
        content: SingleChildScrollView(
          child: Text(
            forViewer
                ? 'This person protected their profile.\n\n'
                    '• To open it you need their 5-letter key. Ask them for it.\n'
                    '• Their friends never need a key.\n'
                    '• After 5 wrong tries, you must wait 2 minutes.\n'
                    '• This keeps people from looking at profiles they were not invited to see.'
                : 'Every user has a private key of 5 different letters (A–Z). Only you can see it (Settings → Controls and Limits → Lock my profile → View my key).\n\n'
                    '• When someone searches your USERNAME or USER ID, they must type your key before your profile opens. You choose which of the two needs the key — or both.\n'
                    '• Adults can also HIDE their profile picture: strangers do not see it anywhere (also not in the rankings) until they enter the key.\n'
                    '• The lock is only for strangers. Friends always see your profile and your picture, everywhere.\n'
                    '• Share your key only with people you trust. It never changes.\n'
                    '• While a lock is ON, your profile is left out of friend suggestions. You still appear in Explore on your birthday (that is a separate setting).\n'
                    '• Accounts under $kAdultAge have both locks ON, and cannot turn them off until they turn $kAdultAge.',
            style: ts(13.5, c: C.sub, w: FontWeight.w600),
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))
        ],
      ),
    );

/// Asks for the key; if it is right, the profile opens.
Future<void> openProtectedProfile(BuildContext context, AppUser u) async {
  final ok = await showDialog<bool>(context: context, builder: (_) => _KeyDialog(u));
  if (ok == true && context.mounted) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserProfileScreen(u.username)));
  }
}

class _KeyDialog extends StatefulWidget {
  final AppUser u;
  const _KeyDialog(this.u);
  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  final ctrl = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final e = await profileLock.verify(widget.u.username, ctrl.text);
    if (!mounted) return;
    if (e == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        busy = false;
        error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Row(children: [
          Expanded(child: Text('🔒 Protected profile', style: ts(19, w: FontWeight.w900))),
          IconButton(tooltip: 'How it works', visualDensity: VisualDensity.compact, icon: const Icon(Icons.help_outline_rounded, color: C.cyanDark), onPressed: () => showKeyHelp(context, forViewer: true)),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('@${widget.u.username}', style: ts(16, w: FontWeight.w900, c: C.pinkDark)),
          const SizedBox(height: 4),
          Text('Type the 5-letter key to open this profile.', style: ts(13, c: C.sub, w: FontWeight.w600)),
          const SizedBox(height: 14),
          TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 5,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z]')),
              _Upper()
            ],
            style: ts(26, w: FontWeight.w900).copyWith(letterSpacing: 8),
            decoration: const InputDecoration(counterText: '', hintText: '• • • • •'),
            onSubmitted: (_) => _go(),
          ),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: ts(12.5, c: Colors.red.shade800, w: FontWeight.w800))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          FilledButton(onPressed: busy ? null : _go, child: Text(busy ? 'CHECKING…' : 'VERIFY')),
        ],
      );
}

// ---------------------------------------------------------------------------
// Settings → Controls and Limits → Lock my profile
// ---------------------------------------------------------------------------
class LockProfileScreen extends StatelessWidget {
  const LockProfileScreen({super.key});

  Widget _switch(String title, String sub, bool value, ValueChanged<bool>? onChanged) => GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: C.pink,
          title: Text(title, style: ts(15, w: FontWeight.w800)),
          subtitle: Text(sub, style: ts(12, c: C.sub)),
          value: value,
          onChanged: onChanged,
        ),
      );

  /// After the first lock is turned ON, an adult is asked whether the profile picture should be hidden too.
  Future<bool?> _askHidePhoto(BuildContext context) => showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Hide your profile picture too?'),
          content: Text('If you say YES, nobody who is not your friend can see your profile picture (also not in the rankings) until they enter your key. Your friends always see it, everywhere.\n\nYou can change this later on this page.', style: ts(13.5, c: C.sub, w: FontWeight.w600)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('NO, KEEP IT VISIBLE')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('YES, HIDE IT')),
          ],
        ),
      );

  Future<void> _setLock(BuildContext context, {required bool name, required bool value}) async {
    final me = store.me;
    final wasLocked = me.lockName || me.lockId;
    store.update(() {
      if (name) {
        me.lockName = value;
      } else {
        me.lockId = value;
      }
    });
    final nowLocked = me.lockName || me.lockId;
    if (!nowLocked && me.hidePhoto) {
      store.update(() => me.hidePhoto = false); // without a lock there is nothing to hide behind
    }
    if (!wasLocked && nowLocked && !me.hidePhoto && context.mounted) {
      final yes = await _askHidePhoto(context);
      if (yes == true) store.update(() => me.hidePhoto = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Lock my profile'), actions: [
          IconButton(tooltip: 'How it works', icon: const Icon(Icons.help_outline_rounded), onPressed: () => showKeyHelp(context, forViewer: false)),
        ]),
        body: Live((c) {
          if (store.user == null) return const SizedBox.shrink();
          final me = store.me;
          final minor = store.iAmMinor;
          final locked = minor || me.lockName || me.lockId;
          return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
              child: Row(children: [
                const Text('🔐', style: TextStyle(fontSize: 34)),
                const SizedBox(width: 12),
                Expanded(child: Text('People who search your username or User ID must type your 5-letter key before your profile opens. Friends never need it.', style: ts(13, c: Colors.white, w: FontWeight.w700))),
              ]),
            ),
            const SizedBox(height: 12),
            if (minor)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFFD27A))),
                child: Row(children: [
                  const Icon(Icons.lock_rounded, size: 18, color: Color(0xFFB26A00)),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Both locks are ON for accounts under $kAdultAge and cannot be turned off until you turn $kAdultAge.', style: ts(12.5, c: const Color(0xFF7A4A00), w: FontWeight.w700))),
                ]),
              ),
            _switch('When my USERNAME is entered', minor ? 'ON — locked until $kAdultAge' : (me.lockName ? 'ON — the key is needed' : 'OFF — anyone can open my profile this way'), minor ? true : me.lockName, minor ? null : (v) => _setLock(context, name: true, value: v)),
            _switch('When my USER ID is entered', minor ? 'ON — locked until $kAdultAge' : (me.lockId ? 'ON — the key is needed' : 'OFF — anyone can open my profile this way'), minor ? true : me.lockId, minor ? null : (v) => _setLock(context, name: false, value: v)),
            if (!minor)
              _switch(
                'Hide my profile picture from strangers',
                !locked ? 'Turn on a lock above first' : (me.hidePhoto ? 'ON — strangers see no picture (also not in the rankings) until they enter the key' : 'OFF — everybody can see my picture'),
                me.hidePhoto && locked,
                locked ? (v) => store.update(() => me.hidePhoto = v) : null,
              ),
            GlassCard(
              margin: const EdgeInsets.only(bottom: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline_rounded, color: C.cyanDark, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('The lock is only for strangers. Friends always see your profile and your picture, everywhere. While a lock is ON, your profile is left out of friend suggestions. You still appear in Explore on your birthday (a separate setting).', style: ts(12, c: C.sub, w: FontWeight.w600))),
              ]),
            ),
            GradBtn('VIEW MY KEY', icon: Icons.key_rounded, height: 52, fontSize: 16, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ViewKeyScreen()))),
          ]);
        }),
      );
}

// ---------------------------------------------------------------------------
// View my key (hidden until SHOW is pressed)
// ---------------------------------------------------------------------------
class ViewKeyScreen extends StatefulWidget {
  const ViewKeyScreen({super.key});
  @override
  State<ViewKeyScreen> createState() => _ViewKeyScreenState();
}

class _ViewKeyScreenState extends State<ViewKeyScreen> {
  String? key;
  bool loading = true, shown = false;

  @override
  void initState() {
    super.initState();
    profileLock.myKey().then((k) {
      if (!mounted) return;
      setState(() {
        key = k;
        loading = false;
      });
    });
  }

  Widget _box(String ch) => Container(
        width: 50,
        height: 62,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.cyan.withAlpha(120), width: 1.5), boxShadow: [
          BoxShadow(color: C.pink.withAlpha(30), blurRadius: 10, offset: const Offset(0, 4))
        ]),
        child: Text(ch, style: ts(30, w: FontWeight.w900, c: C.pinkDark)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My key')),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 20, 14, 28), children: [
          Center(child: Text('Your profile key', style: ts(20, w: FontWeight.w900))),
          const SizedBox(height: 6),
          Center(child: Text('Only you can see it. Share it with people you trust.', textAlign: TextAlign.center, style: ts(13, c: C.sub, w: FontWeight.w600))),
          const SizedBox(height: 22),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (key == null)
            const EmptyNote('Could not load your key. Check your connection and open this page again.')
          else ...[
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final ch in key!.split('')) _box(shown ? ch : '•')
            ]),
            const SizedBox(height: 22),
            GradBtn(shown ? 'HIDE KEY' : 'SHOW KEY', icon: shown ? Icons.visibility_off_rounded : Icons.visibility_rounded, height: 50, fontSize: 15, onTap: () => setState(() => shown = !shown)),
            const SizedBox(height: 10),
            GradBtn('COPY KEY',
                icon: Icons.copy_rounded,
                gradient: C.cyanGrad,
                height: 50,
                fontSize: 15,
                onTap: shown
                    ? () {
                        Clipboard.setData(ClipboardData(text: key!));
                        showDoneAlert(context, emoji: '📋', title: 'Key copied', message: 'Send it only to people you trust.');
                      }
                    : null),
            const SizedBox(height: 16),
            Text('Never share your key with strangers.', textAlign: TextAlign.center, style: ts(12.5, c: Colors.red.shade700, w: FontWeight.w800)),
          ],
        ]),
      );
}
