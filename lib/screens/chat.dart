import 'package:material_ui/material_ui.dart';
import '../actions.dart';
import '../chat_fx.dart';
import '../clock.dart';
import '../features.dart';
import '../hidden_items.dart';
import '../minor.dart';
import '../models.dart';
import '../presence_service.dart';
import '../select_kit.dart';
import '../shop_service.dart';
import '../store.dart';
import '../theme.dart';
import '../time_text.dart';
import '../widgets.dart';
import 'games.dart';
import 'minor_notice.dart';
import 'profile.dart';
import 'report_content.dart';
import 'social.dart';
import 'stories.dart';

/// Asks how to delete. Returns 'me', 'everyone' or null (cancelled).
/// "Delete for everyone" always needs a second confirmation.
Future<String?> askDeleteChoice(BuildContext context, {required int count, required bool canEveryone, required String everyoneHint}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Delete $count item${count == 1 ? '' : 's'}?', style: ts(20, w: FontWeight.w900)),
          const SizedBox(height: 10),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(backgroundColor: Color(0x1A1AAEF5), child: Icon(Icons.visibility_off_outlined, color: C.cyanDark)),
            title: Text('Delete for me', style: ts(15, w: FontWeight.w800)),
            subtitle: Text('Removes it only from your chat. Everyone else can still see it.', style: ts(12, c: C.sub)),
            onTap: () => Navigator.pop(sheet, 'me'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            enabled: canEveryone,
            leading: CircleAvatar(backgroundColor: Colors.red.withAlpha(canEveryone ? 28 : 12), child: Icon(Icons.delete_forever_outlined, color: canEveryone ? Colors.red : C.sub)),
            title: Text('Delete for everyone', style: ts(15, w: FontWeight.w800, c: canEveryone ? Colors.red : C.sub)),
            subtitle: Text(canEveryone ? 'Removes it for everyone in this chat. This cannot be undone.' : everyoneHint, style: ts(12, c: C.sub)),
            onTap: canEveryone ? () => Navigator.pop(sheet, 'everyone') : null,
          ),
          Center(child: TextButton(onPressed: () => Navigator.pop(sheet), child: const Text('Cancel'))),
        ]),
      ),
    ),
  );
  if (choice == 'everyone' && context.mounted) {
    final ok = await confirmDialog(context, title: 'Delete for everyone?', message: 'This removes $count item${count == 1 ? '' : 's'} for everyone in this chat. It cannot be undone.', confirmLabel: 'Delete for everyone', danger: true);
    return ok ? 'everyone' : null;
  }
  return choice;
}

/// Wraps a chat line so a long-press selects it and, while selecting, a tap
/// toggles it.
class _Sel extends StatelessWidget {
  final bool selecting, selected;
  final VoidCallback onToggle;
  final Widget child;
  const _Sel({required this.selecting, required this.selected, required this.onToggle, required this.child});
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPress: onToggle,
        onTap: selecting ? onToggle : null,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? C.cyan.withAlpha(45) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Stack(children: [
            IgnorePointer(ignoring: selecting, child: child),
            if (selected) const Positioned(right: 4, top: 4, child: Icon(Icons.check_circle, color: C.pink, size: 20)),
          ]),
        ),
      );
}

