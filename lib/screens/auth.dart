import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../app_info.dart';
import '../brand_switcher.dart';
import '../clock.dart';
import '../minor.dart';
import '../models.dart';
import '../safe_dispose.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'about.dart';
import 'appeal_screen.dart';
import 'minor_notice.dart';
import 'verify_email_screen.dart';

// ---------------------------------------------------------------------------
// Shared look of every logged-out screen: a soft cyan glow top-left, white in
// the middle and a pink / lilac glow bottom-right (like the WISH FINDER logo).
// ---------------------------------------------------------------------------
class _AuthBackdrop extends StatelessWidget {
  const _AuthBackdrop();

  Widget _glow(Color c, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              c,
              c.withAlpha(0)
            ])),
      );

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xFFDDF4FE),
                Color(0xFFFFFFFF),
                Color(0xFFFFEAF5)
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        Positioned(top: -120, left: -110, child: _glow(const Color(0xFF8FDCFA).withAlpha(190), 380)),
        Positioned(bottom: -130, left: -60, child: _glow(const Color(0xFFFFB8DE).withAlpha(170), 340)),
        Positioned(bottom: -150, right: -120, child: _glow(const Color(0xFFB9C8FF).withAlpha(170), 380)),
      ]);
}

Widget _authScaffold(String? title, List<Widget> children) => Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.white,
      appBar: title == null ? null : AppBar(title: Text(title), backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0),
      body: Stack(fit: StackFit.expand, children: [
        const _AuthBackdrop(),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, title == null ? 20 : 58, 16, 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ),
        ),
      ]),
    );

/// Card with a pink → cyan gradient frame (same as the login card).
Widget _frame(Widget child) => Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [
          Color(0xFFE85AA6),
          Color(0xFFC9B5EA),
          Color(0xFF5BC8EC)
        ], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(34),
        boxShadow: [
          BoxShadow(color: C.pink.withAlpha(45), blurRadius: 26, offset: const Offset(0, 10))
        ],
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFFFFFFF),
            Color(0xFFF2FAFF)
          ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(31),
        ),
        child: child,
      ),
    );

OutlineInputBorder _pillBorder(Color c, [double w = 1.3]) => OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: c, width: w));

/// Rounded white input field (login / sign-up / forgot password).
InputDecoration _pill(String hint, IconData icon, {Widget? suffix}) => InputDecoration(
      hintText: hint,
      hintStyle: ts(16, c: C.ink, w: FontWeight.w500),
      prefixIcon: Icon(icon, color: C.ink, size: 24),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 17, horizontal: 8),
      border: _pillBorder(C.cyan.withAlpha(110)),
      enabledBorder: _pillBorder(C.cyan.withAlpha(110)),
      focusedBorder: _pillBorder(C.pink, 1.8),
    );

/// A "tap to choose" row (date of birth, country).
class _SelectTile extends StatelessWidget {
  final IconData icon;
  final String hint;
  final String? value;
  final VoidCallback onTap;
  const _SelectTile({required this.icon, required this.hint, required this.value, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 17),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: C.cyan.withAlpha(110), width: 1.3)),
          child: Row(children: [
            Icon(icon, color: C.ink, size: 24),
            const SizedBox(width: 10),
            Expanded(child: Text(value ?? hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w500, c: value == null ? C.sub : C.ink))),
            const Icon(Icons.keyboard_arrow_down_rounded, color: C.sub),
          ]),
        ),
      );
}

/// A selectable pill (gender).
class _ChoicePill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _ChoicePill({required this.label, required this.icon, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(colors: [
                    Color(0xFFFF3F9F),
                    Color(0xFFFF6BBA)
                  ])
                : null,
            color: selected ? null : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? Colors.transparent : C.cyan.withAlpha(120), width: 1.3),
            boxShadow: selected
                ? [
                    BoxShadow(color: C.pink.withAlpha(80), blurRadius: 10, offset: const Offset(0, 4))
                  ]
                : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 19, color: selected ? Colors.white : C.cyanDark),
            const SizedBox(width: 6),
            Text(label, style: ts(14, w: FontWeight.w700, c: selected ? Colors.white : C.ink)),
          ]),
        ),
      );
}

