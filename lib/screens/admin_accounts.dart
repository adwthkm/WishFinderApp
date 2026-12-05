import 'package:material_ui/material_ui.dart';
import '../account_status.dart';
import '../clock.dart';
import '../mailbox_service.dart';
import '../models.dart';
import '../safe_dispose.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';

/// A plain question with a clear CANCEL and CONFIRM button.
Future<bool> _confirm(BuildContext context, {required String title, required String message, required String label}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('CANCEL')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(d, true), child: Text(label)),
      ],
    ),
  );
  return r == true;
}

const LinearGradient _redGrad = LinearGradient(colors: [
  Color(0xFFFF8A5B),
  Color(0xFFFF3B5C)
]);

// ===========================================================================
// The page where the admin restricts ONE account (opened from the search
// result, from a report, or from an appeal). Pops `true` when it saved.
// ===========================================================================
class AccountActionScreen extends StatefulWidget {
  final AppUser user;
  final bool startDisable;
  const AccountActionScreen(this.user, {super.key, this.startDisable = false});
  @override
  State<AccountActionScreen> createState() => _AccountActionScreenState();
}

class _AccountActionScreenState extends State<AccountActionScreen> {
  final reason = TextEditingController();
  late int mode = widget.startDisable ? 1 : 0; // 0 = suspend · 1 = disable
  int days = 7;
  bool saving = false;
  String? error;

  AppUser get u => widget.user;

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  /// Exactly what the person will read when they try to log in.
  String _preview() {
    final now = clock.nowUtc.millisecondsSinceEpoch;
    return statusMessage(AccountStatus(
      username: u.username,
      uid: u.authUid,
      status: mode == 1 ? 'disabled' : 'suspended',
      reason: reason.text,
      until: mode == 1 ? 0 : now + days * Duration.millisecondsPerDay,
      at: now,
    ));
  }

  Future<void> _submit() async {
    if (reason.text.trim().length < 5) {
      setState(() => error = 'Write the reason first (at least 5 characters). The user will read it.');
      return;
    }
    final disable = mode == 1;
    final ok = await _confirm(
      context,
      title: disable ? 'Disable @${u.username}?' : 'Suspend @${u.username}?',
      message: disable ? 'The account is logged out and cannot be used until you restore it. It is also hidden from everybody.' : 'The account is logged out and cannot be used for $days day${days == 1 ? '' : 's'}.',
      label: 'CONFIRM',
    );
    if (!ok || !mounted) return;
    setState(() {
      saving = true;
      error = null;
    });
    final e = disable ? await accountStatus.disable(u, reason.text) : await accountStatus.suspend(u, days, reason.text);
    if (!mounted) return;
    if (e != null) {
      setState(() {
        saving = false;
        error = e;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final disable = mode == 1;
    return Scaffold(
      appBar: AppBar(title: Text('Restrict @${u.username}')),
      // the buttons stay at the bottom of the screen, always visible
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          decoration: BoxDecoration(color: Colors.white.withAlpha(245), boxShadow: [
            BoxShadow(color: C.cyan.withAlpha(40), blurRadius: 12, offset: const Offset(0, -3))
          ]),
          child: Row(children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(shape: const StadiumBorder(), side: BorderSide(color: C.sub.withAlpha(140), width: 1.5)),
                  onPressed: saving ? null : () => Navigator.pop(context, false),
                  child: Text('CANCEL', style: ts(14, w: FontWeight.w800, c: C.sub)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: GradBtn(
                saving ? 'SAVING…' : (disable ? 'CONFIRM DISABLE' : 'CONFIRM SUSPENSION'),
                icon: disable ? Icons.block_rounded : Icons.pause_circle_outline_rounded,
                // FIXED: Provide a greyed-out fallback gradient instead of null
                gradient: disable
                    ? _redGrad
                    : const LinearGradient(colors: [
                        Colors.grey,
                        Colors.grey
                      ]),
                height: 52,
                fontSize: 14.5,
                onTap: saving ? null : _submit,
              ),
            ),
          ]),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
        GlassCard(
          margin: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            Avatar(u, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NameWithTick(u, ts(17, w: FontWeight.w900)),
                Text('@${u.username} · ID ${u.userId}', style: ts(12, c: C.sub)),
              ]),
            ),
          ]),
        ),
        PillTabs<int>(
          items: const [
            (
              0,
              'SUSPEND',
              Icons.pause_circle_outline_rounded
            ),
            (
              1,
              'DISABLE',
              Icons.block_rounded
            ),
          ],
          value: mode,
          onChanged: (v) => setState(() => mode = v),
        ),
        const SizedBox(height: 10),
        Text(disable ? 'DISABLE = permanent. The account stays disabled until you restore it, and it is hidden from search, rankings and friend lists.' : 'SUSPEND = temporary. The user cannot log in until the time is over.', style: ts(12.5, c: C.sub, w: FontWeight.w700)),
        if (!disable) ...[
          const SizedBox(height: 14),
          Text('For how long?', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in const [
              1,
              3,
              7,
              30,
              90
            ])
              ChoiceChip(
                label: Text(d == 1 ? '1 day' : '$d days'),
                selected: days == d,
                selectedColor: C.pink.withAlpha(60),
                onSelected: (_) => setState(() => days = d),
              ),
          ]),
        ],
        const SizedBox(height: 14),
        Text('Reason (the user reads this when they try to log in)', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
        const SizedBox(height: 8),
        TextField(controller: reason, maxLines: 4, maxLength: 300, onChanged: (_) => setState(() => error = null), decoration: const InputDecoration(hintText: 'e.g. Harassing other users…')),
        if (error != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.red.withAlpha(25), borderRadius: BorderRadius.circular(12)),
            child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800)),
          ),
        const SizedBox(height: 4),
        Text('What @${u.username} will see:', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.red.withAlpha(18), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.red.withAlpha(70))),
          child: Text(_preview(), style: ts(12.5, c: Colors.red.shade900, w: FontWeight.w700)),
        ),
      ]),
    );
  }
}

