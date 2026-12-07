import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../actions.dart';
import '../audio_service.dart';
import '../features.dart';
import '../mailbox_service.dart';
import '../minor.dart';
import '../models.dart';
import '../select_kit.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'about.dart';
import 'account_flows.dart';
import 'admin_accounts.dart';
import 'admin_gift.dart';
import 'admin_reports.dart';
import 'age_limits_page.dart';
import 'branding.dart';
import 'collection.dart';
import 'daily_tasks.dart';
import 'devices.dart';
import 'extras.dart';
import 'games.dart';
import 'general.dart';
import 'home.dart';
import 'lock_profile.dart';
import 'mailbox.dart';
import 'profile.dart';
import 'reports.dart';
import 'social.dart';
import 'stories.dart';
import 'support_inbox.dart';

// ---------------- Contact dialog (shared by Settings and the drawer) ----------------
void showContactDialog(BuildContext context) => showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Contact Support'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Questions, feedback or trouble with your account? Email us:'),
          const SizedBox(height: 10),
          SelectableText(kOfficialEmail, style: ts(16, w: FontWeight.w800, c: C.cyanDark)),
          const SizedBox(height: 8),
          Text('We usually reply within 24 hours.', style: ts(12, c: C.sub)),
        ]),
        actions: [
          TextButton(
              onPressed: () {
                Clipboard.setData(const ClipboardData(text: kOfficialEmail));
                Navigator.pop(d);
                showDoneAlert(context, emoji: '📋', title: 'Email copied', message: kOfficialEmail);
              },
              child: const Text('Copy email')),
          FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK')),
        ],
      ),
    );

