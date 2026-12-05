import 'package:material_ui/material_ui.dart';
import '../actions.dart';
import '../minor.dart';
import '../models.dart';
import '../presence_service.dart';
import '../store.dart';
import '../theme.dart';
import '../time_text.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'branding.dart';
import 'chat.dart';
import 'friendversary.dart';
import 'minor_notice.dart';
import 'profile.dart';
import 'stories.dart';

// ChatScreen and RoomChatScreen live in chat.dart; exporting them here keeps
// every `import 'social.dart'` working.
export 'chat.dart';

String _preview(ChatEntry e) {
  final me = store.me.username;
  if (e.msg != null) {
    final m = e.msg!;
    if (m.kind == 'game') return '🎮 Game invitation';
    if (m.kind == 'story') return '📸 Story mention';
    if (m.kind == 'reaction') return '${m.text.split(' ').first} Story reaction';
    return m.from == me ? 'You: ${m.text}' : m.text;
  }
  if (e.wish != null) {
    final w = e.wish!;
    final kind = w.isCustom ? '💌 Custom Wish' : '🎂 Birthday Wish';
    return w.from == me ? 'You sent a $kind' : 'You received a $kind';
  }
  final g = e.gift!;
  return g.from == me ? 'You sent ${g.gift.emoji} ${g.gift.name}' : 'You received ${g.gift.emoji} ${g.gift.name}';
}