Widget _checkRow(bool value, ValueChanged<bool> onChanged, Widget label) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Checkbox(value: value, activeColor: C.pink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)), onChanged: (v) => onChanged(v ?? false)),
      Expanded(child: Padding(padding: const EdgeInsets.only(top: 12), child: label)),
    ]);

/// The small tick under a locked field: "This cannot be changed later". It turns red when it was forgotten.
Widget _lockTick(bool value, ValueChanged<bool> onChanged, {required bool warn}) {
  final red = warn && !value;
  return InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: () => onChanged(!value),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 8, 0),
      child: Row(children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: value,
            activeColor: C.pink,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            side: BorderSide(color: red ? Colors.red : C.sub, width: 1.6),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
            onChanged: (v) => onChanged(v ?? false),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text('This cannot be changed later', style: ts(12.5, w: FontWeight.w800, c: red ? Colors.red.shade700 : C.pinkDark))),
      ]),
    ),
  );
}

Widget _err(String? e) => e == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.red.withAlpha(25), borderRadius: BorderRadius.circular(12)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(e, style: ts(13, c: Colors.red.shade800, w: FontWeight.w700))),
          ]),
        ),
      );

Widget _emailField(TextEditingController c) => TextField(
      controller: c,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      style: ts(16),
      decoration: _pill('Email ID (@gmail.com)', Icons.mail_outline_rounded),
    );