// ---------------- Notifications (select + delete, Select all) ----------------
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String filter = 'All';
  final Set<String> sel = {};
  bool get selecting => sel.isNotEmpty;
  static const cats = [
    'All',
    'Friends',
    'Birthdays',
    'Wishes',
    'Gifts',
    'Chat',
    'Stories',
    'Games',
    'Rewards',
    'Events'
  ];
  static const icons = {
    'Friends': Icons.people_alt_rounded,
    'Birthdays': Icons.cake_rounded,
    'Wishes': Icons.favorite,
    'Gifts': Icons.card_giftcard,
    'Chat': Icons.chat_bubble,
    'Stories': Icons.auto_awesome,
    'Games': Icons.sports_esports_rounded,
    'Rewards': Icons.stars_rounded,
    'Events': Icons.celebration,
  };

  String _key(AppNotification n) => '${n.time.toIso8601String()}|${n.title}|${n.body}';

  void _toggle(AppNotification n) => setState(() => sel.contains(_key(n)) ? sel.remove(_key(n)) : sel.add(_key(n)));

  Future<void> _deleteSelected(List<AppNotification> all) async {
    final chosen = all.where((n) => sel.contains(_key(n))).toList();
    if (chosen.isEmpty) return;
    final ok = await confirmDialog(context, title: 'Delete ${chosen.length} notification${chosen.length == 1 ? '' : 's'}?', message: 'They are removed from your list.', confirmLabel: 'Delete', danger: true);
    if (!ok || !mounted) return;
    await store.deleteNotifications(chosen);
    if (!mounted) return;
    setState(sel.clear);
    showDoneAlert(context, emoji: '🗑️', title: 'Deleted', message: 'The notifications were removed.');
  }

  void open(AppNotification n) {
    store.readNotification(n);
    switch (n.category) {
      case 'Friends':
        push(context, const FriendsScreen(initialTab: 1));
        break;
      case 'Wishes':
      case 'Gifts':
      case 'Chat':
        final u = store.users[n.ref];
        if (u != null && store.chatVisible(u.username)) {
          push(context, ChatScreen(u.username));
        } else if (n.category == 'Gifts') {
          push(context, const GiftCollectionScreen());
        } else {
          goTab(context, 3);
        }
        break;
      case 'Stories':
        final s = features.storyById(n.ref);
        if (s == null) {
          showFailAlert(context, title: 'Story not available', message: 'This story is no longer available.');
        } else {
          push(context, StoryViewerScreen(author: s.author, startId: s.id));
        }
        break;
      case 'Games':
        push(context, GameScreen(n.ref));
        break;
      case 'Rewards':
        push(context, const MailboxScreen());
        break;
      case 'Birthdays':
        final t = store.todaysBirthdays;
        if (t.isNotEmpty) openWish(context, t.first);
        break;
      case 'Events':
        if (n.title.toLowerCase().contains('support')) push(context, const ReportsScreen());
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        final l = store.myNotifications.where((n) => filter == 'All' || n.category == filter).toList();
        return PopScope(
          canPop: !selecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(sel.clear);
          },
          child: Scaffold(
            appBar: selecting
                ? selectionAppBar(
                    count: sel.length,
                    total: l.length,
                    onClose: () => setState(sel.clear),
                    onSelectAll: () => setState(() => sel.length == l.length ? sel.clear() : sel.addAll(l.map(_key))),
                    onDelete: () => _deleteSelected(l),
                  )
                : AppBar(title: const Text('Notifications'), actions: [
                    TextButton(onPressed: store.markAllNotificationsRead, child: const Text('Mark all read')),
                  ]),
            body: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: GlassCard(
                  onTap: () => push(context, const FriendsScreen(initialTab: 1)),
                  child: Row(children: [
                    const CircleAvatar(backgroundColor: C.pink, child: Icon(Icons.person_add_alt_1_rounded, color: Colors.white)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(store.incoming.isEmpty ? 'Friend Requests' : 'Friend Requests (${store.incoming.length})', style: ts(15, w: FontWeight.w800))),
                    const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
                  ]),
                ),
              ),
              if (!store.me.notificationsOn)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: C.sub.withAlpha(25), borderRadius: BorderRadius.circular(14)),
                    child: Text('Notifications are turned OFF in Settings → Privacy. You get no new alerts.', style: ts(12, c: C.sub, w: FontWeight.w700)),
                  ),
                ),
              SizedBox(
                height: 48,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
                  for (final k in cats)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: ChoiceChip(label: Text(k), selected: filter == k, selectedColor: C.pink.withAlpha(60), onSelected: (_) => setState(() => filter = k)),
                    ),
                ]),
              ),
              Expanded(
                child: l.isEmpty
                    ? const EmptyNote('No notifications here.')
                    : ListView(padding: const EdgeInsets.all(14), children: [
                        for (final n in l)
                          Pickable(
                            selecting: selecting,
                            selected: sel.contains(_key(n)),
                            onToggle: () => _toggle(n),
                            child: GlassCard(
                              margin: const EdgeInsets.only(bottom: 10),
                              onTap: () => open(n),
                              child: Row(children: [
                                CircleAvatar(backgroundColor: C.pink.withAlpha(30), child: Icon(icons[n.category] ?? Icons.notifications, color: C.pink)),
                                const SizedBox(width: 10),
                                Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(n.title, style: ts(15, w: n.read ? FontWeight.w600 : FontWeight.w900)),
                                  Text(n.body, style: ts(13, c: C.sub)),
                                  Text('${n.category} · ${timeAgo(n.time)}', style: ts(11, c: C.cyanDark)),
                                ])),
                                if (!n.read) const CircleAvatar(radius: 5, backgroundColor: C.pink),
                              ]),
                            ),
                          ),
                      ]),
              ),
            ]),
          ),
        );
      });
}