/// A message bubble: the text, and below it the DATE and TIME (in-app country time).
/// My own bubbles use the colour bought in the Shop. A flag next to a received message reports it.
Widget _textBubble(BuildContext context, {required bool mine, required String text, required DateTime time, String? header, bool tick = false, VoidCallback? onReport, AppUser? sender}) {
  final skin = bubbleGradientOf(sender, mine); // the SENDER's bubble colour (everybody sees it)
  final on = skin != null;
  final fresh = clock.now.difference(time).inSeconds.abs() < 20;
  final bubble = Container(
    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
    margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
    decoration: BoxDecoration(gradient: skin, color: on ? null : Colors.white, borderRadius: BorderRadius.circular(18)),
    child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
      if (header != null) Text(header, style: ts(11, w: FontWeight.w800, c: on ? Colors.white : C.cyanDark)),
      Text(text, style: ts(15, c: on ? Colors.white : C.ink)),
      const SizedBox(height: 2),
      Text('${dateTimeText(time)}${tick ? ' ✓' : ''}', style: ts(10, c: on ? Colors.white70 : C.sub)),
    ]),
  );
  final fx = sender?.chatFx ?? '';
  final shown = fx.isEmpty ? bubble : ChatFxWrap(fx: fx, mine: mine, fresh: fresh, child: bubble);
  return Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      shown,
      if (onReport != null) InkWell(onTap: onReport, borderRadius: BorderRadius.circular(14), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.flag_outlined, size: 17, color: C.sub))),
    ]),
  );
}

/// The thin message box used in chats and rooms.
Widget _msgField(TextEditingController ctrl, String hint, VoidCallback onSend) => TextField(
      controller: ctrl,
      maxLength: 1000,
      minLines: 1,
      maxLines: 4,
      textInputAction: TextInputAction.send,
      style: ts(14.5),
      onSubmitted: (_) => onSend(),
      decoration: InputDecoration(hintText: hint, counterText: '', isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9)),
    );