// ---------------------------------------------------------------------------
// MESSAGES tab
// ---------------------------------------------------------------------------
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  int tab = 0;

  void _tabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    store.tab.addListener(_tabChanged); // the online dots are only listened to while this tab is visible
  }

  @override
  void dispose() {
    store.tab.removeListener(_tabChanged);
    presence.release(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Live((c) {
      if (store.tab.value == 1) {
        presence.use(this, store.me.friends);
      } else {
        presence.release(this);
      }
      final withHistory = store.chatPartners.where((u) => store.chatEntries(u.username).isNotEmpty).toList()..sort((a, b) => store.chatEntries(b.username).last.time.compareTo(store.chatEntries(a.username).last.time));
      final noHistory = store.friends.where((u) => store.chatEntries(u.username).isEmpty).toList();
      final rooms = store.rooms.where((r) => r.members.contains(store.me.username)).toList();
      final unread = store.unreadMessages;
      final minor = store.iAmMinor;

      return ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
        PageHeader(
          title: 'Messages',
          icon: Icons.chat_bubble_rounded,
          subtitle: unread > 0 ? '$unread unread message${unread == 1 ? '' : 's'}' : 'Chats and Wish Rooms',
          trailing: unread > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(gradient: C.pinkGrad, borderRadius: BorderRadius.circular(14)),
                  child: Text('$unread', style: ts(13, w: FontWeight.w900, c: Colors.white)),
                )
              : null,
        ),
        const SizedBox(height: 14),
        // Stories sit on top of the Messages tab.
        const StoriesBar(),
        const SizedBox(height: 14),
        PillTabs<int>(
          items: [
            (
              0,
              withHistory.isEmpty ? 'CHATS' : 'CHATS (${withHistory.length})',
              Icons.chat_bubble_rounded
            ),
            (
              1,
              rooms.isEmpty ? 'ROOMS' : 'ROOMS (${rooms.length})',
              Icons.groups_rounded
            ),
          ],
          value: tab,
          onChanged: (v) => setState(() => tab = v),
        ),
        const SizedBox(height: 14),
        if (tab == 0) ...[
          if (minor) const MinorLockedNote(title: 'Text chat is locked', message: kMinorChatMessage),
          if (withHistory.isEmpty && noHistory.isEmpty) const EmptyNote('No chats yet. Find people in Search and start a conversation!'),
          for (final u in withHistory) _chatRow(context, u),
          if (noHistory.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 0, 10),
              child: Text(minor ? 'Your friends' : 'Start a new chat', style: ts(14, w: FontWeight.w800, c: C.sub)),
            ),
            for (final u in noHistory) _chatRow(context, u),
          ],
        ] else ...[
          if (minor)
            const MinorLockedNote(title: 'Wish Rooms are locked', message: kMinorRoomMessage)
          else ...[
            if (rooms.isEmpty) const EmptyNote('You have not joined any Wish Rooms yet. Find or create one from Search.'),
            for (final r in rooms) _roomRow(context, r),
          ],
        ],
      ]);
    });
  }

  Widget _chatRow(BuildContext context, AppUser u) {
    final entries = store.chatEntries(u.username);
    final last = entries.isEmpty ? null : entries.last;
    final unread = store.unreadFrom(u.username);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => push(context, ChatScreen(u.username)),
      gradient: unread > 0
          ? const LinearGradient(colors: [
              Color(0xFFFFE0F1),
              Color(0xFFD9F6FF)
            ])
          : null,
      child: Row(children: [
        Stack(children: [
          Avatar(u, size: 52),
          if (u.showOnline)
            Positioned(
              right: 1,
              bottom: 1,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(color: u.online ? C.green : Colors.grey, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
              ),
            ),
        ]),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NameWithTick(u, ts(16, w: FontWeight.w800)),
            Text(
              last == null ? (store.canChat(u) ? 'Say hi 👋' : 'Wishes and Gifts appear here') : _preview(last),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(13, c: unread > 0 ? C.ink : C.sub, w: unread > 0 ? FontWeight.w700 : FontWeight.w500),
            ),
          ]),
        ),
        if (last != null) Text(timeAgo(last.time), style: ts(11, c: C.sub)),
        if (unread > 0) ...[
          const SizedBox(width: 6),
          CircleAvatar(radius: 10, backgroundColor: C.pink, child: Text('$unread', style: ts(11, c: Colors.white, w: FontWeight.w800))),
        ],
      ]),
    );
  }

  Widget _roomRow(BuildContext context, Room r) {
    final thread = store.roomThread(r.id);
    final last = thread.isEmpty ? null : thread.last;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => push(context, RoomChatScreen(r.id)),
      child: Row(children: [
        CircleAvatar(radius: 26, backgroundColor: Color(r.color), child: Text(r.emoji, style: const TextStyle(fontSize: 22))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.name, style: ts(16, w: FontWeight.w800)),
            Text(
              last == null ? '${r.members.length} members' : '${store.users[last.from]?.name ?? last.from}: ${last.text}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(13, c: C.sub),
            ),
          ]),
        ),
        if (last != null) Text(timeAgo(last.time), style: ts(11, c: C.sub)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// FRIENDS (side drawer): two tabs — FRIENDS and FRIEND REQUESTS (with a count)
// ---------------------------------------------------------------------------
class FriendsScreen extends StatefulWidget {
  final int initialTab; // 0 = friends, 1 = requests
  const FriendsScreen({super.key, this.initialTab = 0});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  late int tab = widget.initialTab;

  @override
  void dispose() {
    presence.release(this);
    super.dispose();
  }

  Widget _tabBtn(int i, String label, {int dot = 0}) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => tab = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(gradient: tab == i ? C.pinkGrad : null, borderRadius: BorderRadius.circular(22)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(label, style: ts(13, w: FontWeight.w800, c: tab == i ? Colors.white : C.sub)),
              if (dot > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: tab == i ? Colors.white : C.pink, borderRadius: BorderRadius.circular(9)),
                  child: Text('$dot', style: ts(10.5, w: FontWeight.w900, c: tab == i ? C.pinkDark : Colors.white)),
                ),
              ],
            ]),
          ),
        ),
      );

  Widget _friendList(BuildContext context) {
    final l = store.friends;
    if (l.isEmpty) return const EmptyNote('No friends yet. Use Search to find people!');
    return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
      const FriendversaryBanner(), // Friendversary cards, on top of the list
      for (final u in l)
        GlassCard(
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => push(context, UserProfileScreen(u.username)),
          child: Column(children: [
            Row(children: [
              Stack(children: [
                Avatar(u, size: 54),
                if (u.showOnline)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(color: u.online ? C.green : Colors.grey, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                    ),
                  ),
              ]),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NameWithTick(u, ts(17, w: FontWeight.w800)),
                  Text('@${u.username}${u.showOnline ? (u.online ? ' · Online' : ' · Offline') : ''}', style: ts(12, c: C.sub)),
                  Text(daysUntil(u.dob) == 0 ? '🎂 Birthday today!' : '🎁 Birthday: ${countdownText(daysUntil(u.dob))}', style: ts(12, w: FontWeight.w700, c: daysUntil(u.dob) == 0 ? C.pinkDark : C.cyanDark)),
                ]),
              ),
              WishPill(u.wishes),
              PopupMenuButton<String>(
                icon: const StyledMoreIcon(),
                onSelected: (v) async {
                  if (v == 'remove') {
                    final ok = await confirmDialog(context, title: 'Remove ${u.name}?', message: 'You will no longer be friends.', confirmLabel: 'Remove', danger: true);
                    if (ok) store.removeFriend(u.username);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'remove', child: Text('Remove Friend'))
                ],
              ),
            ]),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                if (store.canBirthdayWish(u)) GradBtn('Birthday Wish', icon: Icons.cake_rounded, height: 38, fontSize: 13, onTap: () => openWish(context, u)),
                GradBtn('Custom Wish', icon: Icons.edit_note_rounded, gradient: C.cyanGrad, height: 38, fontSize: 13, onTap: () => openCustomWish(context, u)),
                GradBtn('Gift', icon: Icons.card_giftcard, height: 38, fontSize: 13, onTap: () => openGift(context, u)),
                // free-text chat only between two people aged 18 or older
                if (store.canChat(u))
                  Stack(clipBehavior: Clip.none, children: [
                    GradBtn('Message', icon: Icons.chat_bubble, gradient: C.cyanGrad, height: 38, fontSize: 13, onTap: () => push(context, ChatScreen(u.username))),
                    if (store.unreadFrom(u.username) > 0)
                      Positioned(
                        right: -4,
                        top: -6,
                        child: CircleAvatar(radius: 10, backgroundColor: C.pink, child: Text('${store.unreadFrom(u.username)}', style: ts(11, c: Colors.white, w: FontWeight.w800))),
                      ),
                  ]),
              ]),
            ),
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Friends', Icons.groups_rounded), actions: [
          IconButton(tooltip: 'Add friends', icon: const Icon(Icons.person_add_alt_1, color: C.pink), onPressed: () => goTab(context, 2)),
        ]),
        body: Live((c) {
          presence.use(this, store.me.friends); // online dots while this screen is open
          final reqs = store.incoming.length;
          return Column(children: [
            Container(
              margin: const EdgeInsets.fromLTRB(14, 8, 14, 6),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(235),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(color: C.cyan.withAlpha(45), blurRadius: 14, offset: const Offset(0, 5))
                ],
              ),
              child: Row(children: [
                _tabBtn(0, 'FRIENDS'),
                _tabBtn(1, 'FRIEND REQUESTS', dot: reqs),
              ]),
            ),
            Expanded(child: tab == 0 ? _friendList(context) : const RequestsBody()),
          ]);
        }),
      );
}