// ------------------------------------------------------------------
// LOGIN: email + password. The email must be confirmed (Confirm pressed in
// the confirmation email); an unconfirmed account gets a new confirmation
// email and waits on the "Check your email" screen.
// A suspended / disabled account sees the reason here and can press APPEAL.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final e = TextEditingController(), p = TextEditingController();
  bool obscure = true, busy = false;
  String? error;
  String? blockedUser; // set when the account is suspended / disabled → shows the APPEAL button

  @override
  void initState() {
    super.initState();
    // an app that was closed while the account got suspended: show the message here
    error = store.takeAccountNotice();
    if (error != null) blockedUser = store.blockedUsername;
  }

  @override
  void dispose() {
    e.dispose();
    p.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
      blockedUser = null;
    });
    final r = await store.startLogin(e.text, p.text);
    if (!mounted) return;
    if (r.error != null) {
      setState(() {
        busy = false;
        error = r.error;
        blockedUser = store.blockedUsername;
      });
      return;
    }
    if (!r.needsConfirm) {
      setState(() => busy = false); // already confirmed → the app opens by itself
      return;
    }
    final ok = await push<bool>(
      context,
      VerifyEmailScreen(
        title: 'Confirm Your Email',
        email: e.text.trim().toLowerCase(),
        instruction: 'Open the email we just sent and press the CONFIRM link. You will enter the app right after you confirm.',
        check: store.isEmailConfirmed,
        onResend: store.resendConfirmation,
        onCancel: store.cancelPendingAuth,
      ),
    );
    if (!mounted) return;
    if (ok == true) {
      await store.finishLogin();
      if (!mounted) return;
      setState(() {
        busy = false;
        if (store.user == null) {
          error = store.takeAccountNotice() ?? 'No profile was found for this account. Please sign up.';
          blockedUser = store.blockedUsername;
        }
      });
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      setState(() => busy = false);
    }
  }

  static const _pinkGrad = LinearGradient(colors: [
    Color(0xFFFF3F9F),
    Color(0xFFFF6BBA)
  ]);

  OutlineInputBorder _border(Color c, [double w = 1.3]) => OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: c, width: w));

  InputDecoration _dec(String hint, IconData icon, {Widget? suffix}) => InputDecoration(
        hintText: hint,
        hintStyle: ts(17, c: C.ink, w: FontWeight.w500),
        prefixIcon: Icon(icon, color: C.ink, size: 26),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 19, horizontal: 8),
        border: _border(C.cyan.withAlpha(110)),
        enabledBorder: _border(C.cyan.withAlpha(110)),
        focusedBorder: _border(C.pink, 1.8),
      );

  @override
  Widget build(BuildContext context) {
    return _authScaffold(null, [
      const SizedBox(height: 2),
      // the word logo and the heart icon, switching slowly (same size as the old logo)
      const Center(child: BrandSwitcher(height: 230)),
      const SizedBox(height: 15),
      Center(child: Text('Birthday · Wishes · Friends · Gifts · Memories', textAlign: TextAlign.center, style: ts(14, w: FontWeight.w600))),
      const SizedBox(height: 10),
      // card with a pink → cyan gradient frame
      Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFE85AA6),
            Color(0xFFC9B5EA),
            Color(0xFF5BC8EC)
          ], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(34),
          boxShadow: [
            BoxShadow(color: C.pink.withAlpha(45), blurRadius: 26, offset: const Offset(0, 10))
          ],
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              Color(0xFFFFFFFF),
              Color(0xFFF2FAFF)
            ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            borderRadius: BorderRadius.circular(31),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xFFFF6BBA),
                    Color(0xFF4FC3F7)
                  ], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: C.pink.withAlpha(70), blurRadius: 14, offset: const Offset(0, 6))
                  ],
                ),
                child: const Icon(Icons.waving_hand_rounded, color: Colors.white, size: 36),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Welcome back!', style: ts(28, w: FontWeight.w700)),
                  Text('Log in to send Wishes & Gifts', style: ts(15.5, w: FontWeight.w400)),
                ]),
              ),
            ]),
            const SizedBox(height: 22),
            _err(error),
            // suspended / disabled: the person can write an appeal
            if (blockedUser != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GradBtn('APPEAL', icon: Icons.gavel_rounded, height: 46, fontSize: 15, onTap: () => push(context, AppealScreen(blockedUser!))),
              ),
            TextField(
              controller: e,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              style: ts(17),
              decoration: _dec('Email ID (@gmail.com)', Icons.mail_outline_rounded),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: p,
              obscureText: obscure,
              style: ts(17),
              onSubmitted: (_) => busy ? null : submit(),
              decoration: _dec(
                'Password',
                Icons.lock_outline_rounded,
                suffix: IconButton(
                  icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: C.ink, size: 26),
                  onPressed: () => setState(() => obscure = !obscure),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => push(context, const ForgotPasswordScreen()),
                child: Text('Forgot password?', style: ts(15, w: FontWeight.w500)),
              ),
            ),
            const SizedBox(height: 4),
            // LOGIN
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(color: const Color(0xFFFF3F9F).withAlpha(110), blurRadius: 18, offset: const Offset(0, 8))
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  height: 58,
                  decoration: BoxDecoration(gradient: _pinkGrad, borderRadius: BorderRadius.circular(30)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(30),
                    onTap: busy ? null : submit,
                    child: Center(
                      child: busy ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)) : Text('LOGIN', style: ts(20, w: FontWeight.w600, c: Colors.white).copyWith(letterSpacing: 1.2)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: Divider(color: C.sub.withAlpha(70))),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('NEW HERE?', style: ts(14.5, w: FontWeight.w700))),
              Expanded(child: Divider(color: C.sub.withAlpha(70))),
            ]),
            const SizedBox(height: 18),
            // CREATE AN ACCOUNT
            SizedBox(
              height: 58,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFD6478F),
                  side: const BorderSide(color: Color(0xFFD6478F), width: 2.2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
                onPressed: busy ? null : () => push(context, const SignUpScreen()),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 26),
                label: Text('CREATE AN ACCOUNT', style: ts(19, w: FontWeight.w600, c: const Color(0xFFD6478F))),
              ),
            ),
            const SizedBox(height: 16),
            Text('New or unconfirmed account? We will email you a confirmation link.', textAlign: TextAlign.center, style: ts(14, w: FontWeight.w400)),
          ]),
        ),
      ),
      const SizedBox(height: 16),
    ]);
  }
}