// ---------------------------------------------------------------------------
// Direct chat
// ---------------------------------------------------------------------------
class ChatScreen extends StatefulWidget {
  final String username;
  const ChatScreen(this.username, {super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ctrl = TextEditingController();
  bool emoji = false;
  final Set<String> sel = {};
  bool get selecting => sel.isNotEmpty;

  @override
  void initState() {
    super.initState();
    presence.use(this, [
      widget.username
    ]); // this friend's online / offline, only while the chat is open
    WidgetsBinding.instance.addPostFrameCallback((_) => store.markRead(widget.username));
  }

  @override
  void dispose() {
    presence.release(this);
    ctrl.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = ctrl.text;
    ctrl.clear();
    final e = await store.sendMessage(widget.username, text);
    if (!mounted) return;
    if (e != null) {
      ctrl.text = text;
      toast(context, e);
    }
  }

  void _toggleKey(String key) {
    if (key == 'm:') return; // a message that has no id yet cannot be selected
    setState(() => sel.contains(key) ? sel.remove(key) : sel.add(key));
  }

  /// Every kind of line in the chat can be selected: messages, game
  /// invitations, story cards, Wish cards and Gift cards.
  Future<void> _deleteSelected(List<ChatEntry> all) async {
    final chosen = all.where((e) => sel.contains(entryKey(e))).toList();
    if (chosen.isEmpty) return;
    final msgs = [
      for (final e in chosen)
        if (e.msg != null) e.msg!
    ];
    final cards = [
      for (final e in chosen)
        if (e.msg == null) entryKey(e)
    ];
    final canEveryone = cards.isEmpty && msgs.isNotEmpty && features.canDeleteForEveryone(msgs);
    final choice = await askDeleteChoice(context, count: chosen.length, canEveryone: canEveryone, everyoneHint: cards.isNotEmpty ? 'Wish and Gift cards can only be removed for you.' : 'Only your own messages from the last 48 hours can be deleted for everyone.');
    if (choice == null || !mounted) return;
    String? err;
    if (choice == 'everyone') {
      err = await features.deleteForEveryone(msgs);
    } else {
      if (msgs.isNotEmpty) err = await features.deleteForMe(msgs);
      await hiddenItems.hide(cards);
    }
    if (!mounted) return;
    setState(sel.clear);
    toast(context, err ?? (choice == 'everyone' ? 'Deleted for everyone.' : 'Deleted for you.'));
  }

  /// A mention or a reaction that points at a story.
  Widget _storyBubble(BuildContext context, ChatMessage m, bool mine) {
    final s = features.storyById(m.refId);
    final reaction = m.kind == 'reaction';
    final emoji = reaction && m.text.isNotEmpty ? m.text.split(' ').first : '📸';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFFFDDF0),
            Color(0xFFD3F4FF)
          ], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(emoji, style: TextStyle(fontSize: reaction ? 38 : 24)),
          const SizedBox(height: 4),
          Text(
            reaction ? (mine ? 'You reacted to their story' : m.text) : (mine ? 'You mentioned them in your story' : m.text),
            textAlign: TextAlign.center,
            style: ts(14, w: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (s != null) GradBtn('VIEW STORY', icon: Icons.play_circle_fill_rounded, height: 38, fontSize: 13, onTap: () => push(context, StoryViewerScreen(author: s.author, startId: s.id))) else Text('This story is no longer available.', style: ts(12, c: C.sub, w: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(dateTimeText(m.time), style: ts(10, c: C.sub)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        final u = store.users[widget.username];
        if (u == null) {
          // the friend's profile may simply not be loaded yet
          if (store.isMissingUser(widget.username)) {
            return Scaffold(appBar: AppBar(title: const Text('Chat')), body: const EmptyNote('User not found.'));
          }
          store.ensureUsers([
            widget.username
          ]);
          return Scaffold(appBar: AppBar(title: const Text('Chat')), body: const Center(child: CircularProgressIndicator()));
        }
        // messages that arrive while this chat is open are read straight away
        if (store.unreadFrom(u.username) > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) store.markRead(widget.username);
          });
        }
        final entries = store.chatEntries(u.username).reversed.toList();
        final allKeys = [
          for (final e in entries) entryKey(e)
        ].where((k) => k != 'm:').toList();
        final me = store.me.username;
        final canType = store.canChat(u); // free text: friends, both 18 or older
        final minorLock = store.canMessage(u) && !canType; // friends, but one of them is under 18
        final emojis = [
          ...kChatEmojis,
          ...shop.ownedEmojis
        ]; // + the packs bought in the Shop
        return PopScope(
          canPop: !selecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(sel.clear);
          },
          child: Scaffold(
            appBar: selecting
                ? selectionAppBar(
                    count: sel.length,
                    total: allKeys.length,
                    onClose: () => setState(sel.clear),
                    onSelectAll: () => setState(() => sel.length == allKeys.length ? sel.clear() : sel.addAll(allKeys)),
                    onDelete: () => _deleteSelected(entries),
                  )
                : AppBar(
                    titleSpacing: 0,
                    title: GestureDetector(
                      onTap: () => push(context, UserProfileScreen(u.username)),
                      child: Row(children: [
                        Avatar(u, size: 38),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            NameWithTick(u, ts(17, w: FontWeight.w800)),
                            if (u.showOnline) Text(u.online ? 'Online' : 'Offline', style: ts(12, c: u.online ? C.green : C.sub)),
                          ]),
                        ),
                      ]),
                    ),
                    actions: [
                      if (store.canBirthdayWish(u)) IconButton(tooltip: 'Birthday Wish', icon: const Icon(Icons.cake_rounded, color: C.pink), onPressed: () => openWish(context, u)),
                      IconButton(tooltip: 'Custom Wish', icon: const Icon(Icons.edit_note_rounded, color: C.pink), onPressed: () => openCustomWish(context, u)),
                      IconButton(tooltip: 'Gift', icon: const Icon(Icons.card_giftcard, color: C.cyanDark), onPressed: () => openGift(context, u)),
                    ],
                  ),
            body: DecoratedBox(
              decoration: BoxDecoration(gradient: shop.chatBgGradient),
              child: Column(children: [
                if (entries.isEmpty && !minorLock) const SafetyNotice(),
                if (minorLock) const Padding(padding: EdgeInsets.fromLTRB(10, 10, 10, 0), child: MinorLockedNote(title: 'Chat is locked', message: kMinorChatMessage)),
                Expanded(
                  child: entries.isEmpty
                      ? EmptyNote(minorLock ? 'Wishes and Gifts you exchange appear here.' : 'Say hi 👋')
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.all(10),
                          itemCount: entries.length,
                          itemBuilder: (_, i) {
                            final en = entries[i];
                            final key = entryKey(en);
                            Widget child;
                            if (en.msg == null) {
                              child = ChatEventCard(en); // Wish / Gift card
                            } else {
                              final m = en.msg!;
                              final mine = m.from == me;
                              if (m.kind == 'game') {
                                child = GameInviteCard(m);
                              } else if (m.kind == 'story' || m.kind == 'reaction') {
                                child = _storyBubble(context, m, mine);
                              } else {
                                child = _textBubble(
                                  context,
                                  mine: mine,
                                  text: m.text,
                                  time: m.time,
                                  tick: mine,
                                  sender: mine ? store.me : u,
                                  onReport: mine ? null : () => reportContent(context, kind: 'message', against: m.from, refId: m.id, preview: m.text),
                                );
                              }
                            }
                            return _Sel(
                              selecting: selecting,
                              selected: sel.contains(key),
                              onToggle: () => _toggleKey(key),
                              child: child,
                            );
                          }),
                ),
                if (emoji && !selecting && canType)
                  Container(
                    color: Colors.white.withAlpha(220),
                    height: 56,
                    width: double.infinity,
                    child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 6), children: [
                      for (final e in emojis) InkWell(onTap: () => ctrl.text += e, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Center(child: Text(e, style: const TextStyle(fontSize: 26))))),
                    ]),
                  ),
                if (!selecting)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                      child: canType
                          ? Row(children: [
                              IconButton(visualDensity: VisualDensity.compact, icon: Icon(Icons.emoji_emotions_outlined, color: emoji ? C.pink : C.cyanDark), onPressed: () => setState(() => emoji = !emoji)),
                              Expanded(child: _msgField(ctrl, 'Message…', send)),
                              const SizedBox(width: 6),
                              IconButton.filled(visualDensity: VisualDensity.compact, style: IconButton.styleFrom(backgroundColor: C.pink), onPressed: send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
                            ])
                          : Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: C.sub.withAlpha(25), borderRadius: BorderRadius.circular(14)),
                              child: Text(minorLock ? kMinorChatMessage : (store.canContact(u) ? '${u.name} only accepts messages from friends.' : 'You cannot message this user.'), textAlign: TextAlign.center, style: ts(13, w: FontWeight.w700, c: C.sub)),
                            ),
                    ),
                  ),
              ]),
            ),
          ),
        );
      });
}