/// The received and sent friend requests (a tab of the Friends screen).
class RequestsBody extends StatelessWidget {
  const RequestsBody({super.key});
  @override
  Widget build(BuildContext context) => Live((c) {
        final inc = store.incoming, out = store.outgoing;
        return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
          Text('Received', style: ts(18, w: FontWeight.w800)),
          const SizedBox(height: 8),
          if (inc.isEmpty) const EmptyNote('No pending requests.'),
          for (final u in inc)
            GlassCard(
              margin: const EdgeInsets.only(bottom: 10),
              child: Column(children: [
                Row(children: [
                  Avatar(u, size: 50),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${u.name}\n@${u.username}', style: ts(15, w: FontWeight.w700))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: GradBtn('Accept', icon: Icons.check, height: 38, fontSize: 13, onTap: () {
                      store.acceptRequest(u.username);
                      toast(context, 'You and ${u.name} are now friends 🎉');
                    }),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GradBtn('Reject',
                        icon: Icons.close,
                        height: 38,
                        fontSize: 13,
                        gradient: const LinearGradient(colors: [
                          Color(0xFF9AA5C4),
                          Color(0xFFB8C0D8)
                        ]),
                        onTap: () => store.rejectRequest(u.username)),
                  ),
                ]),
              ]),
            ),
          const SizedBox(height: 10),
          Text('Sent', style: ts(18, w: FontWeight.w800)),
          const SizedBox(height: 8),
          if (out.isEmpty) const EmptyNote('No requests sent.'),
          for (final u in out)
            GlassCard(
              margin: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                Avatar(u, size: 46),
                const SizedBox(width: 10),
                Expanded(child: Text('${u.name}\n@${u.username}', style: ts(14, w: FontWeight.w700))),
                TextButton(onPressed: () => store.cancelRequest(u.username), child: const Text('Cancel')),
              ]),
            ),
        ]);
      });
}

