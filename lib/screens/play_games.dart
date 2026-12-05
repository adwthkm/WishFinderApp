import 'package:material_ui/material_ui.dart';
import '../features.dart';
import '../hidden_items.dart';
import '../models.dart';
import '../presence_service.dart';
import '../select_kit.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';
import 'games.dart';

/// Number of game invitations waiting for an answer (drawer badge).
int pendingGameInvites() => features.games.where((g) => g.guest == store.me.username && g.status == 'invited' && !g.inviteExpired).length;

/// PLAY GAMES (side drawer): FRIENDS tab to invite people, INVITATIONS tab
/// for the invitations you received (they also show up in the chat).
class PlayGamesScreen extends StatefulWidget {
  const PlayGamesScreen({super.key});
  @override
  State<PlayGamesScreen> createState() => _PlayGamesScreenState();
}

class _PlayGamesScreenState extends State<PlayGamesScreen> {
  int tab = 0;
  final Set<String> sel = {}; // game ids picked for deleting
  bool get selecting => sel.isNotEmpty;

  @override
  void dispose() {
    presence.release(this);
    super.dispose();
  }

  /// Invitations you may delete (a game that is being played cannot be deleted).
  List<GameDoc> _deletable() {
    final me = store.me.username;
    return features.games.where((g) {
      if (hiddenItems.isHidden('gm:${g.id}')) return false;
      if (g.status == 'active') return false;
      if (g.status == 'invited') return !g.inviteExpired;
      return [
            'finished',
            'declined',
            'expired',
            'cancelled',
            'abandoned'
          ].contains(g.status) ||
          g.host == me ||
          g.guest == me;
    }).toList();
  }

