import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../audio_service.dart';
import '../clock.dart';
import '../features.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../time_text.dart';
import '../widgets.dart';

// ---------------------------------------------------------------------------
// "Games" picker (opened from the top of every chat)
// ---------------------------------------------------------------------------
Future<void> showGamesSheet(BuildContext context, AppUser other) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5))),
          ),
          const SizedBox(height: 14),
          Text('Play with ${other.name} 🎮', style: ts(21, w: FontWeight.w900)),
          Text('${other.name} gets an invitation in the chat and a notification.', style: ts(12, c: C.sub)),
          const SizedBox(height: 14),
          _GameTile(
            emoji: '❌⭕',
            title: 'Tic-Tac-Toe (XOX)',
            rules: 'Take turns placing X and O on a 3×3 grid. Three in a row — across, down or diagonally — wins.',
            gradient: C.cyanGrad,
            onTap: () => _invite(sheet, context, other, 'xox'),
          ),
          const SizedBox(height: 10),
          _GameTile(
            emoji: '🃏',
            title: 'Memory Match',
            rules: 'Flip two cards per turn. A matching pair scores a point and gives you another turn. Most pairs wins.',
            gradient: C.pinkGrad,
            onTap: () => _invite(sheet, context, other, 'memory'),
          ),
        ]),
      ),
    );

Future<void> _invite(BuildContext sheet, BuildContext context, AppUser other, String type) async {
  final m = ScaffoldMessenger.of(context);
  Navigator.pop(sheet);
  final e = await features.inviteGame(other, type);
  m.showSnackBar(SnackBar(content: Text(e ?? 'Invitation sent to ${other.name}')));
}

class _GameTile extends StatelessWidget {
  final String emoji, title, rules;
  final Gradient gradient;
  final VoidCallback onTap;
  const _GameTile({required this.emoji, required this.title, required this.rules, required this.gradient, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(22)),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(color: Colors.white.withAlpha(60), borderRadius: BorderRadius.circular(16)),
                  child: Center(child: Text(emoji, style: const TextStyle(fontSize: 24))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: ts(16, w: FontWeight.w900, c: Colors.white)),
                    const SizedBox(height: 2),
                    Text(rules, style: ts(11.5, c: Colors.white, w: FontWeight.w600)),
                  ]),
                ),
                const Icon(Icons.send_rounded, color: Colors.white),
              ]),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// The invitation card shown inside the chat
// ---------------------------------------------------------------------------
class GameInviteCard extends StatelessWidget {
  final ChatMessage m;
  const GameInviteCard(this.m, {super.key});

  @override
  Widget build(BuildContext context) => Live((c) {
        final g = features.gameById(m.refId);
        final me = store.me.username;
        final mine = m.from == me;
        String status;
        Widget? actions;
        if (g == null) {
          status = 'This game is no longer available.';
        } else if (g.status == 'invited') {
          if (g.inviteExpired) {
            status = 'Invitation expired.';
          } else if (g.guest == me) {
            status = 'Waiting for your answer…';
            actions = Row(children: [
              Expanded(
                child: GradBtn('ACCEPT', icon: Icons.check, height: 40, fontSize: 13, onTap: () async {
                  final nav = Navigator.of(context);
                  final e = await features.respondInvite(g.id, true);
                  if (e != null && e.isNotEmpty && context.mounted) {
                    toast(context, e);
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
                    onTap: () => features.respondInvite(g.id, false)),
              ),
            ]);
          } else {
            status = 'Waiting for ${store.users[g.guest]?.name ?? g.guest} to answer…';
          }
        } else if (g.status == 'active') {
          status = 'Game in progress';
          actions = GradBtn('OPEN GAME', icon: Icons.sports_esports_rounded, height: 40, fontSize: 13, onTap: () => push(context, GameScreen(g.id)));
        } else if (g.status == 'finished') {
          status = g.draw ? 'Finished — it was a draw' : (g.winner == me ? 'Finished — you won!' : 'Finished — ${store.users[g.winner]?.name ?? g.winner} won');
          actions = GradBtn('VIEW', height: 38, fontSize: 13, gradient: C.cyanGrad, onTap: () => push(context, GameScreen(g.id)));
        } else {
          status = switch (g.status) {
            'declined' => 'Invitation declined.',
            'expired' => 'Invitation expired.',
            'cancelled' => 'Invitation cancelled.',
            'abandoned' => 'The game was ended early.',
            _ => g.status,
          };
        }
        return Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 300),
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                Color(0xFFD3F4FF),
                Color(0xFFFFDDF0)
              ], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(color: C.cyan.withAlpha(70), blurRadius: 14, offset: const Offset(0, 5))
              ],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(g?.isXox == false ? '🃏 🃏 🃏' : '❌ ⭕ ❌', style: const TextStyle(fontSize: 20)),
              const SizedBox(height: 4),
              Text(mine ? 'You invited them to play ${g?.title ?? 'a game'}' : 'Game invitation: ${g?.title ?? 'a game'}', textAlign: TextAlign.center, style: ts(14, w: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(status, textAlign: TextAlign.center, style: ts(12, c: C.sub, w: FontWeight.w700)),
              if (actions != null) ...[
                const SizedBox(height: 10),
                actions
              ],
              const SizedBox(height: 4),
              Text(dateTimeText(m.time), style: ts(10, c: C.sub)),
            ]),
          ),
        );
      });
}

