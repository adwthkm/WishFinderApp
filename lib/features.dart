import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'models.dart';
import 'security.dart';
import 'shop_service.dart';
import 'store.dart';
import 'wishlist_service.dart';
import 'word_filter.dart';

final Features features = Features();

const Duration kStoryLife = Duration(hours: 24);
const Duration kInviteLife = Duration(minutes: 5);
const Duration kIdleLimit = Duration(seconds: 90);
const Duration kDeleteForEveryoneWindow = Duration(hours: 48);

int _n(dynamic v) => v is num ? v.toInt() : 0;

// ---------------------------------------------------------------------------
// Story
// ---------------------------------------------------------------------------
class StoryItem {
  final String id, author, text;
  final String image; // base64 (empty = none)
  final int bg, tc; // background gradient / text colour index
  final List<String> mentions, viewers;
  final DateTime created, expires; // in the reader's in-app (country) time
  StoryItem({
    required this.id,
    required this.author,
    required this.text,
    required this.image,
    required this.bg,
    required this.tc,
    required this.mentions,
    required this.viewers,
    required this.created,
    required this.expires,
  });

  bool get alive => expires.isAfter(clock.now);

  static StoryItem? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data();
    if (j == null) return null;
    try {
      return StoryItem(
        id: d.id,
        author: j['author'] as String,
        text: (j['text'] ?? '') as String,
        image: (j['image'] ?? '') as String,
        bg: _n(j['bg']),
        tc: _n(j['tc']),
        mentions: ((j['mentions'] as List?) ?? const []).cast<String>(),
        viewers: ((j['viewers'] as List?) ?? const []).cast<String>(),
        created: msToLocal(_n(j['created'])),
        expires: msToLocal(_n(j['expires'])),
      );
    } catch (e, s) {
      reportError(e, s, where: 'story parse');
      return null;
    }
  }
}

// ---------------------------------------------------------------------------
// Game
// ---------------------------------------------------------------------------
class GameDoc {
  final String id, type, host, guest, status, turn, winner;
  final bool draw;
  final List<String> players, playerUids, board, cards;
  final List<int> matched, flipped;
  final Map<String, int> scores;
  final int created, expires, updated, resolveAt, round;
  GameDoc({
    required this.id,
    required this.type,
    required this.host,
    required this.guest,
    required this.status,
    required this.turn,
    required this.winner,
    required this.draw,
    required this.players,
    required this.playerUids,
    required this.board,
    required this.cards,
    required this.matched,
    required this.flipped,
    required this.scores,
    required this.created,
    required this.expires,
    required this.updated,
    required this.resolveAt,
    required this.round,
  });

  bool get isXox => type == 'xox';
  String other(String me) => me == host ? guest : host;
  bool get inviteExpired => status == 'invited' && clock.nowUtc.millisecondsSinceEpoch > expires;
  String get title => isXox ? 'Tic-Tac-Toe' : 'Memory Match';