// ---------------- Recent Activity (press and hold to select and delete) ----------------
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});
  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  final Set<String> sel = {};
  bool get selecting => sel.isNotEmpty;

  String _key(ActivityItem a) => '${a.time.toIso8601String()}|${a.text}';

  Future<void> _deleteSelected(List<ActivityItem> all) async {
    final chosen = all.where((a) => sel.contains(_key(a))).toList();
    if (chosen.isEmpty) return;
    final ok = await confirmDialog(context, title: 'Delete ${chosen.length} item${chosen.length == 1 ? '' : 's'}?', message: 'They are removed from your activity.', confirmLabel: 'Delete', danger: true);
    if (!ok || !mounted) return;
    await store.deleteActivities(chosen);
    if (!mounted) return;
    setState(sel.clear);
    showDoneAlert(context, emoji: '🗑️', title: 'Deleted', message: 'The items were removed from your activity.');
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        final l = store.myActivity;
        return PopScope(
          canPop: !selecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(sel.clear);
          },
          child: Scaffold(
            appBar: selecting
                ? selectionAppBar(
                    count: sel.length,
                    total: l.length,
                    onClose: () => setState(sel.clear),
                    onSelectAll: () => setState(() => sel.length == l.length ? sel.clear() : sel.addAll(l.map(_key))),
                    onDelete: () => _deleteSelected(l),
                  )
                : AppBar(title: const Text('Recent Activity')),
            body: l.isEmpty
                ? const EmptyNote('No activity yet.')
                : ListView(padding: const EdgeInsets.all(14), children: [
                    if (!selecting) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Press and hold an item to select and delete', style: ts(11, c: C.sub, w: FontWeight.w600))),
                    for (final a in l)
                      Pickable(
                        selecting: selecting,
                        selected: sel.contains(_key(a)),
                        onToggle: () => setState(() => sel.contains(_key(a)) ? sel.remove(_key(a)) : sel.add(_key(a))),
                        child: GlassCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          onTap: () => openActivity(context, a),
                          child: Row(children: [
                            CircleAvatar(backgroundColor: C.pink.withAlpha(30), child: Icon(a.kind == ActKind.giftIn || a.kind == ActKind.giftOut ? Icons.card_giftcard : (a.kind == ActKind.friend ? Icons.people_alt_rounded : Icons.favorite), color: C.pink)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                NameText(a.text, a.other),
                                Text(timeAgo(a.time), style: ts(12, c: C.sub)),
                              ]),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
                          ]),
                        ),
                      ),
                  ]),
          ),
        );
      });
}

// ---------------- Daily tasks (the page itself lives in daily_tasks.dart) ----------------
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});
  @override
  Widget build(BuildContext context) => const DailyTasksScreen();
}

