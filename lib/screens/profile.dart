import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../app_info.dart';
import '../mailbox_service.dart';
import '../minor.dart';
import '../models.dart';
import '../premium_fx.dart';
import '../shop_look.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'about.dart';
import 'branding.dart';
import 'celebrate.dart';
import 'collection.dart';
import 'country_clock.dart';
import 'edit_profile.dart';
import 'qr_friends.dart';
import 'reminders.dart';
import 'search.dart';
import 'social.dart';
import 'social_links.dart';
import 'user_qr_sheet.dart';
import 'wishlist.dart';

/// Small "ID 10001" pill shown on profiles.
Widget userIdPill(AppUser u, {Color color = Colors.white}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withAlpha(55), borderRadius: BorderRadius.circular(10)),
      child: Text('ID ${u.userId}', style: ts(11, w: FontWeight.w800, c: color)),
    );

/// A small round icon (white, thin cyan ring) — used for the QR, clock and Wishlist icons.
class _MiniIcon extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  const _MiniIcon(this.icon, this.tip, this.onTap);
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: Colors.white.withAlpha(235), shape: BoxShape.circle, border: Border.all(color: C.cyan.withAlpha(120), width: 1.2)),
            child: Icon(icon, size: 18, color: C.cyanDark),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Shared profile design (used by OUR profile tab and by OTHER users' profiles)
// ---------------------------------------------------------------------------

/// Big gradient header. The shining Career tag + frame appear ONLY while the
/// player is in the current Career top five.
class _ProfileHeader extends StatelessWidget {
  final AppUser u;
  final bool isMe;
  final String status; // empty = no chip
  const _ProfileHeader({required this.u, required this.isMe, required this.status});

  @override
  Widget build(BuildContext context) => careerFx(u, _inner(context), radius: 28);

  Widget _inner(BuildContext context) {
    final rank = careerRank(u); // 1–5 or null
    return ProfileBanner(
      username: u.username,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      shadow: [
        BoxShadow(color: C.pink.withAlpha(60), blurRadius: 20, offset: const Offset(0, 10))
      ],
      child: Column(children: [
        if (isMe)
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen())),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.edit_rounded, size: 15, color: C.pinkDark),
                  const SizedBox(width: 5),
                  Text('EDIT PROFILE', style: ts(11.5, w: FontWeight.w900, c: C.pinkDark)),
                ]),
              ),
            ),
          ),
        if (isMe) const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Avatar(u, size: 122),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                NameWithTick(u, ts(28, w: FontWeight.w900, c: Colors.white)),
                if (rank != null) CareerTag(rank, kRankTiers[rank - 1].name), // the ONLY rank tag
              ]),
              const SizedBox(height: 2),
              Text('@${u.username}', style: ts(16, c: Colors.white, w: FontWeight.w600)),
              const SizedBox(height: 6),
              userIdPill(u),
              if (status.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFFFFE3F2),
                      Color(0xFFD3F4FF)
                    ]),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(status, style: ts(13, w: FontWeight.w800)),
                ),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: Colors.white.withAlpha(238), borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            Expanded(child: StatBox(Icons.favorite, formatK(u.wishes), 'Wishes', onTap: isMe ? () => store.tab.value = 3 : null)),
            Expanded(child: StatBox(Icons.people_alt_rounded, formatK(u.friends.length), 'Friends', color: C.cyanDark, onTap: isMe ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FriendsScreen())) : null)),
            Expanded(child: StatBox(Icons.local_fire_department, '${u.streak}', 'Streak')),
          ]),
        ),
      ]),
    );
  }
}

/// The Wishlist of a friend, on a page of its own (opened from the small icon in About).
class _WishlistPage extends StatelessWidget {
  final AppUser u;
  const _WishlistPage(this.u);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text("${u.name}'s Wishlist")),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          WishlistCard(u)
        ]),
      );
}

/// "About": two airy columns, then the Bio across the full width. On OTHER
/// people's profiles three small icons (top-right) open: their local time, their QR code
/// (not for accounts under 18) and their Wishlist (friends only).
/// Accounts under 18 show no Marital Status and no Place.
class _AboutCard extends StatelessWidget {
  final AppUser u;
  final bool isMe, showWishlist;
  const _AboutCard({required this.u, required this.isMe, this.showWishlist = false});