// ===========================================================================
// Settings → Suspend / Disable Accounts (Admin)
// ===========================================================================
class AdminAccountsScreen extends StatefulWidget {
  const AdminAccountsScreen({super.key});
  @override
  State<AdminAccountsScreen> createState() => _AdminAccountsScreenState();
}

class _AdminAccountsScreenState extends State<AdminAccountsScreen> {
  final q = TextEditingController();
  AppUser? found;
  AccountStatus? foundStatus;
  bool busy = false, loadingList = true;
  String? message;
  List<AccountStatus> restricted = [];
  List<Appeal> appeals = [];

  @override
  void initState() {
    super.initState();
    _loadLists();
  }

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  Future<void> _loadLists() async {
    final r = await accountStatus.listRestricted();
    final a = await accountStatus.listOpenAppeals();
    if (!mounted) return;
    setState(() {
      restricted = r;
      appeals = a;
      loadingList = false;
    });
  }

  Future<void> _find([String? text]) async {
    if (text != null) q.text = text;
    setState(() {
      busy = true;
      message = null;
      found = null;
      foundStatus = null;
    });
    final u = await accountStatus.findUser(q.text);
    final st = u == null ? null : await accountStatus.statusOf(u.username);
    if (!mounted) return;
    setState(() {
      busy = false;
      found = u;
      foundStatus = st;
      if (u == null) message = 'No user found with that username or User ID.';
    });
  }

  String _statusLine(AccountStatus? s) {
    if (s == null || s.status == 'active') return 'Active';
    if (s.isDisabled) return 'DISABLED (permanent)';
    return s.restricted ? 'SUSPENDED until ${statusDate(s.until)}' : 'Suspension ended';
  }