// ---------------- Settings ----------------
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 0, 8),
        child: Text(t, style: ts(18, w: FontWeight.w900, c: C.pinkDark)),
      );

  Widget _link(BuildContext c, IconData i, String t, VoidCallback f, {String? sub}) => GlassCard(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        onTap: f,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(i, color: C.cyanDark),
          title: Text(t, style: ts(15, w: FontWeight.w700)),
          subtitle: sub == null ? null : Text(sub, style: ts(12, c: C.sub)),
          trailing: const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
        ),
      );

  /// A switch card. With [onChanged] null the switch is greyed out.
  Widget _switchCard(String title, String sub, bool value, ValueChanged<bool>? onChanged) => GlassCard(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: C.pink,
          title: Text(title, style: ts(15, w: FontWeight.w700)),
          subtitle: Text(sub, style: ts(12, c: C.sub)),
          value: value,
          onChanged: onChanged,
        ),
      );

  /// Theme: LIGHT is active; DARK is shown but locked for now.
  Widget _themeCard() => GlassCard(
        margin: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.palette_rounded, color: C.cyanDark),
            const SizedBox(width: 12),
            Text('Theme', style: ts(15, w: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(gradient: C.pinkGrad, borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.light_mode_rounded, size: 18, color: Colors.white),
                  const SizedBox(width: 6),
                  Text('LIGHT', style: ts(13, w: FontWeight.w900, c: Colors.white)),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.55,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(color: C.sub.withAlpha(25), borderRadius: BorderRadius.circular(20), border: Border.all(color: C.sub.withAlpha(90))),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.dark_mode_rounded, size: 18, color: C.sub),
                      const SizedBox(width: 6),
                      Text('DARK', style: ts(13, w: FontWeight.w900, c: C.sub)),
                      const SizedBox(width: 6),
                      const Icon(Icons.lock_rounded, size: 15, color: C.sub),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text('Dark mode is not available yet.', style: ts(11.5, c: C.sub, w: FontWeight.w600)),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Settings', Icons.settings_rounded)),
        body: Live((c) {
          final me = store.me;
          final isAdmin = me.authUid == kAdminUid;
          final minor = store.iAmMinor;
          final locked = minor || me.lockName || me.lockId;
          return ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 28), children: [
            // ---------------- GENERAL ----------------
            _title('General'),
            _themeCard(),
            GlassCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                const Icon(Icons.language_rounded, color: C.cyanDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Language', style: ts(15, w: FontWeight.w800)),
                    Text('Currently unavailable', style: ts(12, c: C.sub, w: FontWeight.w600)),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: C.sub.withAlpha(30), borderRadius: BorderRadius.circular(10)),
                  child: Text('English', style: ts(11.5, w: FontWeight.w800, c: C.sub)),
                ),
              ]),
            ),
            // ONE option: AUDIO (it opens MUSIC and SONG)
            ListenableBuilder(
              listenable: audio,
              builder: (context, _) => _link(
                context,
                Icons.headphones_rounded,
                'Audio',
                () => push(context, const AudioScreen()),
                sub: 'Music: ${audio.music == null ? 'off' : kMusicNames[audio.music! - 1]} · Song: ${audio.song == null ? 'off' : kSongNames[audio.song! - 1]}',
              ),
            ),
            // ---------------- PRIVACY ----------------
            _title('Privacy'),
            _switchCard('Notifications', me.notificationsOn ? 'ON – you get alerts for messages, wishes, gifts, stories and games' : 'OFF – you will not get any alerts or new notifications', me.notificationsOn, (v) => store.update(() => me.notificationsOn = v)),
            _switchCard('Online Status', me.showOnline ? 'ON – friends can see when you are online' : 'OFF – your status is hidden', me.showOnline, (v) => store.update(() => me.showOnline = v)),
            _switchCard('Show my birth year', me.showBirthYear ? 'ON – others see your birthday with the year' : 'OFF – others see only the day and month', me.showBirthYear, (v) => store.update(() => me.showBirthYear = v)),
            _switchCard('Show my birthday in Explore', me.exploreVisible ? 'ON – on your birthday, everyone can find you in Search → Explore' : 'OFF – you will not appear in Explore', me.exploreVisible, (v) => store.update(() => me.exploreVisible = v)),
            _switchCard(
              "Show my profile in others' Friend Suggestions",
              minor ? 'OFF – available when you turn $kAdultAge' : (me.showInSuggestions ? 'ON – other people may be suggested to add you' : 'OFF – you are not suggested to others'),
              minor ? false : me.showInSuggestions,
              minor ? null : (v) => store.update(() => me.showInSuggestions = v),
            ),
            if (isAdmin) _switchCard('Hide About, Wish Gallery & Wishlist', me.adminHideSections ? 'ON – other users cannot see these 3 sections on your profile' : 'OFF – other users can see them', me.adminHideSections, (v) => store.update(() => me.adminHideSections = v)),
            // ---------------- CONTROLS AND LIMITS ----------------
            _title('Controls and Limits'),
            _link(context, Icons.shield_outlined, 'Under 18 Limits', () => push(context, const AgeLimitsScreen()), sub: 'What accounts of 15–17 year olds can and cannot do'),
            _link(context, Icons.lock_person_rounded, 'Lock my profile', () => push(context, const LockProfileScreen()), sub: locked ? 'ON — a 5-letter key is needed to open your profile' : 'OFF — set a key and view it here'),
            _link(context, Icons.block_rounded, 'Blocked Users', () => push(context, const BlockedUsersScreen()), sub: 'People you blocked'),
            // ---------------- SUPPORT ----------------
            _title('Support'),
            _link(context, Icons.bug_report_outlined, 'Report a Problem', () => push(context, const ReportsScreen()), sub: 'Send a report, see replies'),
            _link(context, Icons.verified_user_rounded, 'Request For Verification', () => push(context, const VerificationScreen()), sub: 'Currently not available'),
            FutureBuilder<bool>(
              future: isSupportAdmin(),
              builder: (c, s) => s.data == true ? _link(context, Icons.support_agent_rounded, 'Support Inbox', () => push(context, const SupportInboxScreen()), sub: 'Read and answer user reports') : const SizedBox.shrink(),
            ),
            // ADMIN ONLY
            if (isAdmin) _link(context, Icons.flag_rounded, 'Reports (Admin)', () => push(context, const AdminReportsScreen()), sub: 'Users, stories and messages that were reported'),
            if (isAdmin) _link(context, Icons.gpp_bad_rounded, 'Suspend / Disable Accounts (Admin)', () => push(context, const AdminAccountsScreen()), sub: 'Search a user and restrict the account'),
            if (me.username == kMainAdmin) _link(context, Icons.card_giftcard_rounded, 'Send Coins Gift / Message (Admin)', () => push(context, const AdminGiftScreen()), sub: 'Send Coins and messages through the Mailbox'),
            _link(context, Icons.help_outline, 'Help & FAQ', () => push(context, const FaqScreen())),
            _link(context, Icons.support_agent, 'Contact Support', () => showContactDialog(context), sub: kOfficialEmail),
            // ---------------- ABOUT US ----------------
            _title('About Us'),
            _link(context, Icons.info_outline_rounded, 'About Wish Finder', () => push(context, const AboutWishFinderScreen()), sub: 'Links, policies, copyright and credits'),
            _link(context, Icons.system_update_rounded, 'About Updates', () => push(context, const AboutUpdatesScreen()), sub: 'Version, updates and release notes'),
            // ---------------- ACCOUNT ----------------
            _title('Account'),
            _link(context, Icons.manage_accounts_rounded, 'Email & Password', () => push(context, const EmailPasswordScreen()), sub: store.currentEmail),
            _link(context, Icons.logout, 'Logout', () => confirmLogout(context)),
          ]);
        }),
      );
}