/// Friend requests as a page of its own (opened from older links).
class RequestsScreen extends StatelessWidget {
  const RequestsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Friend Requests')),
        body: const RequestsBody(),
      );
}

/// A highlighted, joyful card in the chat for a Birthday Wish, a Custom
/// Wish or a Gift. Cards sit on the side of whoever sent them (yours on the
/// right, theirs on the left). The time shows the DATE as well.
class ChatEventCard extends StatelessWidget {
  final ChatEntry e;
  const ChatEventCard(this.e, {super.key});

  Widget _card({
    required List<Color> colors,
    required Color glow,
    required Color titleColor,
    required String decoration,
    required String title,
    required Widget body,
    required DateTime time,
  }) =>
      Align(
        alignment: ((e.gift?.from ?? e.wish?.from) == store.me.username) ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(color: glow.withAlpha(90), blurRadius: 18, offset: const Offset(0, 6))
            ],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(decoration, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 6),
            Text(title, textAlign: TextAlign.center, style: ts(15, w: FontWeight.w900, c: titleColor)),
            const SizedBox(height: 8),
            body,
            const SizedBox(height: 6),
            Text(dateTimeText(time), style: ts(10, c: titleColor.withAlpha(170), w: FontWeight.w700)),
          ]),
        ),
      );

  Widget _bubble(String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white.withAlpha(190), borderRadius: BorderRadius.circular(18)),
        child: Text(text, textAlign: TextAlign.center, style: ts(15, w: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    final me = store.me.username;
    if (e.gift != null) {
      final g = e.gift!;
      final mine = g.from == me;
      final other = store.users[mine ? g.to : g.from]?.name ?? (mine ? g.to : g.from);
      return _card(
        colors: const [
          Color(0xFFFFE9A8),
          Color(0xFFFFC2DE),
          Color(0xFFFFB5A7)
        ],
        glow: const Color(0xFFFF8A00),
        titleColor: const Color(0xFF8A3B12),
        decoration: '🎉 ✨ 🎁 ✨ 🎉',
        title: mine ? 'You sent a gift to $other' : '$other sent you a gift!',
        time: g.time,
        body: Column(children: [
          Text(g.gift.emoji, style: const TextStyle(fontSize: 52)),
          Text(g.gift.name, style: ts(18, w: FontWeight.w900, c: const Color(0xFF8A3B12))),
          const SizedBox(height: 4),
          Text(mine ? 'Delivered with love 💖' : 'Enjoy your surprise! 💖', style: ts(13, w: FontWeight.w700, c: const Color(0xFF8A3B12))),
        ]),
      );
    }
    final w = e.wish!;
    final mine = w.from == me;
    final other = store.users[mine ? w.to : w.from]?.name ?? (mine ? w.to : w.from);
    if (w.isCustom) {
      return _card(
        colors: const [
          Color(0xFFC9F1FF),
          Color(0xFFE2D4FF),
          Color(0xFFFFD6EC)
        ],
        glow: const Color(0xFF7C5CFF),
        titleColor: const Color(0xFF3B2A86),
        decoration: '✨ 💌 ✨',
        title: mine ? 'You sent $other a Custom Wish' : '$other sent you a Custom Wish!',
        time: w.time,
        body: _bubble(w.message),
      );
    }
    return _card(
      colors: const [
        Color(0xFFFFE29A),
        Color(0xFFFFB3D9),
        Color(0xFFD9B3FF)
      ],
      glow: const Color(0xFFFF3F9F),
      titleColor: const Color(0xFF7A1F5C),
      decoration: '🎉 🎂 🎈 🎂 🎉',
      title: mine ? 'You sent $other a Birthday Wish' : '$other sent you a Birthday Wish!',
      time: w.time,
      body: Column(children: [
        _bubble(w.message),
        if (w.auto)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('This wish is automated.', style: ts(10, c: const Color(0xFF7A1F5C), w: FontWeight.w600)),
          ),
      ]),
    );
  }
}