// ---------------------------------------------------------------------------
// The game screen (real time through the Firestore listener)
// ---------------------------------------------------------------------------
class GameScreen extends StatefulWidget {
  final String id;
  const GameScreen(this.id, {super.key});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  Timer? _ticker, _resolveTimer;
  int _resolveFor = -1;
  bool _expiring = false;

  @override
  void initState() {
    super.initState();
    audio.enterGame(); // the background music pauses, the chosen game song starts
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _resolveTimer?.cancel();
    audio.leaveGame(); // the song stops, the background music continues
    super.dispose();
  }

  void _say(String? e) {
    if (e != null && e.isNotEmpty && mounted) toast(context, e);
  }

  /// Memory Match: after two cards are flipped, someone has to turn them back
  /// (or keep them if they match). The player whose turn it is does it; the
  /// opponent takes over after a few seconds if that player disconnected.
  void _scheduleResolve(GameDoc g, String me) {
    if (g.isXox || g.status != 'active' || g.flipped.length != 2 || g.resolveAt == _resolveFor) return;
    _resolveFor = g.resolveAt;
    final now = clock.nowUtc.millisecondsSinceEpoch;
    final wait = max(0, g.resolveAt - now) + (g.turn == me ? 50 : 4200);
    _resolveTimer?.cancel();
    _resolveTimer = Timer(Duration(milliseconds: wait), () async {
      await features.memoryResolve(widget.id);
      _resolveFor = -1; // if it did not go through, the next tick tries again
    });
  }