  Widget _pick(GameDoc g, Widget child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPress: () => setState(() => sel.contains(g.id) ? sel.remove(g.id) : sel.add(g.id)),
        onTap: selecting ? () => setState(() => sel.contains(g.id) ? sel.remove(g.id) : sel.add(g.id)) : null,
        child: Stack(children: [
          IgnorePointer(ignoring: selecting, child: child),
          if (sel.contains(g.id))
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: C.cyan.withAlpha(40), borderRadius: BorderRadius.circular(22), border: Border.all(color: C.pink, width: 2)),
                  alignment: Alignment.topRight,
                  padding: const EdgeInsets.all(8),
                  child: const Icon(Icons.check_circle, color: C.pink, size: 22),
                ),
              ),
            ),
        ]),
      );

  Future<void> _deleteSelected() async {
    final n = sel.length;
    final ok = await confirmDialog(context, title: 'Delete $n invitation${n == 1 ? '' : 's'}?', message: 'They are removed from your list only. The other player is not affected.', confirmLabel: 'Delete', danger: true);
    if (!ok || !mounted) return;
    await hiddenItems.hide(sel.map((id) => 'gm:$id'));
    if (!mounted) return;
    setState(sel.clear);
    toast(context, 'Deleted.');
  }

  void _say(String? e) {
    if (e != null && e.isNotEmpty && mounted) toast(context, e);
  }

  Future<void> _invite(AppUser u, String type) async {
    final e = await features.inviteGame(u, type);
    _say(e ?? 'Invitation sent to ${u.name}');
  }

  Widget _status(AppUser u) {
    final on = u.online && u.showOnline;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 9, height: 9, decoration: BoxDecoration(color: on ? C.green : Colors.grey, shape: BoxShape.circle)),
      const SizedBox(width: 5),
      Text(u.showOnline ? (u.online ? 'Online now' : 'Offline') : 'Status hidden', style: ts(12, w: FontWeight.w700, c: on ? C.green : C.sub)),
    ]);
  }

  Widget _row(AppUser u, {bool stranger = false}) {
    final open = features.openGameWith(u.username);
    final can = store.canMessage(u);
    Widget actions;
    if (open != null) {
      final waiting = open.status == 'invited';
      actions = GradBtn(
        open.status == 'active' ? 'OPEN GAME' : (open.host == store.me.username ? 'INVITED · OPEN' : 'ANSWER INVITATION'),
        icon: waiting ? Icons.hourglass_top_rounded : Icons.sports_esports_rounded,
        height: 40,
        fontSize: 13,
        gradient: waiting ? C.cyanGrad : C.pinkGrad,
        onTap: () => push(context, GameScreen(open.id)),
      );
    } else if (can) {
      actions = Row(children: [
        Expanded(child: GradBtn('❌⭕  XOX', height: 40, fontSize: 13, gradient: C.cyanGrad, onTap: () => _invite(u, 'xox'))),
        const SizedBox(width: 8),
        Expanded(child: GradBtn('🃏  MEMORY', height: 40, fontSize: 13, onTap: () => _invite(u, 'memory'))),
      ]);
    } else {
      actions = Text('${u.name} only plays with friends.', style: ts(12, c: C.sub));
    }
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(children: [
        Row(children: [
          Avatar(u, size: 50),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NameWithTick(u, ts(16, w: FontWeight.w800)),
              Row(children: [
                _status(u),
                if (stranger) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: C.cyan.withAlpha(35), borderRadius: BorderRadius.circular(8)),
                    child: Text('Not a friend', style: ts(10, w: FontWeight.w800, c: C.cyanDark)),
                  ),
                ],
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        actions,
      ]),
    );
  }

  Widget _title(String t, {String? sub}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 0, 10),
        child: Row(children: [
          Text(t, style: ts(15, w: FontWeight.w900, c: C.sub)),
          if (sub != null) ...[
            const SizedBox(width: 8),
            Text(sub, style: ts(12, c: C.sub))
          ],
        ]),
      );

  Widget _friendsTab() {
    final friends = store.friends;
    final online = friends.where((u) => u.online && u.showOnline).toList();
    final offline = friends.where((u) => !(u.online && u.showOnline)).toList();
    final strangers = <AppUser>[]; // only friends can play together
    return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
        child: Row(children: [
          const Text('🎮', style: TextStyle(fontSize: 34)),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Pick a friend and a game. They get an invitation in the chat and a notification.', style: ts(13, c: Colors.white, w: FontWeight.w700)),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      if (online.isNotEmpty) ...[
        _title('ONLINE NOW', sub: '${online.length}'),
        for (final u in online) _row(u),
      ],
      if (strangers.isNotEmpty) ...[
        _title('ALSO ONLINE', sub: 'open to messages'),
        for (final u in strangers) _row(u, stranger: true),
      ],
      if (offline.isNotEmpty) ...[
        _title('FRIENDS', sub: '${offline.length}'),
        for (final u in offline) _row(u),
      ],
      if (friends.isEmpty && strangers.isEmpty) const EmptyNote('No friends yet — find people in Search, then challenge them here!'),
    ]);
  }

  String _left(GameDoc g) {
    final m = ((g.expires - DateTime.now().millisecondsSinceEpoch) / 60000).ceil();
    return m <= 1 ? 'less than a minute left' : '$m min left';
  }

  Widget _invTab() {
    final me = store.me.username;
    final all = features.games.where((g) => !hiddenItems.isHidden('gm:${g.id}')).toList();
    final received = all.where((g) => g.guest == me && g.status == 'invited' && !g.inviteExpired).toList()..sort((a, b) => b.created.compareTo(a.created));
    final sent = all.where((g) => g.host == me && g.status == 'invited' && !g.inviteExpired).toList();
    final playing = all.where((g) => g.status == 'active').toList();
    final recent = all
        .where((g) => [
              'finished',
              'declined',
              'expired',
              'cancelled',
              'abandoned'
            ].contains(g.status))
        .toList()
      ..sort((a, b) => b.updated.compareTo(a.updated));

    Widget head(GameDoc g, String line) {
      final u = store.users[g.other(me)];
      return Row(children: [
        if (u != null) Avatar(u, size: 46),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${u?.name ?? g.other(me)} · ${g.title}', style: ts(15, w: FontWeight.w800)),
            Text(line, style: ts(12, c: C.sub, w: FontWeight.w600)),
          ]),
        ),
        Text(g.isXox ? '❌⭕' : '🃏', style: const TextStyle(fontSize: 22)),
      ]);
    }

    String result(GameDoc g) {
      switch (g.status) {
        case 'finished':
          return g.draw ? 'Draw' : (g.winner == me ? 'You won 🎉' : 'You lost');
        case 'declined':
          return 'Declined';
        case 'cancelled':
          return 'Cancelled';
        case 'abandoned':
          return g.winner == me ? 'Opponent left — you won' : 'Ended early';
        default:
          return 'Expired';
      }
    }

    return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
      if (received.isEmpty && sent.isEmpty && playing.isEmpty && recent.isEmpty) const EmptyNote('No invitations yet.\nWhen a friend invites you to a game, it appears here and in your chat.'),
      if (received.isNotEmpty) ...[
        _title('RECEIVED', sub: '${received.length}'),
        for (final g in received)
          _pick(
              g,
              GlassCard(
                margin: const EdgeInsets.only(bottom: 10),
                gradient: const LinearGradient(colors: [
                  Color(0xFFFFE0F1),
                  Color(0xFFD9F6FF)
                ]),
                child: Column(children: [
                  head(g, 'invited you · ${_left(g)}'),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: GradBtn('ACCEPT', icon: Icons.check, height: 40, fontSize: 13, onTap: () async {
                        final nav = Navigator.of(context);
                        final e = await features.respondInvite(g.id, true);
                        if (e != null && e.isNotEmpty) {
                          _say(e);
                        } else {
                          nav.push(MaterialPageRoute(builder: (_) => GameScreen(g.id)));
                        }
                      }),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GradBtn('DECLINE',
                          icon: Icons.close,
                          height: 40,
                          fontSize: 13,
                          gradient: const LinearGradient(colors: [
                            Color(0xFF9AA5C4),
                            Color(0xFFB8C0D8)
                          ]),
                          onTap: () async => _say(await features.respondInvite(g.id, false))),
                    ),
                  ]),
                ]),
              )),
      ],
      if (playing.isNotEmpty) ...[
        _title('PLAYING NOW'),
        for (final g in playing)
          GlassCard(
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(children: [
              head(g, g.turn == me ? 'Your turn!' : 'Waiting for their move'),
              const SizedBox(height: 10),
              GradBtn('OPEN GAME', icon: Icons.sports_esports_rounded, height: 40, fontSize: 13, onTap: () => push(context, GameScreen(g.id))),
            ]),
          ),
      ],
      if (sent.isNotEmpty) ...[
        _title('SENT', sub: 'waiting for an answer'),
        for (final g in sent)
          _pick(
              g,
              GlassCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Column(children: [
                  head(g, 'invited · ${_left(g)}'),
                  const SizedBox(height: 10),
                  GradBtn('CANCEL INVITATION',
                      height: 38,
                      fontSize: 12.5,
                      gradient: const LinearGradient(colors: [
                        Color(0xFF9AA5C4),
                        Color(0xFFB8C0D8)
                      ]),
                      onTap: () async => _say(await features.leaveGame(g.id))),
                ]),
              )),
      ],
      if (recent.isNotEmpty) ...[
        _title('RECENT'),
        for (final g in recent.take(40))
          _pick(
              g,
              GlassCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                onTap: g.status == 'finished' ? () => push(context, GameScreen(g.id)) : null,
                child: head(g, result(g)),
              )),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(sel.clear);
      },
      child: Scaffold(
        appBar: selecting
            ? selectionAppBar(
                count: sel.length,
                total: _deletable().length,
                onClose: () => setState(sel.clear),
                onSelectAll: () {
                  final ids = _deletable().map((g) => g.id).toList();
                  setState(() => sel.length == ids.length ? sel.clear() : sel.addAll(ids));
                },
                onDelete: _deleteSelected,
              )
            : AppBar(title: const AppTitle('Play Games', Icons.sports_esports_rounded)),
        body: Live((c) {
          presence.use(this, store.me.friends); // who is online, only while this screen is open
          final n = pendingGameInvites();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: PillTabs<int>(
                items: [
                  (
                    0,
                    'FRIENDS',
                    Icons.people_alt_rounded
                  ),
                  (
                    1,
                    n > 0 ? 'INVITATIONS ($n)' : 'INVITATIONS',
                    Icons.mail_rounded
                  ),
                ],
                value: tab,
                onChanged: (v) => setState(() => tab = v),
              ),
            ),
            Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: KeyedSubtree(key: ValueKey(tab), child: tab == 0 ? _friendsTab() : _invTab()))),
          ]);
        }),
      ));
}