// ------------------------------------------------------------------
// SIGN UP: username + Gmail + password + the locked details (date of
// birth, gender, country), 15+ only, then a confirmation email. The profile
// is only created AFTER the person presses Confirm in that email.
// Accounts under 18 get some limits — the sign-up form says so.
// The four details that cannot be changed later each need a tick.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final u = TextEditingController(), e = TextEditingController(), p = TextEditingController(), c = TextEditingController();
  DateTime? dob;
  String gender = '', country = '';
  bool obscure = true, accepted = false, ageOk = false, busy = false;
  // "This cannot be changed later" — one tick under each locked detail
  bool lockUser = false, lockDob = false, lockGender = false, lockCountry = false;
  bool warnLocks = false; // set after a sign-up attempt, to show the forgotten ticks in red
  String? error;

  bool get _allLocked => lockUser && lockDob && lockGender && lockCountry;

  static const _genders = [
    (
      'Male',
      Icons.male_rounded
    ),
    (
      'Female',
      Icons.female_rounded
    ),
    (
      'Other',
      Icons.transgender_rounded
    ),
    (
      'Prefer not to say',
      Icons.visibility_off_outlined
    ),
  ];

  @override
  void dispose() {
    u.dispose();
    e.dispose();
    p.dispose();
    c.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final latest = latestBirthDateFor(kMinAge); // only people who are 15 or older
    final d = await showDatePicker(
      context: context,
      initialDate: (dob != null && !dob!.isAfter(latest)) ? dob! : latest,
      firstDate: DateTime(1900),
      lastDate: latest,
      helpText: 'DATE OF BIRTH ($kMinAge+ ONLY)',
    );
    if (d != null) setState(() => dob = d);
  }

  Future<void> _pickCountry() async {
    final search = TextEditingController();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => StatefulBuilder(builder: (sheet, setSheet) {
        final q = search.text.trim().toLowerCase();
        final list = kCountries.where((x) => q.isEmpty || x.name.toLowerCase().contains(q)).toList();
        return SizedBox(
          height: MediaQuery.of(sheet).size.height * 0.75,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 12 + MediaQuery.of(sheet).viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Select your country', style: ts(20, w: FontWeight.w900)),
              const SizedBox(height: 10),
              TextField(
                controller: search,
                onChanged: (_) => setSheet(() {}),
                decoration: _pill('Search country', Icons.search_rounded),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(children: [
                  for (final x in list)
                    ListTile(
                      leading: Text(x.flag, style: const TextStyle(fontSize: 22)),
                      title: Text(x.name),
                      trailing: country == x.name ? const Icon(Icons.check_circle, color: C.pink) : null,
                      onTap: () => Navigator.pop(sheet, x.name),
                    ),
                ]),
              ),
            ]),
          ),
        );
      }),
    );
    disposeLater([
      search
    ]); // after the sheet has finished closing
    if (picked != null && mounted) setState(() => country = picked);
  }

  Future<void> submit() async {
    // all four "cannot be changed later" boxes must be ticked first
    if (!_allLocked) {
      setState(() {
        warnLocks = true;
        error = 'Please tick "This cannot be changed later" under your username, date of birth, gender and country.';
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final err = await store.startSignUp(
      username: u.text.trim(),
      dob: dob,
      gender: gender,
      nationality: country,
      email: e.text,
      password: p.text,
      confirm: c.text,
      accepted: accepted,
      ageConfirmed: ageOk,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        busy = false;
        error = err;
      });
      return;
    }
    final ok = await push<bool>(
      context,
      VerifyEmailScreen(
        title: 'Confirm Your Email',
        email: e.text.trim().toLowerCase(),
        instruction: 'Open the email we just sent and press the CONFIRM link. Your account is created right after you confirm.',
        check: store.isEmailConfirmed,
        onResend: store.resendConfirmation,
        onCancel: store.cancelPendingAuth,
      ),
    );
    if (!mounted) return;
    if (ok != true) {
      setState(() => busy = false);
      return;
    }
    final fin = await store.finishSignUp();
    if (!mounted) return;
    if (fin != null) {
      setState(() {
        busy = false;
        error = fin;
      });
      return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void showTerms() => showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Terms & Conditions'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('1. You must be at least $kMinAge years old to use WISH FINDER.\n\n'
                  '2. Accounts under $kAdultAge have some limits: no chat and no Wish Rooms, an emoji avatar instead of a phone photo or banner, text and colour stories only, no social links, website, Place or Marital Status on the profile, and the profile can only be found by the full username or User ID. The limits end automatically on your ${kAdultAge}th birthday.\n\n'
                  '3. Use WISH FINDER respectfully and only with your real identity.\n\n'
                  '4. Your username, date of birth, gender and country cannot be changed after sign-up.\n\n'
                  '5. Virtual Coins and Gifts have no real-world monetary value.\n\n'
                  '6. Birthdays and profiles are visible to other users of the app.\n\n'
                  '7. Harassment, fake accounts or misuse may lead to your account being suspended or disabled. You will see the reason when you log in, and you can appeal.\n\n'
                  '8. Never share personal information such as bank account or card details, OTPs, passwords, ID numbers or your home address with anyone.\n\n'
                  '9. Your Gmail is used only for confirmation emails, app emails and security. Questions? $kOfficialEmail'),
              const SizedBox(height: 14),
              // the complete text lives on our website
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => openLink(context, kUrlTerms),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: C.cyan.withAlpha(28), borderRadius: BorderRadius.circular(14), border: Border.all(color: C.cyan.withAlpha(110))),
                  child: Row(children: [
                    const Icon(Icons.open_in_new_rounded, color: C.cyanDark, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Read the full Terms & Conditions on our website', style: ts(13.5, w: FontWeight.w800, c: C.cyanDark).copyWith(decoration: TextDecoration.underline))),
                  ]),
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Close')),
            FilledButton(
                onPressed: () {
                  setState(() => accepted = true);
                  Navigator.pop(d);
                },
                child: const Text('Accept')),
          ],
        ),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 0, 8),
        child: Text(t, style: ts(15, w: FontWeight.w800, c: C.pinkDark)),
      );

  Widget _note(String t) => Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 0), child: Text(t, style: ts(11.5, c: C.sub)));

  @override
  Widget build(BuildContext context) {
    final minor = dob != null && isMinorDob(dob!);
    // The title "Create Account" is in the top bar; the (bigger) logos sit right below it.
    return _authScaffold('CREATE ACCOUNT', [
      const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Center(child: BrandSwitcher(height: 170)),
      ),
      _frame(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SafetyNotice(),
        const SizedBox(height: 6),
        _label('Account'),
        // ---- username ----
        TextField(
          controller: u,
          inputFormatters: [
            ...usernameFormatters,
            LengthLimitingTextInputFormatter(20)
          ],
          autocorrect: false,
          style: ts(16),
          decoration: _pill('Username', Icons.alternate_email_rounded),
        ),
        _note('3–20 characters · must include a letter · a–z, 0–9, _ and . only'),
        _lockTick(lockUser, (v) => setState(() => lockUser = v), warn: warnLocks),
        const SizedBox(height: 12),
        _emailField(e),
        _note('We email a confirmation link to this Gmail. One email = one account.'),
        const SizedBox(height: 12),
        TextField(
          controller: p,
          obscureText: obscure,
          style: ts(16),
          decoration: _pill('Password (min 8 characters)', Icons.lock_outline_rounded, suffix: IconButton(icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: C.ink), onPressed: () => setState(() => obscure = !obscure))),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: c,
          obscureText: obscure,
          style: ts(16),
          decoration: _pill('Confirm password', Icons.lock_outline_rounded),
        ),
        _label('About you'),
        // ---- date of birth ----
        _SelectTile(
          icon: Icons.cake_outlined,
          hint: 'Date of birth',
          value: dob == null ? null : '${dob!.day} ${monthNames[dob!.month - 1]} ${dob!.year}',
          onTap: _pickDob,
        ),
        _note('You must be $kMinAge or older.'),
        _lockTick(lockDob, (v) => setState(() => lockDob = v), warn: warnLocks),
        // always visible: what happens under 18
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline_rounded, size: 15, color: Color(0xFFB26A00)),
            const SizedBox(width: 5),
            Expanded(child: Text('Aged $kMinAge–${kAdultAge - 1}? Your account will have some limits (no chat or rooms, emoji avatar only…) until you turn $kAdultAge.', style: ts(11.5, c: const Color(0xFF7A4A00), w: FontWeight.w700))),
          ]),
        ),
        // the full list appears once the chosen date of birth is under 18
        if (minor) ...[
          const SizedBox(height: 10),
          const MinorLimitsCard(),
        ],
        // ---- gender ----
        const SizedBox(height: 14),
        Text('Gender', style: ts(13.5, w: FontWeight.w700, c: C.sub)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in _genders) _ChoicePill(label: g.$1, icon: g.$2, selected: gender == g.$1, onTap: () => setState(() => gender = g.$1)),
        ]),
        _lockTick(lockGender, (v) => setState(() => lockGender = v), warn: warnLocks),
        // ---- country ----
        const SizedBox(height: 14),
        _SelectTile(
          icon: Icons.public_rounded,
          hint: 'Country',
          value: country.isEmpty ? null : '${flagFor(country)}  $country',
          onTap: _pickCountry,
        ),
        _lockTick(lockCountry, (v) => setState(() => lockCountry = v), warn: warnLocks),
        const SizedBox(height: 14),
        _checkRow(ageOk, (v) => setState(() => ageOk = v), Text('I confirm that I am $kMinAge years of age or older.', style: ts(14, w: FontWeight.w600))),
        _checkRow(
          accepted,
          (v) => setState(() => accepted = v),
          Wrap(children: [
            Text('I accept the ', style: ts(14, w: FontWeight.w600)),
            InkWell(onTap: showTerms, child: Text('Terms & Conditions', style: ts(14, w: FontWeight.w800, c: const Color(0xFFD6478F)))),
          ]),
        ),
        const SizedBox(height: 12),
        // the message sits right above the button, so it is seen without scrolling up
        _err(error),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(color: const Color(0xFFFF3F9F).withAlpha(100), blurRadius: 16, offset: const Offset(0, 7))
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              height: 56,
              decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xFFFF3F9F),
                    Color(0xFFFF6BBA)
                  ]),
                  borderRadius: BorderRadius.circular(30)),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: busy ? null : submit,
                child: Center(
                  child: busy ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)) : Text('SIGN UP', style: ts(19, w: FontWeight.w600, c: Colors.white).copyWith(letterSpacing: 1.2)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: Text('Already have an account? Log in', style: ts(14.5, w: FontWeight.w600, c: const Color(0xFFD6478F))),
        ),
      ])),
      const SizedBox(height: 16),
    ]);
  }
}

// ------------------------------------------------------------------
// FORGOT PASSWORD: emails a secure reset link.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final e = TextEditingController();
  bool busy = false, sent = false;
  String? error;

  @override
  void dispose() {
    e.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    final err = await store.forgotPassword(e.text);
    if (!mounted) return;
    setState(() {
      busy = false;
      error = err;
      sent = err == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _authScaffold('Forgot Password', [
      _frame(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.lock_reset_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('Reset your password', style: ts(21, w: FontWeight.w900))),
        ]),
        const SizedBox(height: 10),
        Text('Enter the Gmail of your account. We will email you a secure link to choose a new password.', style: ts(13, c: C.sub)),
        const SizedBox(height: 14),
        _err(error),
        if (sent)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: C.green.withAlpha(30), borderRadius: BorderRadius.circular(12)),
            child: Text('If an account exists for that email, a password-reset link is on its way. Check your inbox (and Spam), then log in with the new password.', style: ts(13, c: C.green, w: FontWeight.w700)),
          )
        else ...[
          _emailField(e),
          const SizedBox(height: 16),
          GradBtn(busy ? 'SENDING…' : 'SEND RESET LINK', onTap: busy ? null : submit, height: 52, fontSize: 16),
        ],
      ])),
    ]);
  }
}