/// Email & Password: my email, change email, change password, device
/// management and (at the bottom) delete account.
class EmailPasswordScreen extends StatelessWidget {
  const EmailPasswordScreen({super.key});

  Widget _tile(IconData i, String t, VoidCallback f, {String? sub}) => GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        onTap: f,
        child: Row(children: [
          Icon(i, color: C.cyanDark),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: ts(15, w: FontWeight.w800)),
              if (sub != null) Text(sub, style: ts(12, c: C.sub)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Email & Password', Icons.manage_accounts_rounded)),
        body: Live((c) => ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              GlassCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  const Icon(Icons.alternate_email, color: C.cyanDark),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('My Email ID', style: ts(12, c: C.sub, w: FontWeight.w700)),
                      SelectableText(store.currentEmail, style: ts(15, w: FontWeight.w800)),
                      Text('Private — only you can see it.', style: ts(11, c: C.sub)),
                    ]),
                  ),
                ]),
              ),
              _tile(Icons.mail_outline_rounded, 'Change Email ID', () => push(context, const ChangeEmailScreen())),
              _tile(Icons.lock_reset, 'Change Password', () => push(context, const ChangePasswordScreen())),
              GlassCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  const Icon(Icons.devices_rounded, color: C.cyanDark),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Device Management', style: ts(15, w: FontWeight.w800)),
                      Text('See where you are logged in', style: ts(12, c: C.sub)),
                    ]),
                  ),
                  SizedBox(width: 92, child: GradBtn('MANAGE', height: 36, fontSize: 12.5, onTap: () => push(context, const DeviceManagementScreen()))),
                ]),
              ),
              const SizedBox(height: 22),
              GlassCard(
                onTap: () => push(context, const DeleteAccountScreen()),
                gradient: const LinearGradient(colors: [
                  Color(0xFFFFE3E3),
                  Color(0xFFFFF0F0)
                ]),
                child: Row(children: [
                  const Icon(Icons.delete_forever_rounded, color: Colors.red, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('DELETE ACCOUNT', style: ts(15, w: FontWeight.w900, c: Colors.red)),
                      Text('Permanently delete your account and all your data', style: ts(12, c: Colors.red.shade700)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.red),
                ]),
              ),
            ])),
      );
}