  Future<void> _open(AppUser u, {required bool disable}) async {
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => AccountActionScreen(u, startDisable: disable)));
    if (!mounted) return;
    if (done == true) {
      toast(context, disable ? '@${u.username} is disabled.' : '@${u.username} is suspended.');
      await _find(u.username);
      _loadLists();
    }
  }

  Future<void> _restore(AppUser u) async {
    final ok = await _confirm(context, title: 'Restore @${u.username}?', message: 'The account can be used again straight away.', label: 'CONFIRM');
    if (!ok || !mounted) return;
    final e = await accountStatus.restore(u);
    if (!mounted) return;
    if (e != null) {
      toast(context, e);
      return;
    }
    toast(context, '@${u.username} is restored.');
    if (found?.username == u.username) await _find(u.username);
    _loadLists();
  }

  Future<void> _restoreByName(String username) async {
    final u = await accountStatus.findUser(username);
    if (!mounted) return;
    if (u == null) {
      toast(context, 'That account no longer exists.');
      return;
    }
    await _restore(u);
  }

  Future<void> _reject(Appeal a) async {
    final reply = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Reject the appeal of @${a.username}?'),
        content: TextField(controller: reply, maxLines: 3, maxLength: 200, decoration: const InputDecoration(hintText: 'Answer the user will read (optional)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('CANCEL')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('CONFIRM')),
        ],
      ),
    );
    final text = reply.text;
    disposeLater([
      reply
    ]);
    if (ok != true || !mounted) return;
    final e = await accountStatus.rejectAppeal(a.username, text);
    if (!mounted) return;
    toast(context, e ?? 'Appeal rejected.');
    _loadLists();
  }

  Widget _result(AppUser u) {
    final protected = u.authUid == kAdminUid || u.username == kMainAdmin;
    final restrictedNow = foundStatus?.restricted == true;
    final hasStatus = foundStatus != null && foundStatus!.status != 'active';
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(u, size: 54),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NameWithTick(u, ts(17, w: FontWeight.w900)),
              Text('@${u.username} · ID ${u.userId}', style: ts(12, c: C.sub)),
              Text('${u.nationality.isEmpty ? '' : '${flagFor(u.nationality)} ${u.nationality} · '}born ${u.dob.year}', style: ts(12, c: C.sub)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: (restrictedNow ? Colors.red : C.green).withAlpha(28), borderRadius: BorderRadius.circular(14)),
          child: Text('Status: ${_statusLine(foundStatus)}', style: ts(13, w: FontWeight.w900, c: restrictedNow ? Colors.red.shade700 : C.green)),
        ),
        if (restrictedNow && (foundStatus?.reason ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Reason given: ${foundStatus!.reason}', style: ts(12.5, c: C.sub, w: FontWeight.w600))),
        const SizedBox(height: 12),
        if (protected)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: C.sub.withAlpha(25), borderRadius: BorderRadius.circular(12)),
            child: Text('This is the main admin account. It can never be suspended or disabled, so there are no buttons here. Search another username to test.', style: ts(12.5, c: C.sub, w: FontWeight.w700)),
          )
        else ...[
          Row(children: [
            Expanded(child: GradBtn('SUSPEND', icon: Icons.pause_circle_outline_rounded, height: 46, fontSize: 14, onTap: () => _open(u, disable: false))),
            const SizedBox(width: 10),
            Expanded(child: GradBtn('DISABLE', icon: Icons.block_rounded, gradient: _redGrad, height: 46, fontSize: 14, onTap: () => _open(u, disable: true))),
          ]),
          if (hasStatus) ...[
            const SizedBox(height: 10),
            GradBtn('RESTORE ACCOUNT', icon: Icons.lock_open_rounded, gradient: C.cyanGrad, height: 46, fontSize: 14, onTap: () => _restore(u)),
          ],
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (store.user?.authUid != kAdminUid) {
      return Scaffold(appBar: AppBar(title: const Text('Accounts')), body: const EmptyNote('Only the main admin can use this page.'));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Suspend / Disable Accounts')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            const Text('🛡️', style: TextStyle(fontSize: 32)),
            const SizedBox(width: 12),
            Expanded(child: Text('Suspend = temporary. Disable = permanent and hidden. The user sees your reason at login and can appeal.', style: ts(12.5, w: FontWeight.w700, c: Colors.white))),
          ]),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: q,
          autocorrect: false,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => busy ? null : _find(),
          decoration: InputDecoration(
            hintText: 'Username or User ID',
            prefixIcon: const Icon(Icons.search_rounded, color: C.pink),
            suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: busy ? null : _find),
          ),
        ),
        const SizedBox(height: 12),
        if (busy) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
        if (message != null) EmptyNote(message!),
        if (found != null) _result(found!),
        // ---- appeals ----
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 0, 8),
          child: Row(children: [
            Expanded(child: Text('Appeals (${appeals.length})', style: ts(15, w: FontWeight.w900))),
            IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _loadLists),
          ]),
        ),
        if (!loadingList && appeals.isEmpty) const EmptyNote('No appeals waiting.'),
        for (final a in appeals)
          GlassCard(
            margin: const EdgeInsets.only(bottom: 10),
            gradient: const LinearGradient(colors: [
              Color(0xFFFFF4D6),
              Color(0xFFFFE3F2)
            ]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('@${a.username}', style: ts(15, w: FontWeight.w900))),
                TextButton(onPressed: () => _find(a.username), child: const Text('OPEN')),
              ]),
              Text(a.text, style: ts(13, c: C.sub, w: FontWeight.w600)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: GradBtn('RESTORE ACCOUNT', icon: Icons.lock_open_rounded, gradient: C.cyanGrad, height: 42, fontSize: 12.5, onTap: () => _restoreByName(a.username))),
                const SizedBox(width: 8),
                Expanded(child: GradBtn('REJECT', icon: Icons.close_rounded, gradient: _redGrad, height: 42, fontSize: 12.5, onTap: () => _reject(a))),
              ]),
            ]),
          ),
        // ---- restricted accounts ----
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 0, 8),
          child: Text('Restricted accounts (${restricted.length})', style: ts(15, w: FontWeight.w900)),
        ),
        if (loadingList) const Center(child: CircularProgressIndicator()),
        if (!loadingList && restricted.isEmpty) const EmptyNote('No suspended or disabled accounts.'),
        for (final s in restricted)
          GlassCard(
            margin: const EdgeInsets.only(bottom: 8),
            onTap: () => _find(s.username),
            child: Row(children: [
              Icon(s.isDisabled ? Icons.block_rounded : Icons.pause_circle_outline_rounded, color: s.isDisabled ? Colors.red : C.pinkDark),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('@${s.username}', style: ts(14.5, w: FontWeight.w800)),
                  Text(s.isDisabled ? 'Disabled' : (s.restricted ? 'Suspended until ${statusDate(s.until)}' : 'Suspension ended ${statusDate(s.until)}'), style: ts(12, c: C.sub, w: FontWeight.w600)),
                  Text(s.reason, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12, c: C.sub)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
            ]),
          ),
      ]),
    );
  }
}