  Widget _xoBoard(GameDoc g, String me) {
    final myTurn = g.status == 'active' && g.turn == me;
    return AspectRatio(
      aspectRatio: 1,
      child: GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < 9; i++)
            GestureDetector(
              onTap: myTurn && g.board.length == 9 && g.board[i].isEmpty ? () async => _say(await features.xoxMove(g.id, i)) : null,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(240),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: myTurn && g.board[i].isEmpty ? C.cyan : C.cyan.withAlpha(60), width: 2),
                  boxShadow: [
                    BoxShadow(color: C.cyan.withAlpha(35), blurRadius: 8, offset: const Offset(0, 3))
                  ],
                ),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Text(
                      g.board.length == 9 ? g.board[i] : '',
                      key: ValueKey('${g.id}$i${g.board.length == 9 ? g.board[i] : ''}'),
                      style: ts(52, w: FontWeight.w900, c: g.board.length == 9 && g.board[i] == 'X' ? C.pink : C.cyanDark),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Football-style scoreboard: both players' scores in big numbers.
  Widget _scoreboard(GameDoc g, String me, bool active, String headline) {
    Widget side(String u, bool turn) {
      final user = store.users[u];
      final big = g.isXox ? (u == g.host ? 'X' : 'O') : '${g.scores[u] ?? 0}';
      return Expanded(
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (user != null) Avatar(user, size: 26),
            const SizedBox(width: 6),
            Flexible(
              child: Text(u == me ? 'You' : (user?.name ?? u), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w800, c: Colors.white)),
            ),
          ]),
          const SizedBox(height: 2),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
            child: Text(
              big,
              key: ValueKey('$u$big'),
              style: ts(g.isXox ? 46 : 54, w: FontWeight.w900, c: turn ? const Color(0xFFFFE66D) : Colors.white).copyWith(height: 1.0, fontFeatures: const [
                FontFeature.tabularFigures()
              ]),
            ),
          ),
          Text(g.isXox ? (turn ? 'moving…' : ' ') : 'pairs', style: ts(10.5, w: FontWeight.w700, c: Colors.white70)),
          const SizedBox(height: 4),
          Container(height: 4, width: 44, decoration: BoxDecoration(color: turn ? const Color(0xFFFFE66D) : Colors.transparent, borderRadius: BorderRadius.circular(4))),
        ]),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [
          Color(0xFF14204A),
          Color(0xFF2A1A52)
        ], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: C.cyan.withAlpha(140), width: 1.6),
        boxShadow: [
          BoxShadow(color: C.pink.withAlpha(60), blurRadius: 16, offset: const Offset(0, 6))
        ],
      ),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          side(g.host, active && g.turn == g.host),
          Container(width: 1.2, height: 70, margin: const EdgeInsets.symmetric(horizontal: 6), color: Colors.white24),
          side(g.guest, active && g.turn == g.guest),
        ]),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(14)),
          child: Text(headline, style: ts(12.5, w: FontWeight.w900, c: Colors.white)),
        ),
      ]),
    );
  }

  /// "Congratulations!" for the winner, a friendly message for the other player.
  Widget _winnerBanner(GameDoc g, String me, String opp) {
    final won = !g.draw && g.winner == me;
    final title = g.draw ? "It's a draw!" : (won ? 'Congratulations!' : 'Well played!');
    final sub = g.draw ? 'A great match — nobody loses.' : (won ? 'You won the game' : '$opp won this time');
    final colors = won
        ? const [
            Color(0xFFFFC92A),
            Color(0xFFFF4FA3),
            Color(0xFF3FD0F0)
          ]
        : const [
            Color(0xFF8E8CFF),
            Color(0xFF3FD0F0)
          ];
    return TweenAnimationBuilder<double>(
      key: ValueKey('${g.id}${g.status}${g.winner}'),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.elasticOut,
      builder: (c, v, _) => Transform.scale(
        scale: (0.55 + 0.45 * v).clamp(0.0, 1.3),
        child: Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                Colors.white,
                colors.last.withAlpha(40)
              ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: colors.first, width: 2.4),
              boxShadow: [
                BoxShadow(color: colors.first.withAlpha(110), blurRadius: 24, offset: const Offset(0, 8))
              ],
            ),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.auto_awesome, color: colors.first, size: 22),
                const SizedBox(width: 10),
                Icon(g.draw ? Icons.handshake_rounded : Icons.emoji_events_rounded, color: colors.first, size: 46),
                const SizedBox(width: 10),
                Icon(Icons.auto_awesome, color: colors.last, size: 22),
              ]),
              const SizedBox(height: 6),
              ShaderMask(
                shaderCallback: (r) => LinearGradient(colors: colors).createShader(r),
                child: Text(title.toUpperCase(), textAlign: TextAlign.center, style: ts(30, w: FontWeight.w900, c: Colors.white).copyWith(letterSpacing: 1.6)),
              ),
              const SizedBox(height: 2),
              Text(sub, textAlign: TextAlign.center, style: ts(15, w: FontWeight.w800, c: C.sub)),
            ]),
          ),
        ),
      ),
    );
  }

  /// 35 cards in 5 columns × 7 rows. A found pair disappears and leaves an empty space.
  Widget _memBoard(GameDoc g, String me) {
    final myTurn = g.status == 'active' && g.turn == me && g.flipped.length < 2;
    return GridView.count(
      crossAxisCount: 5,
      childAspectRatio: 0.9,
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 0; i < g.cards.length; i++)
          Builder(builder: (_) {
            if (g.matched.contains(i)) return const SizedBox.shrink(); // pair found → blank space
            final up = g.flipped.contains(i) || g.status == 'finished';
            return GestureDetector(
              onTap: myTurn && !up ? () async => _say(await features.memoryFlip(g.id, i)) : null,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 170),
                transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                child: Container(
                  key: ValueKey('$i$up'),
                  decoration: BoxDecoration(
                    gradient: up ? null : C.heroGrad,
                    color: up ? Colors.white : null,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: up ? C.cyan : Colors.white, width: 1.6),
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: up ? Text(g.cards[i], style: const TextStyle(fontSize: 40)) : Text('?', style: ts(26, w: FontWeight.w900, c: Colors.white)),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        final g = features.gameById(widget.id);
        final me = store.me.username;
        if (g == null) {
          return Scaffold(appBar: AppBar(title: const Text('Game')), body: const EmptyNote('This game is no longer available.'));
        }
        _scheduleResolve(g, me);
        if (g.inviteExpired && !_expiring) {
          _expiring = true;
          Future.microtask(() => features.cancelOrExpire(g.id));
        }
        final oppName = store.users[g.other(me)]?.name ?? g.other(me);
        final active = g.status == 'active';
        final idleMs = clock.nowUtc.millisecondsSinceEpoch - g.updated;

        Widget body;
        if (g.status == 'invited' && !g.inviteExpired) {
          body = Column(children: [
            const SizedBox(height: 30),
            const Text('🎮', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 10),
            Text(g.guest == me ? '$oppName invited you to play ${g.title}' : 'Waiting for $oppName…', textAlign: TextAlign.center, style: ts(20, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('Expires in ${max(0, ((g.expires - clock.nowUtc.millisecondsSinceEpoch) / 1000).round())} s', style: ts(12, c: C.sub, w: FontWeight.w700)),
            const SizedBox(height: 20),
            if (g.guest == me)
              Row(children: [
                Expanded(child: GradBtn('ACCEPT', icon: Icons.check, height: 48, fontSize: 15, onTap: () async => _say(await features.respondInvite(g.id, true)))),
                const SizedBox(width: 10),
                Expanded(
                  child: GradBtn('DECLINE',
                      icon: Icons.close,
                      height: 48,
                      fontSize: 15,
                      gradient: const LinearGradient(colors: [
                        Color(0xFF9AA5C4),
                        Color(0xFFB8C0D8)
                      ]), onTap: () async {
                    final nav = Navigator.of(context);
                    await features.respondInvite(g.id, false);
                    nav.pop();
                  }),
                ),
              ])
            else
              GradBtn('CANCEL INVITATION',
                  height: 46,
                  fontSize: 14,
                  gradient: const LinearGradient(colors: [
                    Color(0xFF9AA5C4),
                    Color(0xFFB8C0D8)
                  ]), onTap: () async {
                final nav = Navigator.of(context);
                await features.leaveGame(g.id);
                nav.pop();
              }),
          ]);
        } else if (active || g.status == 'finished') {
          final done = g.status == 'finished';
          final myTurn = active && g.turn == me;
          String headline;
          if (done) {
            headline = g.draw ? "It's a draw!" : (g.winner == me ? 'You won!' : '$oppName won!');
          } else {
            headline = myTurn ? 'Your turn' : "$oppName's turn…";
          }
          body = Column(children: [
            _scoreboard(g, me, active, headline),
            const SizedBox(height: 8),
            g.isXox ? _xoBoard(g, me) : _memBoard(g, me),
            const SizedBox(height: 8),
            if (done) ...[
              _winnerBanner(g, me, oppName),
              const SizedBox(height: 10)
            ],
            if (done)
              Row(children: [
                Expanded(child: GradBtn('PLAY AGAIN', icon: Icons.replay_rounded, height: 48, fontSize: 15, onTap: () async => _say(await features.playAgain(g.id)))),
                const SizedBox(width: 10),
                Expanded(child: GradBtn('BACK TO CHAT', height: 48, fontSize: 14, gradient: C.cyanGrad, onTap: () => Navigator.pop(context))),
              ]),
            if (active && !myTurn && idleMs > kIdleLimit.inMilliseconds) GradBtn('$oppName seems away — end game & win', icon: Icons.flag_rounded, height: 46, fontSize: 13, onTap: () async => _say(await features.claimTimeout(g.id))),
          ]);
        } else {
          final msg = switch (g.status) {
            'declined' => '$oppName declined the invitation.',
            'expired' => 'The invitation expired.',
            'cancelled' => 'The invitation was cancelled.',
            'abandoned' => g.winner == me ? 'Your opponent left — you win!' : 'The game was ended early.',
            _ => 'This game is over.',
          };
          body = Column(children: [
            const SizedBox(height: 40),
            const Text('🎮', style: TextStyle(fontSize: 60)),
            const SizedBox(height: 10),
            Text(msg, textAlign: TextAlign.center, style: ts(18, w: FontWeight.w800)),
            const SizedBox(height: 20),
            GradBtn('BACK TO CHAT', height: 46, fontSize: 14, gradient: C.cyanGrad, onTap: () => Navigator.pop(context)),
          ]);
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(g.title),
            actions: [
              if (active)
                IconButton(
                  tooltip: 'Leave game',
                  icon: const Icon(Icons.exit_to_app_rounded, color: Colors.red),
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    final ok = await confirmDialog(context, title: 'Leave the game?', message: 'Leaving counts as a loss — $oppName wins.', confirmLabel: 'Leave', danger: true);
                    if (ok) {
                      await features.leaveGame(g.id);
                      nav.pop();
                    }
                  },
                ),
            ],
          ),
          body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), children: [
            body
          ]),
        );
      });
}