class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});
  @override
  Widget build(BuildContext context) {
    const faqs = [
      (
        'What is a Birthday Wish?',
        'A Birthday Wish is the greeting you send to someone ON THEIR BIRTHDAY — you do not need to be friends. The big BIRTHDAY WISH button appears on their profile only that day, and each one you send raises your Wish Count by 100.'
      ),
      (
        'What is a Custom Wish?',
        'A Custom Wish is a personal message you write yourself — for a birthday, an anniversary, a graduation or just because. It is free, you can send up to two to the same person per day, and each one earns you +10 Wishes (up to 10 a day).'
      ),
      (
        'What is an automated Birthday Wish?',
        'On someone\'s profile tap the bell and switch on the automated wish. The wish is stamped 12:00 AM in THEIR country time on their birthday and is delivered as soon as your app or theirs is open that day. You can schedule it for as many people as you like.'
      ),
      (
        'Do I need to be friends to send Wishes or Gifts?',
        'No. Birthday Wishes, Custom Wishes and Gifts can go to anyone. They show up as cards in your chat when you are friends. Only friends can send messages.'
      ),
      (
        'Is there an age limit?',
        'Yes. You must be at least 15 years old to create an account.'
      ),
      (
        'What changes if I am under 18?',
        'Accounts under 18 have some limits until the 18th birthday: no free-text chat and no Wish Rooms (Wish and Gift cards, Games and Stories from friends still work), an emoji avatar instead of a phone photo or banner, text and colour Stories only, no social links, website or Place on the profile, no QR code, no friend suggestions, and the profile is always protected by a 5-letter key (people must type it to open the profile from Search). The limits are lifted automatically on your 18th birthday. You can read them in Settings → Controls and Limits.'
      ),
      (
        'What is "Lock my profile"?',
        'Every user has a private 5-letter key. In Settings → Controls and Limits → Lock my profile you choose whether people who search your username, your User ID, or both must type that key before your profile opens. Adults can also hide their profile picture from strangers (also in the rankings) until the key is entered. Friends never need the key and always see your profile and picture. You can see your key with VIEW MY KEY. While a lock is ON you are left out of friend suggestions, but you still appear in Explore on your birthday. Accounts under 18 have both locks ON and cannot turn them off.'
      ),
      (
        'What is "Show my profile in others\' Friend Suggestions"?',
        'It is in Settings → Privacy. When it is ON, other people may see you in their Find Friends list. When it is OFF, you are never suggested. Accounts under 18 have it OFF until they turn 18.'
      ),
      (
        'Can I turn notifications off?',
        'Yes. In Settings → Privacy, turn Notifications OFF. You then get no phone alerts and no new notifications. Your Mailbox rewards still arrive.'
      ),
      (
        'What are Stories?',
        'Stories sit at the top of the Messages tab. A Story is a photo and/or text your friends can see for 24 hours (accounts under 18 post text and colour Stories). You can mention friends in it, and friends can react to it — the reaction arrives in your chat. Only friends can ever see your stories.'
      ),
      (
        'How do the games work?',
        'Open the side menu and tap PLAY GAMES. In the FRIENDS tab invite a friend to Tic-Tac-Toe or Memory Match. Each win earns 100 Coins in your Mailbox (up to 3 rewarded wins per friend per day). Leaving a running game counts as a loss and earns nothing.'
      ),
      (
        'What is Audio?',
        'In Settings → General → Audio you find MUSIC and SONG. MUSIC plays softly in the whole app while you are logged in. SONG plays only while you play a game (the music pauses during the game and continues afterwards).'
      ),
      (
        'What is the Mailbox?',
        'The Mailbox (the envelope on the Home screen) holds every reward: daily task Coins, Bonus Spin prizes, game wins, season rewards, birthday gifts and gifts or messages from the Support Team. Tap CLAIM to add the Coins to your balance. Claimed letters can be deleted.'
      ),
      (
        'How do the daily tasks work?',
        'Every day you can complete up to 6 tasks (login, Custom Wish, Birthday Wish, Gift, chat with a friend, friend request). Accounts under 18 have 5 tasks, without the chat task. Each reward arrives in your Mailbox at once. Tasks reset at 00:00 in your country.'
      ),
      (
        'What is the Bonus Spin?',
        'When you finish EVERY daily task, you unlock one Bonus Spin for the day. Spin the wheel and win 50, 100, 150, 200, 250, 500 or even 1000 Coins. The small prizes come up more often than the big ones. Your prize arrives in your Mailbox.'
      ),
      (
        'What is the Shop?',
        'Open SHOP in the side menu and slide through its pages: Boosters (Streak Freeze, Task Pass, Story Boost, Gift Coupon), Fonts for your name, Name colours and tags, Avatar frames, Profile colours (header, About and Showcase), Chat looks (bubble colours, message animations, backgrounds, emoji packs) and Card themes. Everything is bought with Coins. Press USE to switch an item on. The My items page lists what you own. The real-money section is locked for now.'
      ),
      (
        'How do I delete messages?',
        'Press and hold any item in a chat (a message, a game invitation, a story card, a Wish or a Gift card) to select it, tap more to select several or use "Select all", then tap the bin. "Delete for me" hides them only for you. "Delete for everyone" removes your own messages from the last 48 hours for both of you.'
      ),
      (
        'What is the Wishlist?',
        'Open MY WISHLIST in the side menu and add things you would love. Your friends can see the list (on their profile, with the small gift icon in About) and tap "I\'ll get this" so nobody buys the same gift twice. You never see who picked what — it stays a surprise.'
      ),
      (
        'What is Explore?',
        'In the Search tab, EXPLORE shows everyone who celebrates a birthday today and tomorrow, so you can send them a Wish. You can switch this off for yourself in Settings.'
      ),
      (
        'What is the QR code?',
        'Adults (18+) have a QR code: the small QR icon at the top right of your Profile, and in the About card of other adults\' profiles. Let a friend scan it with the app (side menu → QR CODE → SCAN) and their phone opens your profile with the ADD FRIEND button. A scanned code skips the profile key. Accounts under 18 cannot show or scan QR codes.'
      ),
      (
        'Can I add my own events to the calendar?',
        'Yes. Open the Calendar from Home and tap ADD EVENT. Pick a date, an emoji and a name, and switch on "Repeat every year" for anniversaries. Your events appear on the month grid and in the UPCOMING list. Only you can see them.'
      ),
      (
        'How does Invite & Earn work?',
        'Open INVITE & EARN in the side menu. Share your code (8 letters and numbers) or link. When a friend enters your code, you both get 200 Coins in your Mailbox. The page shows how many users used your code and who they are. You can enter another person\'s code only once, but you can invite as many people as you like.'
      ),
      (
        'Why can I not add a website link?',
        'Website links can only be added by verified accounts. Everybody aged 18 or older can add their Instagram, Facebook, X, LinkedIn and Discord links in Edit Profile.'
      ),
      (
        'How do I report a problem?',
        'Go to Settings → Report a Problem, pick a topic and describe it. The Wish Finder Support Team answers inside the app — you will see the status (Open, Replied, Closed) and a Ticket ID, and you can reply back. Genuine reports may receive special rewards.'
      ),
      (
        'How do I earn Coins?',
        'Complete the daily tasks, spin the Bonus Wheel, claim Wish Gallery milestones, win games, invite friends and finish high in the monthly Season Ranking. All rewards are claimed in the Mailbox.'
      ),
      (
        'How do Gifts work?',
        'Open a profile or a chat, tap Gift, pick an item and confirm. Coins are deducted instantly and the Gift\'s Wish bonus is added to your Wish Count.'
      ),
      (
        'How does the Season Ranking work?',
        'The season resets every month (S1, S2, S3 …). When it ends, the top 1000 users receive Coins (in the Mailbox) and the top 100 also receive a badge for their position. Users with 0 Wishes are not ranked. If two people have the same number of Wishes, the one who reached that number first ranks higher. The Career ranking has no rewards — only the current top 5 get a shining tag.'
      ),
      (
        'Public and private rooms',
        'Anyone aged 18 or older can join a public room. A private room needs the Room Admin to accept your join request. Every room has its own 5-digit room number you can search. Accounts under 18 cannot join or be added to rooms.'
      ),
      (
        'How do I find a user?',
        'Search by their User ID (for example 10001) or by the start of their username. If the person turned on "Lock my profile", you must type their FULL username (or full User ID) and then their 5-letter key. Accounts under 18 are always protected this way.'
      ),
      (
        'Why do I get a confirmation email?',
        'To keep accounts genuine we email a confirmation link when you sign up, log in with an unconfirmed account, change your email or change your password. Press the CONFIRM link in the email and the app continues by itself. If the email does not arrive, check Spam. If the server is busy, try again tomorrow.'
      ),
      (
        'Why was I told "TOO MANY ATTEMPTS"?',
        'After 3 wrong passwords within a minute, login is paused for a minute to protect your account. Wait a minute and try again.'
      ),
      (
        'Why was my account suspended or disabled?',
        'The Wish Finder Support Team can suspend (for a set time) or disable an account that breaks the rules, for example by harassment, fake accounts or misuse. When you try to log in you see the reason. If you think it is a mistake, write to $kOfficialEmail and tell us your username.'
      ),
      (
        'Can I change my username or date of birth?',
        'No. Username (3–20 characters), date of birth, gender and country are locked after account creation. You can change your name, bio, hobbies and photo any time.'
      ),
      (
        'What happens when I block someone?',
        'They are removed from your friends and can no longer see your profile or stories, or contact you. You can see and unblock them in Settings → Controls and Limits → Blocked Users.'
      ),
      (
        'What is "Request For Verification"?',
        'It is in Settings → Support. Verified accounts get the Blue Tick. This feature is not available yet.'
      ),
      (
        'Is it safe to share personal details?',
        "No. Never share bank account or card details, OTPs, passwords, ID numbers or your home address with anyone on WISH FINDER."
      ),
      (
        'I forgot my password',
        'Tap "Forgot password?" on the login screen. We email a secure reset link to your Gmail.'
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Help & FAQ')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        const SafetyNotice(),
        for (final f in faqs)
          GlassCard(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text(f.$1, style: ts(15, w: FontWeight.w800)),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.$2, style: ts(14, c: C.sub))
              ],
            ),
          ),
        const SizedBox(height: 6),
        GlassCard(
          onTap: () => showContactDialog(context),
          child: Row(children: [
            const Icon(Icons.support_agent, color: C.cyanDark),
            const SizedBox(width: 10),
            Expanded(child: Text('Still need help? $kOfficialEmail', style: ts(14, w: FontWeight.w800))),
          ]),
        ),
      ]),
    );
  }
}

/// The people you blocked — shown only after you open this page.
class BlockedUsersScreen extends StatelessWidget {
  const BlockedUsersScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Blocked Users')),
        body: Live((c) {
          final l = store.blockedUsers;
          if (l.isEmpty) return const EmptyNote("You haven't blocked anyone.");
          return ListView(padding: const EdgeInsets.all(14), children: [
            for (final u in l)
              GlassCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Avatar(u, size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(u.name, style: ts(15, w: FontWeight.w700)),
                      Text('@${u.username}', style: ts(12, c: C.sub)),
                    ]),
                  ),
                  GradBtn('Unblock', height: 34, fontSize: 12, gradient: C.cyanGrad, onTap: () {
                    store.unblockUser(u.username);
                    showDoneAlert(context, emoji: '✅', title: 'User unblocked', message: '${u.name} is unblocked.');
                  }),
                ]),
              ),
          ]);
        }),
      );
}