  Widget _item(IconData i, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, size: 20, color: C.cyanDark),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k, style: ts(11, c: C.sub, w: FontWeight.w600)),
              const SizedBox(height: 1),
              Text(v.isEmpty ? '—' : v, style: ts(14, w: FontWeight.w800)),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => careerFx(u, _inner(context), radius: 22);

  Widget _inner(BuildContext context) {
    final minor = isMinorUser(u);
    final String? birthday = isMe ? '${u.dob.day} ${monthNames[u.dob.month - 1]} ${u.dob.year}' : (store.birthdayVisible(u) ? birthdayText(u) : null);
    final country = u.nationality.isEmpty ? '' : '${flagFor(u.nationality)} ${u.nationality}';
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      gradient: softGradient(u.aboutTheme),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('About', style: ts(20, w: FontWeight.w800)),
          const Spacer(),
          if (!isMe)
            Row(mainAxisSize: MainAxisSize.min, children: [
              _MiniIcon(Icons.access_time_rounded, "See ${u.name}'s local time", () => showCountryClock(context, u)),
              if (!minor) ...[
                const SizedBox(width: 8),
                _MiniIcon(Icons.qr_code_2_rounded, 'QR code', () => showUserQr(context, u)),
              ],
              if (showWishlist) ...[
                const SizedBox(width: 8),
                _MiniIcon(Icons.card_giftcard_rounded, 'Wishlist', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _WishlistPage(u)))),
              ],
            ]),
        ]),
        const SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(children: [
              if (birthday != null) _item(Icons.cake_outlined, 'Birthday', birthday),
              _item(Icons.public, 'Country', country),
              _item(Icons.wc, 'Gender', u.gender),
              if (!minor) _item(Icons.favorite_border, 'Marital Status', u.maritalStatus),
            ]),
          ),
          const SizedBox(width: 22),
          Expanded(
            child: Column(children: [
              _item(Icons.event_available_outlined, 'User Since', '${u.createdAt.day} ${monthNames[u.createdAt.month - 1]} ${u.createdAt.year}'),
              if (!minor) _item(Icons.place_outlined, 'Place', u.place),
              _item(Icons.translate, 'Languages', u.languages.join(', ')),
              _item(Icons.interests_outlined, 'Hobbies', u.hobbies.join(', ')),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(150),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.sub.withAlpha(90)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Bio', style: ts(13, w: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(u.bio.isEmpty ? '—' : u.bio, style: ts(13.5)),
          ]),
        ),
      ]),
    );
  }
}

class _SocialCard extends StatelessWidget {
  final AppUser u;
  final bool isMe;
  const _SocialCard({required this.u, required this.isMe});
  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Connected Social Links', style: ts(18, w: FontWeight.w800)),
          const SizedBox(height: 10),
          SocialLinksRow(u, showHintWhenEmpty: isMe),
        ]),
      );
}

/// Shown on the admin's profile when the admin has not added own links:
/// the app's official links (website and social media).
class _OfficialLinksCard extends StatelessWidget {
  const _OfficialLinksCard();
  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Connected Social Links', style: ts(18, w: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(spacing: 14, runSpacing: 12, children: [
            for (final s in kSocials)
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => openLink(context, s.$2),
                child: SizedBox(
                  width: 64,
                  child: Column(children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: s.$4.withAlpha(120), width: 1.6),
                        boxShadow: [
                          BoxShadow(color: s.$4.withAlpha(45), blurRadius: 10, offset: const Offset(0, 4))
                        ],
                      ),
                      child: Center(child: FaIcon(s.$3, color: s.$4, size: 24)),
                    ),
                    const SizedBox(height: 4),
                    Text(s.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, w: FontWeight.w700, c: C.sub)),
                  ]),
                ),
              ),
          ]),
        ]),
      );
}

// ---------------------------------------------------------------------------
// OUR profile (bottom-nav tab)
// ---------------------------------------------------------------------------
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    // look again every 30 seconds, so the birthday effects switch off by themselves
    _t = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Live((ctx) {
        if (store.user == null) return const SizedBox.shrink();
        final me = store.me;
        final bday = store.isBirthdayToday(me); // by MY country's date — balloons, confetti and the cake
        return BirthdayFx(
          active: bday,
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PageHeader(
                title: 'Profile',
                icon: Icons.person_rounded,
                // my QR code (accounts under 18 see a lock)
                trailing: _MiniIcon(store.iAmMinor ? Icons.lock_outline_rounded : Icons.qr_code_2_rounded, 'My QR code', () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const QrFriendsScreen()))),
              ),
            ),
            _ProfileHeader(u: me, isMe: true, status: bday ? 'Happy Birthday! 🎉' : ''),
            const SizedBox(height: 12),
            if (bday) ...[
              BirthdayCakeCard(me),
              const SizedBox(height: 12)
            ],
            _AboutCard(u: me, isMe: true),
            const SizedBox(height: 12),
            ShowcaseCard(me), // your own Showcase (you always see everything)
            const SizedBox(height: 12),
            _SocialCard(u: me, isMe: true),
          ]),
        );
      });
}