  static GameDoc? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data();
    if (j == null) return null;
    try {
      List<T> list<T>(String k) => ((j[k] as List?) ?? const []).cast<T>();
      return GameDoc(
        id: d.id,
        type: j['type'] as String,
        host: j['host'] as String,
        guest: j['guest'] as String,
        status: j['status'] as String,
        turn: (j['turn'] ?? '') as String,
        winner: (j['winner'] ?? '') as String,
        draw: j['draw'] == true,
        players: list<String>('players'),
        playerUids: list<String>('playerUids'),
        board: list<String>('board'),
        cards: list<String>('cards'),
        matched: list<int>('matched'),
        flipped: list<int>('flipped'),
        scores: ((j['scores'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', _n(v))),
        created: _n(j['created']),
        expires: _n(j['expires']),
        updated: _n(j['updated']),
        resolveAt: _n(j['resolveAt']),
        round: j['round'] == null ? 1 : _n(j['round']),
      );
    } catch (e, s) {
      reportError(e, s, where: 'game parse');
      return null;
    }
  }
}

class _GameErr implements Exception {
  final String msg;
  _GameErr(this.msg);
}

/// 17 different pictures, each appears twice (34 cards) + one joker = 35 cards (5 × 7).
const List<String> _memoryEmojis = [
  '🍬',
  '🎂',
  '🎁',
  '🌈',
  '⭐',
  '🦄',
  '🌸',
  '🎈',
  '🍕',
  '🚀',
  '🐶',
  '🌙',
  '🍓',
  '⚽',
  '🎧',
  '🦋',
  '🍩'
];

/// The 35th card: it has no partner. The game ends when every pair is found.
const String kJokerCard = '🃏';

List<String> _shuffledCards() {
  final c = [
    ..._memoryEmojis,
    ..._memoryEmojis,
    kJokerCard
  ]..shuffle(Random.secure());
  return c;
}

int _now() => clock.nowUtc.millisecondsSinceEpoch;

/// Winner symbol of a Tic-Tac-Toe board ('X' / 'O') or null.
String? xoxWinner(List<String> b) {
  const lines = [
    [
      0,
      1,
      2
    ],
    [
      3,
      4,
      5
    ],
    [
      6,
      7,
      8
    ], // rows
    [
      0,
      3,
      6
    ],
    [
      1,
      4,
      7
    ],
    [
      2,
      5,
      8
    ], // columns
    [
      0,
      4,
      8
    ],
    [
      2,
      4,
      6
    ], // diagonals
  ];
  for (final l in lines) {
    if (b[l[0]].isNotEmpty && b[l[0]] == b[l[1]] && b[l[1]] == b[l[2]]) return b[l[0]];
  }
  return null;
}

// ---------------------------------------------------------------------------
// Features: Stories, Games and message deletion. Lives next to the main
// store and is wired in from AppStore (attach / detach on login / logout).
// ---------------------------------------------------------------------------
class Features extends ChangeNotifier {
  final _db = FirebaseFirestore.instance;
  String? _me, _uid;
  final List<StoryItem> stories = [];
  final List<GameDoc> games = [];
  final Set<String> _seen = {};
  StreamSubscription? _sSub, _gSub;
  Timer? _tick;
  String _friendsSig = '';

  void attach(String username, String uid) {
    detach();
    _me = username;
    _uid = uid;
    _loadSeen();
    _sSub = _db.collection('stories').where('viewerUids', arrayContains: uid).snapshots().listen((snap) {
      stories
        ..clear()
        ..addAll(snap.docs.map(StoryItem.fromDoc).whereType<StoryItem>());
      _deleteMyExpired();
      notifyListeners();
    }, onError: (Object e, StackTrace s) => reportError(e, s, where: 'stories listener'));
    _gSub = _db.collection('games').where('playerUids', arrayContains: uid).snapshots().listen((snap) {
      games
        ..clear()
        ..addAll(snap.docs.map(GameDoc.fromDoc).whereType<GameDoc>());
      notifyListeners();
    }, onError: (Object e, StackTrace s) => reportError(e, s, where: 'games listener'));
    store.addListener(_onStore);
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => notifyListeners());
  }

  void detach() {
    _sSub?.cancel();
    _gSub?.cancel();
    _tick?.cancel();
    store.removeListener(_onStore);
    stories.clear();
    games.clear();
    _me = null;
    _uid = null;
    _friendsSig = '';
  }

  /// When my friend list changes, my stories' audience follows it.
  void _onStore() {
    if (_me == null || store.user == null) return;
    final sig = (store.me.friends.toList()..sort()).join(',');
    if (sig != _friendsSig) {
      final first = _friendsSig.isEmpty;
      _friendsSig = sig;
      if (!first || stories.isNotEmpty) syncViewers();
    }
  }

  Future<void> _loadSeen() async {
    try {
      final p = await SharedPreferences.getInstance();
      _seen
        ..clear()
        ..addAll(p.getStringList('seen_stories') ?? const <String>[]);
      notifyListeners();
    } catch (e, s) {
      reportError(e, s, where: 'seen stories load');
    }
  }

  Future<void> _saveSeen() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('seen_stories', _seen.take(300).toList());
    } catch (e, s) {
      reportError(e, s, where: 'seen stories save');
    }
  }

  // ------------------------------ stories ------------------------------
  List<StoryItem> get active => stories.where((s) => s.alive).toList()..sort((a, b) => a.created.compareTo(b.created));

  Map<String, List<StoryItem>> get byAuthor {
    final m = <String, List<StoryItem>>{};
    for (final s in active) {
      m.putIfAbsent(s.author, () => []).add(s);
    }
    return m;
  }

  StoryItem? storyById(String id) {
    for (final s in stories) {
      if (s.id == id && s.alive) return s;
    }
    return null;
  }

  bool hasUnseen(String author) => (byAuthor[author] ?? const []).any((s) => !_seen.contains(s.id));

  void markSeen(String id) {
    if (_seen.add(id)) {
      _saveSeen();
      notifyListeners();
    }
  }

  Future<String?> publishStory({
    String? image,
    required String text,
    required int bg,
    required int tc,
    required List<String> mentions,
  }) async {
    final uid = _uid;
    if (uid == null || store.user == null) return 'Please log in again.';
    final me = store.me;
    // bad words are starred; the text is trimmed back to 200 characters (the database limit), because ****** can be longer than the word
    var t = filterBadWords(cleanText(text, max: 200));
    if (t.length > 200) t = t.substring(0, 200);
    // accounts under 18: text and colour stories only — a photo is dropped here no matter what the screen sent
    final img = store.iAmMinor ? '' : (image ?? '');
    if (img.isEmpty && t.isEmpty) return store.iAmMinor ? 'Write something first.' : 'Add a photo or some text first.';
    if (img.length > 650000) return 'That photo is too large. Pick a smaller one.';
    if (storyGuard.blocked) return 'You are posting too fast. Try again later.';
    if (!await clock.ensure()) return 'Please check your internet connection.';
    final boost = shop.owns('story_boost');
    final friends = me.friends;
    final ments = mentions.where(friends.contains).take(5).toList(); // only friends can see a story
    final viewers = <String>{
      me.username,
      ...friends
    }.toList();
    final viewerUids = <String>[
      for (final v in viewers)
        if ((store.users[v]?.authUid ?? '').isNotEmpty) store.users[v]!.authUid,
    ];
    final ref = _db.collection('stories').doc();
    final now = clock.nowUtc;
    try {
      await ref.set({
        'author': me.username,
        'authorUid': uid,
        'text': t,
        'image': img,
        'bg': bg,
        'tc': tc,
        'mentions': ments,
        'viewers': viewers,
        'viewerUids': viewerUids,
        'created': now.millisecondsSinceEpoch,
        'expires': now.add(boost ? const Duration(hours: 48) : kStoryLife).millisecondsSinceEpoch,
      });
    } catch (e, s) {
      reportError(e, s, where: 'publish story');
      return 'Could not publish the story. Please try again.';
    }
    await storyGuard.hit();
    if (boost) shop.consume('story_boost', 1);
    // Mentioned friends get a notification + a linked message in their chat.
    for (final m in ments) {
      await store.sendMessage(m, '📸 ${me.name} mentioned you in their story', kind: 'story', refId: ref.id);
    }
    return null;
  }

  Future<void> deleteStory(String id) async {
    try {
      await _db.collection('stories').doc(id).delete();
    } catch (e, s) {
      reportError(e, s, where: 'delete story');
    }
  }

  /// Keeps the audience of my active stories equal to "me + my friends".
  Future<void> syncViewers() async {
    final me = _me;
    if (me == null || store.user == null) return;
    unawaited(wishlists.syncAudience()); // wishlist audience follows the friend list too
    final want = <String>{
      me,
      ...store.me.friends
    };
    final wantUids = <String>[
      for (final v in want)
        if ((store.users[v]?.authUid ?? '').isNotEmpty) store.users[v]!.authUid,
    ];
    for (final s in stories.where((s) => s.author == me && s.alive)) {
      final have = s.viewers.toSet();
      if (have.length != want.length || !have.containsAll(want)) {
        try {
          await _db.collection('stories').doc(s.id).update({
            'viewers': want.toList(),
            'viewerUids': wantUids
          });
        } catch (e, st) {
          reportError(e, st, where: 'story audience');
        }
      }
    }
  }

  void _deleteMyExpired() {
    final me = _me;
    if (me == null) return;
    for (final s in stories.where((s) => s.author == me && !s.alive)) {
      _db.collection('stories').doc(s.id).delete().catchError((Object e, StackTrace st) => reportError(e, st, where: 'delete expired story'));
    }
  }

  /// Account deletion: stories and games of this account.
  Future<void> deleteAllMyData() async {
    final me = _me;
    if (me == null) return;
    for (final s in stories.where((s) => s.author == me)) {
      await _db.collection('stories').doc(s.id).delete();
    }
    for (final g in games.where((g) => g.host == me)) {
      await _db.collection('games').doc(g.id).delete();
    }
  }

  // ------------------------------ games ------------------------------
  GameDoc? gameById(String id) {
    for (final g in games) {
      if (g.id == id) return g;
    }
    return null;
  }

  GameDoc? openGameWith(String other) {
    for (final g in games) {
      final pair = (g.host == other && g.guest == _me) || (g.guest == other && g.host == _me);
      if (pair && (g.status == 'active' || (g.status == 'invited' && !g.inviteExpired))) return g;
    }
    return null;
  }

  Future<String?> inviteGame(AppUser to, String type) async {
    final uid = _uid;
    if (uid == null || store.user == null) return 'Please log in again.';
    final me = store.me;
    if (!store.canMessage(to)) return 'You cannot invite this user.';
    if (gameGuard.blocked) return 'Too many invitations. Try again in a minute.';
    if (openGameWith(to.username) != null) return 'You already have a game with ${to.name}.';
    final id = _db.collection('games').doc().id;
    final n = _now();
    final isXox = type == 'xox';
    try {
      await _db.collection('games').doc(id).set({
        'type': type,
        'host': me.username,
        'guest': to.username,
        'players': [
          me.username,
          to.username
        ],
        'playerUids': [
          uid,
          to.authUid
        ],
        'status': 'invited',
        'turn': '',
        'winner': '',
        'draw': false,
        'board': isXox ? List<String>.filled(9, '') : <String>[],
        'cards': isXox ? <String>[] : _shuffledCards(),
        'matched': <int>[],
        'flipped': <int>[],
        'scores': {
          me.username: 0,
          to.username: 0
        },
        'created': n,
        'expires': n + kInviteLife.inMilliseconds,
        'updated': n,
        'resolveAt': 0,
        'round': 1,
      });
    } catch (e, s) {
      reportError(e, s, where: 'create game');
      return 'Could not create the game. Please try again.';
    }
    final e = await store.sendMessage(to.username, '🎮 ${me.name} invited you to play ${isXox ? 'Tic-Tac-Toe' : 'Memory Match'}', kind: 'game', refId: id);
    if (e != null) {
      await _db.collection('games').doc(id).delete().catchError((Object err, StackTrace st) => reportError(err, st, where: 'undo game'));
      return e;
    }
    await gameGuard.hit();
    return null;
  }

  Future<String?> _txn(String id, Map<String, dynamic> Function(GameDoc g, String me) fn) async {
    final ref = _db.collection('games').doc(id);
    try {
      await _db.runTransaction((tx) async {
        final g = GameDoc.fromDoc(await tx.get(ref));
        if (g == null) throw _GameErr('This game no longer exists.');
        final upd = fn(g, store.me.username);
        tx.update(ref, {
          ...upd,
          'updated': _now()
        });
      });
      return null;
    } on _GameErr catch (e) {
      return e.msg;
    } catch (e, s) {
      reportError(e, s, where: 'game update');
      return 'Could not update the game. Please try again.';
    }
  }

  Future<String?> respondInvite(String id, bool accept) => _txn(id, (g, me) {
        if (g.guest != me) throw _GameErr('Only the invited player can answer.');
        if (g.status != 'invited') throw _GameErr('This invitation is no longer open.');
        if (g.inviteExpired) {
          return {
            'status': 'expired'
          };
        }
        return accept
            ? {
                'status': 'active',
                'turn': g.host
              }
            : {
                'status': 'declined'
              };
      });

  Future<String?> cancelOrExpire(String id) => _txn(id, (g, me) {
        if (g.status == 'invited') {
          return {
            'status': g.inviteExpired ? 'expired' : 'cancelled'
          };
        }
        throw _GameErr('');
      });

  Future<String?> xoxMove(String id, int idx) => _txn(id, (g, me) {
        if (!g.isXox || g.status != 'active') throw _GameErr('This game is not active.');
        if (g.turn != me) throw _GameErr("It's not your turn.");
        if (idx < 0 || idx > 8 || g.board.length != 9 || g.board[idx].isNotEmpty) throw _GameErr('That square is taken.');
        final b = [
          ...g.board
        ];
        b[idx] = me == g.host ? 'X' : 'O'; // host plays X, guest plays O
        if (xoxWinner(b) != null) {
          return {
            'board': b,
            'status': 'finished',
            'winner': me,
            'turn': '',
            'draw': false
          };
        }
        if (!b.contains('')) {
          return {
            'board': b,
            'status': 'finished',
            'winner': '',
            'turn': '',
            'draw': true
          };
        }
        return {
          'board': b,
          'turn': g.other(me)
        };
      });

  Future<String?> memoryFlip(String id, int idx) => _txn(id, (g, me) {
        if (g.isXox || g.status != 'active') throw _GameErr('This game is not active.');
        if (g.turn != me) throw _GameErr("It's not your turn.");
        if (g.flipped.length >= 2) throw _GameErr('Wait for the cards to turn over.');
        if (idx < 0 || idx >= g.cards.length || g.matched.contains(idx) || g.flipped.contains(idx)) {
          throw _GameErr('Pick a face-down card.');
        }
        final f = [
          ...g.flipped,
          idx
        ];
        return {
          'flipped': f,
          'resolveAt': f.length == 2 ? _now() + 700 : 0
        };
      });

  /// Turns the two flipped cards back (or keeps them when they match).
  /// Normally done by the player whose turn it is; the opponent can do it
  /// if that player disconnected.
  Future<String?> memoryResolve(String id) => _txn(id, (g, me) {
        if (g.isXox || g.status != 'active' || g.flipped.length != 2) throw _GameErr('');
        final now = _now();
        if (now < g.resolveAt) throw _GameErr('');
        if (me != g.turn && now < g.resolveAt + 4000) throw _GameErr('');
        final a = g.flipped[0], b = g.flipped[1];
        final isMatch = a != b && g.cards[a] == g.cards[b] && g.cards[a] != kJokerCard;
        final scores = Map<String, int>.from(g.scores);
        final matched = [
          ...g.matched
        ];
        var turn = g.turn;
        if (isMatch) {
          matched.addAll([
            a,
            b
          ]);
          scores[g.turn] = (scores[g.turn] ?? 0) + 1; // a match scores a point and keeps the turn
        } else {
          turn = g.other(g.turn);
        }
        final done = matched.length >= g.cards.where((c) => c != kJokerCard).length; // all pairs found
        final out = <String, dynamic>{
          'flipped': <int>[],
          'resolveAt': 0,
          'matched': matched,
          'scores': scores,
          'turn': done ? '' : turn,
        };
        if (done) {
          final sh = scores[g.host] ?? 0, sg = scores[g.guest] ?? 0;
          out['status'] = 'finished';
          out['draw'] = sh == sg;
          out['winner'] = sh == sg ? '' : (sh > sg ? g.host : g.guest);
        }
        return out;
      });

  Future<String?> playAgain(String id) => _txn(id, (g, me) {
        if (g.status != 'finished') throw _GameErr('The game is not finished yet.');
        final starter = g.round.isEven ? g.host : g.guest; // alternate who starts
        return {
          'status': 'active',
          'turn': starter,
          'winner': '',
          'draw': false,
          'board': g.isXox ? List<String>.filled(9, '') : <String>[],
          'cards': g.isXox ? <String>[] : _shuffledCards(),
          'matched': <int>[],
          'flipped': <int>[],
          'resolveAt': 0,
          'scores': {
            g.host: 0,
            g.guest: 0
          },
          'round': g.round + 1,
        };
      });

  /// Leaving a running game counts as a forfeit.
  Future<String?> leaveGame(String id) => _txn(id, (g, me) {
        if (g.status == 'active') {
          return {
            'status': 'abandoned',
            'winner': g.other(me),
            'turn': ''
          };
        }
        if (g.status == 'invited') {
          return {
            'status': 'cancelled'
          };
        }
        throw _GameErr('');
      });

  /// The opponent has been silent for [kIdleLimit] on their turn.
  Future<String?> claimTimeout(String id) => _txn(id, (g, me) {
        if (g.status != 'active' || g.turn == me) throw _GameErr('');
        if (_now() - g.updated < kIdleLimit.inMilliseconds) throw _GameErr('Give your opponent a little more time.');
        return {
          'status': 'abandoned',
          'winner': me,
          'turn': ''
        };
      });

  // ------------------------- message deletion -------------------------
  /// "Delete for me": hides the messages only in my chat view.
  Future<String?> deleteForMe(List<ChatMessage> msgs) async {
    final me = store.me.username;
    try {
      for (var i = 0; i < msgs.length; i += 400) {
        final b = _db.batch();
        for (final m in msgs.skip(i).take(400)) {
          if (m.id.isEmpty) continue;
          b.update(_db.collection('messages').doc(m.id), {
            'deletedFor': FieldValue.arrayUnion([
              me
            ])
          });
        }
        await b.commit();
      }
      return null;
    } catch (e, s) {
      reportError(e, s, where: 'delete for me');
      return 'Could not delete. Please try again.';
    }
  }

  /// Only the sender can delete for everyone, within 48 hours (by the in-app clock).
  bool canDeleteForEveryone(List<ChatMessage> msgs) {
    final me = store.me.username;
    final cut = clock.now.subtract(kDeleteForEveryoneWindow);
    return msgs.isNotEmpty && msgs.every((m) => m.from == me && m.time.isAfter(cut));
  }

  Future<String?> deleteForEveryone(List<ChatMessage> msgs) async {
    if (!canDeleteForEveryone(msgs)) return 'You can only delete your own messages from the last 48 hours for everyone.';
    try {
      for (var i = 0; i < msgs.length; i += 400) {
        final b = _db.batch();
        for (final m in msgs.skip(i).take(400)) {
          if (m.id.isNotEmpty) b.delete(_db.collection('messages').doc(m.id));
        }
        await b.commit();
      }
      return null;
    } catch (e, s) {
      reportError(e, s, where: 'delete for everyone');
      return 'Could not delete. Please try again.';
    }
  }

  Future<String?> deleteRoomForMe(List<RoomMessage> msgs) async {
    final me = store.me.username;
    try {
      final b = _db.batch();
      for (final m in msgs.take(400)) {
        if (m.id.isNotEmpty) {
          b.update(_db.collection('roomMessages').doc(m.id), {
            'deletedFor': FieldValue.arrayUnion([
              me
            ])
          });
        }
      }
      await b.commit();
      return null;
    } catch (e, s) {
      reportError(e, s, where: 'room delete for me');
      return 'Could not delete. Please try again.';
    }
  }

  /// In a room the sender or the Room Admin can delete for everyone.
  bool canDeleteRoomForEveryone(Room r, List<RoomMessage> msgs) {
    final me = store.me.username;
    return msgs.isNotEmpty && (r.admin == me || msgs.every((m) => m.from == me));
  }

  Future<String?> deleteRoomForEveryone(Room r, List<RoomMessage> msgs) async {
    if (!canDeleteRoomForEveryone(r, msgs)) return 'You can only delete your own messages for everyone.';
    try {
      final b = _db.batch();
      for (final m in msgs.take(400)) {
        if (m.id.isNotEmpty) b.delete(_db.collection('roomMessages').doc(m.id));
      }
      await b.commit();
      return null;
    } catch (e, s) {
      reportError(e, s, where: 'room delete for everyone');
      return 'Could not delete. Please try again.';
    }
  }
}