// ---------------------------------------------------------------------------
// Wish Room chat (not for accounts under 18)
// ---------------------------------------------------------------------------
class RoomChatScreen extends StatefulWidget {
  final String roomId;
  const RoomChatScreen(this.roomId, {super.key});
  @override
  State<RoomChatScreen> createState() => _RoomChatScreenState();
}

class _RoomChatScreenState extends State<RoomChatScreen> {
  final ctrl = TextEditingController();
  final Set<String> sel = {};
  bool get selecting => sel.isNotEmpty;

  @override
  void initState() {
    super.initState();
    store.watchRoom(widget.roomId); // room messages are only downloaded while the room is open
  }

  @override
  void dispose() {
    store.unwatchRoom(widget.roomId);
    ctrl.dispose();
    super.dispose();
  }

  void _toggle(RoomMessage m) {
    if (m.id.isEmpty) return;
    setState(() => sel.contains(m.id) ? sel.remove(m.id) : sel.add(m.id));
  }

  Future<void> _sendRoom(Room r) async {
    final e = await store.sendRoomMessage(r, ctrl.text);
    if (!mounted) return;
    if (e == null) {
      ctrl.clear();
    } else {
      toast(context, e);
    }
  }

  Future<void> _deleteSelected(Room r, List<RoomMessage> all) async {
    final chosen = all.where((m) => sel.contains(m.id)).toList();
    if (chosen.isEmpty) return;
    final choice = await askDeleteChoice(context, count: chosen.length, canEveryone: features.canDeleteRoomForEveryone(r, chosen), everyoneHint: 'You can delete your own messages for everyone — the Room Admin can delete any message.');
    if (choice == null || !mounted) return;
    final err = choice == 'everyone' ? await features.deleteRoomForEveryone(r, chosen) : await features.deleteRoomForMe(chosen);
    if (!mounted) return;
    setState(sel.clear);
    toast(context, err ?? (choice == 'everyone' ? 'Deleted for everyone.' : 'Deleted for you.'));
  }