Future<void> confirmLogout(BuildContext ctx) async {
  final ok = await confirmDialog(ctx, title: 'Logout?', message: 'You will need your email and password to log in again.', confirmLabel: 'Logout');
  if (ok && ctx.mounted) {
    Navigator.of(ctx).popUntil((r) => r.isFirst);
    await store.logout();
  }
}

// ---------------------------------------------------------------------------
// Report dialog (same look as the app's other boxes)
// ---------------------------------------------------------------------------
class _ReportDialog extends StatefulWidget {
  final AppUser u;
  final BuildContext parent; // the screen that opened it (for the thank-you message)
  const _ReportDialog({required this.u, required this.parent});
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  static const reasons = [
    'Spam',
    'Harassment or bullying',
    'Fake profile',
    'Inappropriate content',
    'Other'
  ];
  String reason = reasons.first;

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFFFF8A5B),
      Color(0xFFFF3B5C)
    ];
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFFFFFFF),
            Color(0xFFF1FAFF)
          ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(color: colors.first.withAlpha(70), blurRadius: 28, offset: const Offset(0, 10))
          ],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
              boxShadow: [
                BoxShadow(color: colors.first.withAlpha(90), blurRadius: 16)
              ],
            ),
            child: const Icon(Icons.flag_rounded, color: Colors.white, size: 36),
          ),
          const SizedBox(height: 14),
          Text('Report ${widget.u.name}', textAlign: TextAlign.center, style: ts(20, w: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Why are you reporting this person?', textAlign: TextAlign.center, style: ts(13, c: C.sub, w: FontWeight.w600)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            for (final r in reasons)
              GestureDetector(
                onTap: () => setState(() => reason = r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  decoration: BoxDecoration(
                    gradient: reason == r
                        ? const LinearGradient(colors: [
                            Color(0xFFFF3F9F),
                            Color(0xFFFF6BBA)
                          ])
                        : null,
                    color: reason == r ? null : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: reason == r ? Colors.transparent : C.cyan.withAlpha(120), width: 1.3),
                  ),
                  child: Text(r, style: ts(12.5, w: FontWeight.w800, c: reason == r ? Colors.white : C.ink)),
                ),
              ),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: SizedBox(
                height: 46,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: C.sub, side: BorderSide(color: C.sub.withAlpha(120), width: 1.5), shape: const StadiumBorder()),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Cancel', style: ts(14.5, w: FontWeight.w800, c: C.sub)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GradBtn('Submit Report', height: 46, fontSize: 14, gradient: const LinearGradient(colors: colors), onTap: () {
                store.reportUser(widget.u.username, reason);
                Navigator.of(context).pop();
                if (widget.parent.mounted) showDoneAlert(widget.parent, emoji: '🚩', title: 'Report sent', message: 'Thank you. The Support Team will look at your report.');
              }),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// OTHER users' profile
