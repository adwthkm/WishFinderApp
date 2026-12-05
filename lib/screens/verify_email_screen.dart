import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../widgets.dart';

String maskEmail(String e) {
  final at = e.indexOf('@');
  if (at <= 2) return e;
  return '${e.substring(0, 2)}${'*' * (at - 2)}${e.substring(at)}';
}

/// "Check your email" screen used for every confirmation in the app
/// (sign-up, login of an unconfirmed account, change email, change password).
///
/// It keeps asking [check] every few seconds and moves on (pops with `true`)
/// ONLY when [check] says the person really pressed Confirm in the email.
/// There is no way to continue before that.
class VerifyEmailScreen extends StatefulWidget {
  final String title;
  final String email; // where the confirmation email was sent
  final String instruction; // what the person has to do in the email
  final Future<bool> Function() check; // true = confirmed
  final Future<String?> Function() onResend; // null = sent again, otherwise the error to show
  final VoidCallback? onCancel; // called when the person leaves without confirming
  const VerifyEmailScreen({
    super.key,
    required this.title,
    required this.email,
    required this.check,
    required this.onResend,
    this.instruction = 'Open the email and press the CONFIRM link.',
    this.onCancel,
  });
  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  Timer? poll, cooldownTimer;
  bool checking = false, finished = false;
  String? error;
  int cooldown = 60;

  @override
  void initState() {
    super.initState();
    _startCooldown();
    poll = Timer.periodic(const Duration(seconds: 3), (_) => _check());
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    poll?.cancel();
    cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    cooldownTimer?.cancel();
    setState(() => cooldown = 60);
    cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (cooldown <= 1) t.cancel();
      setState(() => cooldown = cooldown > 0 ? cooldown - 1 : 0);
    });
  }

  /// Asks the server whether the email was confirmed. Returns the answer.
  Future<bool> _check() async {
    if (checking || finished || !mounted) return false;
    checking = true;
    bool ok = false;
    try {
      ok = await widget.check();
    } catch (_) {}
    checking = false;
    if (ok && mounted && !finished) {
      finished = true;
      poll?.cancel();
      Navigator.pop(context, true); // the ONLY way forward
    }
    return ok;
  }

  Future<void> _checkNow() async {
    final ok = await _check();
    if (!ok && mounted) toast(context, 'Not confirmed yet — press the link in the email first.');
  }

  Future<void> _resend() async {
    final e = await widget.onResend();
    if (!mounted) return;
    if (e != null) {
      setState(() => error = e);
    } else {
      setState(() => error = null);
      toast(context, 'Confirmation email sent again to ${maskEmail(widget.email)}');
      _startCooldown();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && result != true) widget.onCancel?.call();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: GlassCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: C.heroGrad),
                        child: const Icon(Icons.mark_email_unread_rounded, color: Colors.white, size: 36),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Check your email', textAlign: TextAlign.center, style: ts(22, w: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Text('We sent a confirmation email to\n${maskEmail(widget.email)}', textAlign: TextAlign.center, style: ts(14, c: C.sub)),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: C.cyan.withAlpha(25), borderRadius: BorderRadius.circular(14)),
                      child: Text(widget.instruction, textAlign: TextAlign.center, style: ts(13, w: FontWeight.w700)),
                    ),
                    const SizedBox(height: 16),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)),
                      const SizedBox(width: 10),
                      Text('Waiting for your confirmation…', style: ts(13, c: C.sub, w: FontWeight.w700)),
                    ]),
                    const SizedBox(height: 6),
                    Text('This page continues automatically — only after you confirm.', textAlign: TextAlign.center, style: ts(11, c: C.sub)),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(error!, textAlign: TextAlign.center, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800)),
                      ),
                    const SizedBox(height: 16),
                    GradBtn('I CONFIRMED — CHECK NOW', onTap: _checkNow, height: 48, fontSize: 14),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: cooldown == 0 ? _resend : null,
                      child: Text(cooldown == 0 ? 'Resend confirmation email' : 'Resend email in ${cooldown}s', style: ts(14, w: FontWeight.w700, c: cooldown == 0 ? C.cyanDark : C.sub)),
                    ),
                    Text('Cannot find it? Check your Spam or Promotions folder.', textAlign: TextAlign.center, style: ts(11, c: C.sub)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
