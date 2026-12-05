import 'package:material_ui/material_ui.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'verify_email_screen.dart';

Widget _flowScaffold(String title, List<Widget> children) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(padding: const EdgeInsets.all(16), children: children),
    );

Widget _errText(String? e) => e == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(e, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800)),
      );

Widget _pwField(TextEditingController c, String label) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: true,
        decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.lock_outline)),
      ),
    );

// ======================================================================
// CHANGE PASSWORD: current password → confirmation email → press the link
// and choose the new password → back to Login
// ======================================================================
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final cur = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    cur.dispose();
    super.dispose();
  }

  Future<void> send() async {
    setState(() {
      busy = true;
      error = null;
    });
    final e = await store.startChangePassword(cur.text);
    if (!mounted) return;
    if (e != null) {
      setState(() {
        busy = false;
        error = e;
      });
      return;
    }
    final ok = await push<bool>(
      context,
      VerifyEmailScreen(
        title: 'Confirm Password Change',
        email: store.currentEmail,
        instruction: 'Open the email, press the CONFIRM link and choose your new password. This page continues only after your password is changed.',
        check: store.isPasswordChanged,
        onResend: store.resendPasswordConfirmation,
      ),
    );
    if (!mounted) return;
    if (ok == true) {
      await store.signOutAfterCredentialChange(); // the old password no longer works
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _flowScaffold('Change Password', [
      GlassCard(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Confirm it\'s you', style: ts(18, w: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(
              'Enter your current password. We will email a confirmation link to ${maskEmail(store.currentEmail)}. '
              'You choose the new password after pressing that link, then log in again.',
              style: ts(13, c: C.sub)),
          const SizedBox(height: 14),
          _errText(error),
          _pwField(cur, 'Current Password'),
          GradBtn(busy ? 'SENDING…' : 'SEND CONFIRMATION EMAIL', onTap: busy ? null : send, height: 50, fontSize: 14),
        ]),
      ),
    ]);
  }
}

// ======================================================================
// CHANGE EMAIL ID: password + new email → confirmation email to the NEW
// address → press the link → the account email changes
// ======================================================================
class ChangeEmailScreen extends StatefulWidget {
  const ChangeEmailScreen({super.key});
  @override
  State<ChangeEmailScreen> createState() => _ChangeEmailScreenState();
}

class _ChangeEmailScreenState extends State<ChangeEmailScreen> {
  final pw = TextEditingController(), newEmail = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    pw.dispose();
    newEmail.dispose();
    super.dispose();
  }

  Future<void> send() async {
    setState(() {
      busy = true;
      error = null;
    });
    final e = await store.startChangeEmail(pw.text, newEmail.text);
    if (!mounted) return;
    if (e != null) {
      setState(() {
        busy = false;
        error = e;
      });
      return;
    }
    var mustLoginAgain = false;
    final ok = await push<bool>(
      context,
      VerifyEmailScreen(
        title: 'Confirm New Email',
        email: newEmail.text.trim().toLowerCase(),
        instruction: 'Open the email sent to your NEW address and press the CONFIRM link. Your email changes only after you confirm.',
        check: () async {
          final r = await store.checkEmailChange();
          mustLoginAgain = r == 2;
          return r != 0;
        },
        onResend: store.resendEmailChangeConfirmation,
      ),
    );
    if (!mounted) return;
    if (ok != true) {
      setState(() => busy = false);
      return;
    }
    if (mustLoginAgain) {
      await store.signOutAfterCredentialChange();
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      toast(context, 'Your email ID is now ${store.currentEmail}');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _flowScaffold('Change Email ID', [
      GlassCard(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Current email: ${store.currentEmail}', style: ts(13, w: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
              'Enter your password and your new @gmail.com address. We will email a confirmation link to the NEW address; '
              'your email changes only after you press it. Your old address also gets a notice.',
              style: ts(13, c: C.sub)),
          const SizedBox(height: 14),
          _errText(error),
          _pwField(pw, 'Account Password'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: newEmail,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'New Email ID (@gmail.com)', prefixIcon: Icon(Icons.mail_outline)),
            ),
          ),
          GradBtn(busy ? 'SENDING…' : 'SEND CONFIRMATION EMAIL', onTap: busy ? null : send, height: 50, fontSize: 14),
        ]),
      ),
    ]);
  }
}

// ======================================================================
// DELETE ACCOUNT: warning → confirm → email + password → permanent deletion
// (Firebase has no "confirm deletion" email, so the email address and the
// password are asked again.)
// ======================================================================
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final email = TextEditingController(), pw = TextEditingController();
  int step = 1; // 1 warning, 2 email + password, 3 deleting
  bool busy = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    pw.dispose();
    super.dispose();
  }

  Future<void> deleteNow() async {
    setState(() {
      busy = true;
      error = null;
    });
    final e = await store.checkDeleteCredentials(email.text, pw.text);
    if (!mounted) return;
    if (e != null) {
      setState(() {
        busy = false;
        error = e;
      });
      return;
    }
    setState(() => step = 3);
    final d = await store.deleteAccountPermanently();
    if (!mounted) return;
    if (d != null) {
      setState(() {
        step = 2;
        busy = false;
        error = d;
      });
    } else {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (step == 3) {
      return Scaffold(
        appBar: AppBar(title: const Text('Deleting account…'), automaticallyImplyLeading: false),
        body: const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Permanently deleting your account and data…'),
        ])),
      );
    }
    return _flowScaffold('Delete Account', [
      if (step == 1)
        GlassCard(
          gradient: const LinearGradient(colors: [
            Color(0xFFFFE3E3),
            Color(0xFFFFF0F0)
          ]),
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Center(child: Icon(Icons.warning_amber_rounded, color: Colors.red, size: 56)),
            const SizedBox(height: 8),
            Text('WARNING', textAlign: TextAlign.center, style: ts(24, w: FontWeight.w900, c: Colors.red)),
            const SizedBox(height: 10),
            Text('Your account will be PERMANENTLY DELETED.', textAlign: TextAlign.center, style: ts(16, w: FontWeight.w800)),
            const SizedBox(height: 12),
            for (final t in const [
              'Your profile, Wishes, Gifts, Coins, badges, friends and chats will be erased.',
              'Rooms you created will be deleted for everyone.',
              'There is NO WAY to recover the account after deletion.',
              'Your username becomes available for anyone else to use.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('•  ', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w900)),
                  Expanded(child: Text(t, style: ts(14))),
                ]),
              ),
            const SizedBox(height: 16),
            GradBtn('CONFIRM',
                icon: Icons.delete_forever_rounded,
                height: 50,
                fontSize: 16,
                gradient: const LinearGradient(colors: [
                  Color(0xFFE53935),
                  Color(0xFFFF6F60)
                ]),
                onTap: () => setState(() => step = 2)),
            const SizedBox(height: 8),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel — keep my account')),
          ]),
        )
      else
        GlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Last check', style: ts(18, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('Type the email ID of this account and your password to delete it permanently.', style: ts(13, c: C.sub)),
            const SizedBox(height: 14),
            _errText(error),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Your Email ID', prefixIcon: Icon(Icons.mail_outline)),
              ),
            ),
            _pwField(pw, 'Password'),
            GradBtn(busy ? 'PLEASE WAIT…' : 'DELETE MY ACCOUNT',
                onTap: busy ? null : deleteNow,
                height: 50,
                fontSize: 16,
                gradient: const LinearGradient(colors: [
                  Color(0xFFE53935),
                  Color(0xFFFF6F60)
                ])),
          ]),
        ),
    ]);
  }
}