// ---------------------------------------------------------------------------
class UserProfileScreen extends StatefulWidget {
  final String username;
  const UserProfileScreen(this.username, {super.key});
  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    // look again every 30 seconds: THEIR birthday may just have started or ended
    _t = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => store.refreshUser(widget.username));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _report(BuildContext context, AppUser u) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withAlpha(110),
      builder: (d) => _ReportDialog(u: u, parent: context),
    );
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        if (store.user == null) return const SizedBox.shrink();
        final username = widget.username;
        // a disabled account is hidden from everybody (except the admin)
        if (username != store.me.username && store.isHidden(username)) {
          return Scaffold(appBar: AppBar(title: const Text('Profile')), body: const EmptyNote('This profile is not available.'));
        }
        final u = store.users[username];
        if (u == null) {
          if (store.isMissingUser(username)) {
            return Scaffold(appBar: AppBar(title: const Text('Profile')), body: const EmptyNote('User not found.'));
          }
          store.ensureUsers([
            username
          ]); // loads it, then this page rebuilds
          return Scaffold(appBar: AppBar(title: const Text('Profile')), body: const Center(child: CircularProgressIndicator()));
        }
        if (store.amBlockedBy(u)) {
          return Scaffold(appBar: AppBar(title: const Text('Profile')), body: const EmptyNote('This profile is not available.'));
        }
        final full = store.canSeeProfile(u);
        final isMe = u.username == store.me.username;
        final isAdminUser = u.authUid == kAdminUid;
        final hideAdmin = isAdminUser && u.adminHideSections && !isMe; // the admin may hide About, Showcase and Wishlist
        final isFriend = store.isFriend(u.username);
        final blocked = store.haveBlocked(u.username);
        // Their birthday — by THEIR country's date: balloons, confetti and a playable cake.
        final bday = store.birthdayVisible(u) && store.isBirthdayToday(u);
        final status = isMe
            ? ''
            : isFriend
                ? 'Friends ✓'
                : store.hasOutgoing(u.username)
                    ? 'Request sent'
                    : store.hasIncoming(u.username)
                        ? 'Wants to be your friend'
                        : 'Not friends';
        return Scaffold(
          appBar: AppBar(
            title: const Text('Profile'),
            actions: isMe
                ? null
                : [
                    // The bell: birthday reminder + automated birthday wish.
                    IconButton(
                      tooltip: 'Birthday reminder & automated wish',
                      icon: Icon(
                        (store.notifiesBirthday(u.username) || store.autoWishOn(u.username)) ? Icons.notifications_active : Icons.notifications_none,
                        color: (store.notifiesBirthday(u.username) || store.autoWishOn(u.username)) ? C.pink : C.cyanDark,
                      ),
                      onPressed: () => showReminderSheet(context, u),
                    ),
                    PopupMenuButton<String>(
                      icon: const StyledMoreIcon(),
                      onSelected: (v) async {
                        switch (v) {
                          case 'remove':
                            final ok = await confirmDialog(context, title: 'Remove ${u.name}?', message: 'You will no longer be friends and chat will be disabled.', confirmLabel: 'Remove', danger: true);
                            if (ok) store.removeFriend(u.username);
                            break;
                          case 'block':
                            final ok2 = await confirmDialog(context, title: 'Block ${u.name}?', message: 'They will be removed from your friends and can no longer see your profile or stories, or contact you, until you unblock them.', confirmLabel: 'Block', danger: true);
                            if (ok2) {
                              store.blockUser(u.username);
                              if (context.mounted) showDoneAlert(context, emoji: '🚫', title: 'User blocked', message: '${u.name} can no longer contact you.');
                            }
                            break;
                          case 'unblock':
                            store.unblockUser(u.username);
                            showDoneAlert(context, emoji: '✅', title: 'User unblocked', message: '${u.name} is unblocked.');
                            break;
                          case 'report':
                            _report(context, u);
                            break;
                        }
                      },
                      itemBuilder: (_) => [
                        if (isFriend) const PopupMenuItem(value: 'remove', child: ListTile(leading: Icon(Icons.person_remove_outlined), title: Text('Remove Friend'), contentPadding: EdgeInsets.zero)),
                        PopupMenuItem(
                          value: blocked ? 'unblock' : 'block',
                          child: ListTile(
                            leading: Icon(blocked ? Icons.lock_open : Icons.block, color: blocked ? null : Colors.red),
                            title: Text(blocked ? 'Unblock User' : 'Block User', style: TextStyle(color: blocked ? null : Colors.red)),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        const PopupMenuItem(value: 'report', child: ListTile(leading: Icon(Icons.flag_outlined, color: Colors.red), title: Text('Report User', style: TextStyle(color: Colors.red)), contentPadding: EdgeInsets.zero)),
                      ],
                    ),
                  ],
          ),
          body: BirthdayFx(
            active: bday,
            child: ListView(padding: const EdgeInsets.all(14), children: [
              _ProfileHeader(u: u, isMe: false, status: bday ? '🎂 Birthday today!' : status),
              const SizedBox(height: 12),
              if (bday) ...[
                BirthdayCakeCard(u),
                const SizedBox(height: 12)
              ],
              if (!isMe) FriendActions(u),
              if (blocked) ...[
                const SizedBox(height: 8),
                GlassCard(
                  child: Row(children: [
                    const Icon(Icons.block, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(child: Text('You have blocked ${u.name}. They cannot contact you.', style: ts(13, w: FontWeight.w700))),
                    TextButton(onPressed: () => store.unblockUser(u.username), child: const Text('Unblock')),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              if (!full)
                const GlassCard(child: EmptyNote('🔒 This profile is not public.'))
              else ...[
                if (!hideAdmin) _AboutCard(u: u, isMe: false, showWishlist: isFriend), // clock · QR · Wishlist icons
                // Social links are ALWAYS visible — the admin's hide switch never covers them.
                // (An admin without own links shows the app's official links.)
                if ((u.socialLinks.isNotEmpty && !isMinorUser(u)) || isAdminUser) ...[
                  const SizedBox(height: 12),
                  (isAdminUser && u.socialLinks.isEmpty) ? const _OfficialLinksCard() : _SocialCard(u: u, isMe: false),
                ],
                if (!hideAdmin) ...[
                  const SizedBox(height: 12),
                  ShowcaseCard(u), // public Showcase preview
                ],
              ],
            ]),
          ),
        );
      });
}