  @override
  Widget build(BuildContext context) {
    return Live((c) {
      if (store.iAmMinor) {
        return Scaffold(appBar: AppBar(title: const Text('Room Chat')), body: const Padding(padding: EdgeInsets.all(14), child: MinorLockedNote(title: 'Wish Rooms are locked', message: kMinorRoomMessage)));
      }
      final matches = store.rooms.where((r) => r.id == widget.roomId);
      if (matches.isEmpty) {
        return Scaffold(appBar: AppBar(title: const Text('Room Chat')), body: const EmptyNote('This room no longer exists.'));
      }
      final r = matches.first;
      final me = store.me.username;
      final canSend = r.members.contains(me) && (!r.adminsOnly || r.admin == me);
      final thread = store.roomThread(r.id);
      final msgs = thread.reversed.toList();
      return PopScope(
        canPop: !selecting,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(sel.clear);
        },
        child: Scaffold(
          appBar: selecting
              ? selectionAppBar(
                  count: sel.length,
                  total: thread.where((m) => m.id.isNotEmpty).length,
                  onClose: () => setState(sel.clear),
                  onSelectAll: () {
                    final ids = thread.where((m) => m.id.isNotEmpty).map((m) => m.id).toList();
                    setState(() => sel.length == ids.length ? sel.clear() : sel.addAll(ids));
                  },
                  onDelete: () => _deleteSelected(r, thread),
                )
              : AppBar(
                  titleSpacing: 0,
                  title: Row(children: [
                    CircleAvatar(backgroundColor: Color(r.color), child: Text(r.emoji, style: const TextStyle(fontSize: 18))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.name, style: ts(16, w: FontWeight.w800)),
                        Text('Room #${r.roomNumber} · ${r.members.length} members', style: ts(11, c: C.sub)),
                      ]),
                    ),
                  ]),
                ),
          body: Column(children: [
            if (msgs.isEmpty) const SafetyNotice(),
            Expanded(
              child: msgs.isEmpty
                  ? const EmptyNote('No messages yet. Say hello to the room! 👋')
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(10),
                      itemCount: msgs.length,
                      itemBuilder: (_, i) {
                        final m = msgs[i];
                        final mine = m.from == me;
                        final sender = store.users[m.from];
                        return _Sel(
                          selecting: selecting,
                          selected: sel.contains(m.id),
                          onToggle: () => _toggle(m),
                          child: _textBubble(
                            context,
                            mine: mine,
                            text: m.text,
                            time: m.time,
                            header: mine ? null : '${sender?.name ?? m.from}${m.from == r.admin ? ' · Admin' : ''}',
                            sender: mine ? store.me : sender,
                            onReport: mine ? null : () => reportContent(context, kind: 'room', against: m.from, refId: m.id, preview: m.text),
                          ),
                        );
                      }),
            ),
            if (!selecting)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                  child: canSend
                      ? Row(children: [
                          Expanded(child: _msgField(ctrl, 'Message the room…', () => _sendRoom(r))),
                          const SizedBox(width: 6),
                          IconButton.filled(visualDensity: VisualDensity.compact, style: IconButton.styleFrom(backgroundColor: C.pink), onPressed: () => _sendRoom(r), icon: const Icon(Icons.send_rounded, color: Colors.white)),
                        ])
                      : Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: C.sub.withAlpha(25), borderRadius: BorderRadius.circular(14)),
                          child: Text('Only the Room Admin can send messages here.', textAlign: TextAlign.center, style: ts(13, w: FontWeight.w700, c: C.sub)),
                        ),
                ),
              ),
          ]),
        ),
      );
    });
  }
}
