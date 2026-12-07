part of 'store.dart';

/// Blocking, friends and requests, search, chat, rooms, notifications and activity.
mixin _SocialPart on _StoreBase {
  // ---------------- Blocking & messaging ----------------
  bool amBlockedBy(AppUser u) => u.blocked.contains(me.username);
  bool haveBlocked(String username) => me.blocked.contains(username);

  /// Nobody can contact a blocked person, a person who blocked us, or a disabled account.
  bool canContact(AppUser u) => !isHidden(u.username) && !haveBlocked(u.username) && !amBlockedBy(u);

  /// Friends can send each other cards (game invitations, story reactions).
  bool canMessage(AppUser u) => canContact(u) && isFriend(u.username);

  /// FREE-TEXT chat: friends, not blocked, and BOTH people 18 or older.
  bool canChat(AppUser u) => canMessage(u) && !iAmMinor && !isMinorUser(u);

  /// Is this chat line allowed to be seen? Free text is hidden when either person is under 18.
  bool _msgShown(ChatMessage m, String other) {
    if (m.kind != 'text') return true;
    final o = users[other];
    return !iAmMinor && !(o != null && isMinorUser(o));
  }

  /// The conversation is open between friends only.
  bool chatVisible(String other) {
    final u = users[other];
    if (u == null || other == me.username) return false;
    return isFriend(other) && canContact(u);
  }

  /// Everybody I have a conversation with.
  List<AppUser> get chatPartners {
    final names = <String>{};
    for (final m in messages) {
      names.add(m.from == me.username ? m.to : m.from);
    }
    for (final w in wishes) {
      names.add(w.from == me.username ? w.to : w.from);
    }
    for (final g in gifts) {
      names.add(g.from == me.username ? g.to : g.from);
    }
    names.remove(me.username);
    return names.where(chatVisible).map((n) => users[n]).whereType<AppUser>().toList();
  }

  /// Blocking also ends the friendship and stops all requests / automated wishes.
  void blockUser(String username) {
    me.blocked.add(username);
    friendships.forget(me.username, username);
    me.friends.remove(username);
    users[username]?.friends.remove(me.username);
    me.notifyBirthdays.remove(username);
    NotificationService.instance.cancelBirthday(username);
    requests.removeWhere((r) => (r.from == username && r.to == me.username) || (r.from == me.username && r.to == username));
    _deleteRequestDocs(username, me.username);
    _deleteRequestDocs(me.username, username);
    _autoOut.remove(username);
    _fire(
        _db.collection('autoWishes').doc('${me.username}__$username').set({
          'sender': me.username,
          'recipient': username,
          'enabled': false
        }, SetOptions(merge: true)),
        'block: my schedule');
    _fire(
        _db.collection('autoWishes').doc('${username}__${me.username}').update({
          'enabled': false
        }),
        'block: their schedule');
    _patchMe({
      'blocked': FieldValue.arrayUnion([
        username
      ]),
      'friends': FieldValue.arrayRemove([
        username
      ]),
      'notifyBirthdays': FieldValue.arrayRemove([
        username
      ]),
    });
    _fire(
        _db.collection('users').doc(username).update({
          'friends': FieldValue.arrayRemove([
            me.username
          ])
        }),
        'block: their friends');
    notifyListeners();
  }

  void unblockUser(String username) {
    me.blocked.remove(username);
    _patchMe({
      'blocked': FieldValue.arrayRemove([
        username
      ])
    });
    notifyListeners();
  }

  List<AppUser> get blockedUsers => me.blocked.map((u) => users[u]).whereType<AppUser>().toList();

  void reportUser(String username, String reason) {
    final r = ReportRecord(by: me.username, against: username, reason: reason, time: clock.nowStamp);
    reports.add(r);
    _fire(_db.collection('reports').add(r.toJson()), 'report user');
    notifyListeners();
  }

  // ---------------- Friends & privacy ----------------
  bool isFriend(String u) => me.friends.contains(u);

  List<AppUser> get friends => me.friends.map((u) => users[u]).whereType<AppUser>().toList();

  // Birthdays are visible to everyone.
  bool birthdayVisible(AppUser u) => true;

  /// A person who blocked you cannot be viewed.
  bool canSeeProfile(AppUser u) => u.username == me.username || !amBlockedBy(u);

  /// Is it [u]'s birthday right now in THEIR time zone (server time)?
  bool isBirthdayToday(AppUser u) {
    final w = clock.wall(u.tzMin ?? clock.deviceOffsetMinutes);
    var d = u.dob.day;
    final leap = (w.year % 4 == 0 && w.year % 100 != 0) || w.year % 400 == 0;
    if (u.dob.month == 2 && d == 29 && !leap) d = 28;
    return w.month == u.dob.month && w.day == d;
  }

  List<AppUser> get todaysBirthdays => friends.where((u) => birthdayVisible(u) && isBirthdayToday(u)).toList();

  List<AppUser> upcomingBirthdays({int within = 366}) {
    final l = friends.where((u) {
      final d = daysUntil(u.dob);
      return birthdayVisible(u) && d > 0 && d <= within;
    }).toList();
    l.sort((a, b) => daysUntil(a.dob).compareTo(daysUntil(b.dob)));
    return l;
  }

  // ---------------- search ----------------
  /// Accounts under 18 are found only by their FULL username or FULL User ID.
  bool _findable(AppUser u, String s) => !isMinorUser(u) || u.username == s || '${u.userId}' == s;

  /// How well [u] matches the typed text: 0 exact (username or ID) · 1 username starts with · 2 name starts with · 3 contains · 9 no match.
  int _searchScore(AppUser u, String s) {
    final un = u.username, nm = u.name.toLowerCase();
    if (un == s || '${u.userId}' == s) return 0;
    if (un.startsWith(s)) return 1;
    if (nm.startsWith(s)) return 2;
    if (un.contains(s) || nm.contains(s)) return 3;
    return 9;
  }

  /// Matches appear AS YOU TYPE from the people the app already knows (friends first),
  /// and the server adds the rest a moment later (by username, name and User ID).
  List<AppUser> searchUsers(String q) {
    final s = q.trim().toLowerCase().replaceAll('@', '');
    if (s.isEmpty) return const [];
    if (!_searchCache.containsKey(s) && _searchTimerFor != s) {
      _searchTimerFor = s;
      _searchTimer?.cancel();
      _searchTimer = Timer(const Duration(milliseconds: 400), () => _runSearch(s));
    }
    final seen = <String>{};
    final out = <({
      AppUser u,
      int score
    })>[];
    void add(AppUser u) {
      if (u.username == me.username || !seen.add(u.username)) return;
      if (!canContact(u) || !_findable(u, s) || profileLock.gate(u, s) == Gate.hidden) return;
      final sc = _searchScore(u, s);
      if (sc < 9) {
        out.add((
          u: u,
          score: sc
        ));
      }
    }

    for (final u in users.values.toList()) {
      add(u);
    }
    for (final n in _searchCache[s] ?? const <String>[]) {
      final u = users[n];
      if (u != null) add(u);
    }
    out.sort((a, b) {
      final c = a.score.compareTo(b.score);
      if (c != 0) return c;
      final fa = isFriend(a.u.username) ? 0 : 1, fb = isFriend(b.u.username) ? 0 : 1;
      if (fa != fb) return fa.compareTo(fb);
      return a.u.name.toLowerCase().compareTo(b.u.name.toLowerCase());
    });
    return [
      for (final e in out.take(30)) e.u
    ];
  }

  Future<void> _runSearch(String s) async {
    final found = <String>{};
    final col = _db.collection('users');
    // each part runs on its own: one failing part never loses the others
    Future<void> run(String label, Future<QuerySnapshot<Map<String, dynamic>>> Function() f) async {
      try {
        final r = await f();
        for (final d in r.docs) {
          _put(AppUser.fromJson(d.data()));
          found.add(d.id);
        }
      } catch (e, st) {
        _log('search ($label)', e, st);
      }
    }

    if (RegExp(r'^\d{1,9}$').hasMatch(s)) {
      await run('user id', () => col.where('userId', isEqualTo: int.parse(s)).limit(5).get());
    }
    await run('username', () => col.where(FieldPath.documentId, isGreaterThanOrEqualTo: s).where(FieldPath.documentId, isLessThan: '$s\uf8ff').limit(20).get());
    await run('name', () => col.where('nameLower', isGreaterThanOrEqualTo: s).where('nameLower', isLessThan: '$s\uf8ff').limit(20).get());
    _searchCache[s] = found.toList();
    notifyListeners();
  }

  // ---------------- friend requests ----------------
  bool hasOutgoing(String to) => requests.any((r) => r.from == me.username && r.to == to);
  bool hasIncoming(String from) => requests.any((r) => r.from == from && r.to == me.username);
  List<AppUser> get incoming => requests.where((r) => r.to == me.username).map((r) => users[r.from]).whereType<AppUser>().toList();
  List<AppUser> get outgoing => requests.where((r) => r.from == me.username).map((r) => users[r.to]).whereType<AppUser>().toList();

  /// A friend request has the fixed id "from__to".
  Future<void> _deleteRequestDocs(String from, String to) async {
    try {
      await _db.collection('requests').doc('${from}__$to').delete();
    } catch (e, s) {
      _log('delete request', e, s);
    }
  }

  /// Friendship is only ever created through explicit acceptance.
  Future<String?> sendRequest(String to) async {
    final t = users[to];
    if (t == null) return 'User not found.';
    if (!canContact(t)) return 'You cannot contact this user.';
    if (to == me.username) return 'You cannot add yourself.';
    if (hasOutgoing(to)) return 'Friend request already sent.';
    if (hasIncoming(to)) {
      acceptRequest(to);
      return null;
    }
    try {
      await _db.collection('requests').doc('${me.username}__$to').set({
        ...FriendRequest(me.username, to).toJson(),
        'participantUids': [
          me.authUid,
          t.authUid
        ],
      });
    } catch (e, s) {
      _log('send request', e, s);
      return 'Could not send the request. Please try again.';
    }
    daily.complete('friend'); // Daily task: Send a Friend Request
    _notify(to, 'Friends', 'Friend Request received', '${me.name} sent you a friend request.');
    return null;
  }

  void cancelRequest(String to) {
    requests.removeWhere((r) => r.from == me.username && r.to == to);
    _deleteRequestDocs(me.username, to);
    notifyListeners();
  }

  void acceptRequest(String from) => _accept(from, me.username);

  void rejectRequest(String from) {
    requests.removeWhere((r) => r.from == from && r.to == me.username);
    _deleteRequestDocs(from, me.username);
    notifyListeners();
  }

  /// Friendship exists only after the RECEIVER accepts. Both friend lists are
  /// saved first; only then is the request deleted.
  Future<void> _accept(String a, String b) async {
    final ua = users[a] ?? await fetchUser(a);
    final ub = users[b] ?? await fetchUser(b);
    if (ua == null || ub == null) return; // keep the request, try again later
    try {
      await _db.collection('users').doc(a).update({
        'friends': FieldValue.arrayUnion([
          b
        ])
      });
      await _db.collection('users').doc(b).update({
        'friends': FieldValue.arrayUnion([
          a
        ])
      });
    } catch (e, s) {
      _log('accept request', e, s);
      return;
    }
    ua.friends.add(b);
    ub.friends.add(a);
    await friendships.record(a: a, aUid: ua.authUid, b: b, bUid: ub.authUid);
    requests.removeWhere((r) => r.from == a && r.to == b);
    await _deleteRequestDocs(a, b);
    _notify(a, 'Friends', 'Friend Request accepted', '${ub.name} accepted your friend request.');
    _act(a, ActKind.friend, '${ub.name} is now your friend', ub.name);
    _act(b, ActKind.friend, '${ua.name} is now your friend', ua.name);
    notifyListeners();
  }

  void removeFriend(String u) {
    me.friends.remove(u);
    friendships.forget(me.username, u);
    users[u]?.friends.remove(me.username);
    me.notifyBirthdays.remove(u);
    NotificationService.instance.cancelBirthday(u);
    _patchMe({
      'friends': FieldValue.arrayRemove([
        u
      ]),
      'notifyBirthdays': FieldValue.arrayRemove([
        u
      ]),
    });
    _fire(
        _db.collection('users').doc(u).update({
          'friends': FieldValue.arrayRemove([
            me.username
          ])
        }),
        'remove friend');
    _notify(u, 'Friends', 'Friend removed', '${me.name} removed you from their friends.');
    notifyListeners();
  }

  // ---------------- Birthday OS notifications ----------------
  bool notifiesBirthday(String username) => me.notifyBirthdays.contains(username);

  /// Friends the current user pressed "Notify me" for (Reminders screen).
  List<AppUser> get reminderFriends {
    final l = me.notifyBirthdays.map((u) => users[u]).whereType<AppUser>().toList();
    l.sort((a, b) => daysUntil(a.dob).compareTo(daysUntil(b.dob)));
    return l;
  }

  Future<bool> toggleBirthdayNotify(AppUser friend) async {
    final on = !notifiesBirthday(friend.username);
    if (on) {
      me.notifyBirthdays.add(friend.username);
      await NotificationService.instance.scheduleBirthday(friend);
    } else {
      me.notifyBirthdays.remove(friend.username);
      await NotificationService.instance.cancelBirthday(friend.username);
    }
    _patchMe({
      'notifyBirthdays': on
          ? FieldValue.arrayUnion([
              friend.username
            ])
          : FieldValue.arrayRemove([
              friend.username
            ]),
    });
    notifyListeners();
    return on;
  }

  void _reconcileBirthdayNotifications() {
    for (final username in me.notifyBirthdays) {
      final f = users[username];
      if (f != null) NotificationService.instance.scheduleBirthday(f);
    }
  }

  // ---------------- Chat ----------------
  List<ChatMessage> thread(String other) {
    final l = messages.where((m) => ((m.from == me.username && m.to == other) || (m.from == other && m.to == me.username)) && !m.deletedFor.contains(me.username) && _msgShown(m, other)).toList();
    l.sort((a, b) => a.time.compareTo(b.time));
    return l;
  }

  /// Chat messages plus the Wishes and Gifts the two people exchanged — shown
  /// (as highlighted cards) between friends. Oldest first.
  List<ChatEntry> chatEntries(String other) {
    final out = <ChatEntry>[
      for (final m in thread(other)) ChatEntry.message(m)
    ];
    if (chatVisible(other)) {
      bool pair(String a, String b) => (a == me.username && b == other) || (a == other && b == me.username);
      for (final w in wishes) {
        if (pair(w.from, w.to)) out.add(ChatEntry.wish(w));
      }
      for (final g in gifts) {
        if (pair(g.from, g.to)) out.add(ChatEntry.gift(g));
      }
    }
    out.removeWhere((e) => e.msg == null && hiddenItems.isHidden(entryKey(e))); // cards the player removed
    out.sort((a, b) => a.time.compareTo(b.time));
    return out;
  }

  int unreadFrom(String other) => messages.where((m) => m.from == other && m.to == me.username && !m.read && !m.deletedFor.contains(me.username) && _msgShown(m, other)).length;
  int get unreadMessages => messages.where((m) => m.to == me.username && !m.read && !m.deletedFor.contains(me.username) && _msgShown(m, m.from)).length;

  void markRead(String other) {
    final ids = <String>[];
    for (final m in messages) {
      if (m.from == other && m.to == me.username && !m.read && m.id.isNotEmpty) {
        m.read = true;
        ids.add(m.id);
      }
    }
    if (ids.isEmpty) return;
    notifyListeners();
    final batch = _db.batch();
    for (final id in ids.take(400)) {
      batch.update(_db.collection('messages').doc(id), {
        'read': true
      });
    }
    _fire(batch.commit(), 'mark read');
  }

  Future<String?> sendMessage(String to, String text, {String kind = 'text', String refId = ''}) async {
    final t = users[to];
    final s = filterBadWords(cleanText(text, max: 1000));
    if (t == null || s.isEmpty) return 'Type a message first.';
    if (!canContact(t)) return 'You cannot contact this user.';
    if (!canMessage(t)) return '${t.name} only accepts messages from friends.';
    // free text needs two adults; cards (game / story / reaction) are fine between friends
    if (kind == 'text' && !canChat(t)) return kMinorChatMessage;
    if (msgGuard.blocked) return 'You are sending messages too fast. Please slow down.';
    await msgGuard.hit();
    final m = ChatMessage(from: me.username, to: to, text: s, time: clock.nowStamp, kind: kind, refId: refId);
    try {
      await _db.collection('messages').add({
        ...m.toJson(),
        'participantUids': [
          me.authUid,
          t.authUid
        ],
      });
    } catch (e, st) {
      _log('send message', e, st);
      return 'Could not send the message. Please try again.';
    }
    if (kind == 'story') {
      _notify(to, 'Stories', 'You were mentioned in a story', '${me.name} mentioned you in their story', ref: refId);
    } else if (kind == 'game') {
      _notify(to, 'Games', 'Game invitation', '${me.name} invited you to play a game', ref: refId);
    } else {
      // the text of a private message is NOT copied into a notification
      _notify(to, 'Chat', 'New message', '${me.name} sent you a message 💬', ref: me.username);
      _markTask('chat');
      daily.complete('chat');
    }
    notifyListeners();
    return null;
  }

  // ---------------- Rooms (accounts under 18 have none) ----------------
  /// Rooms matching the text: my rooms, public rooms, or any room by its exact 5-digit number.
  List<Room> searchRooms(String q) {
    if (iAmMinor) return const [];
    final s = q.trim().toLowerCase().replaceAll('#', '');
    _loadRoomsFor(s);
    final mine = me.username;
    return rooms.where((r) {
      if (r.isPrivate && !r.members.contains(mine) && r.roomNumber != s) return false;
      if (s.isEmpty) return true;
      return r.name.toLowerCase().contains(s) || r.roomNumber.contains(s);
    }).toList();
  }

  Future<void> _loadRoomsFor(String s) async {
    try {
      if (RegExp(r'^\d{5}$').hasMatch(s)) {
        if (!_roomQueried.add('n$s')) return;
        final q = await _db.collection('rooms').where('roomNumber', isEqualTo: s).limit(3).get();
        for (final d in q.docs) {
          final r = Room.fromJson(d.data());
          _foundRooms[r.id] = r;
        }
      } else {
        final now = clock.nowUtc;
        if (_publicRoomsAt != null && now.difference(_publicRoomsAt!) < const Duration(minutes: 5)) return;
        _publicRoomsAt = now;
        final q = await _db.collection('rooms').where('isPrivate', isEqualTo: false).limit(50).get();
        for (final d in q.docs) {
          final r = Room.fromJson(d.data());
          _foundRooms[r.id] = r;
        }
      }
      _rebuildRooms();
      notifyListeners();
    } catch (e, st) {
      _log('room search', e, st);
    }
  }

  /// Room messages are only downloaded for a room that is open on screen.
  void watchRoom(String id) {
    if (iAmMinor || _roomWatch.containsKey(id)) return;
    _roomWatch[id] = _watch(_db.collection('roomMessages').where('roomId', isEqualTo: id), (snap) {
      roomMessages.removeWhere((m) => m.roomId == id);
      roomMessages.addAll(snap.docs.map((d) => RoomMessage.fromJson(d.data(), d.id)));
      notifyListeners();
    });
  }

  void unwatchRoom(String id) {
    _roomWatch.remove(id)?.cancel();
    roomMessages.removeWhere((m) => m.roomId == id);
  }

  Future<String> _newRoomNumber() async {
    final rnd = Random.secure();
    for (var i = 0; i < 30; i++) {
      final n = (10000 + rnd.nextInt(90000)).toString();
      final clash = await _db.collection('rooms').where('roomNumber', isEqualTo: n).limit(1).get();
      if (clash.docs.isEmpty) return n;
    }
    return (10000 + rnd.nextInt(90000)).toString();
  }

  Future<String?> createRoom(String name, {String bio = '', String emoji = '🎈', bool isPrivate = false}) async {
    if (iAmMinor) return kMinorRoomMessage;
    final n = cleanText(name, max: 40);
    if (n.length < 3) return 'Room name must be at least 3 characters.';
    final id = _db.collection('rooms').doc().id;
    final r = Room(
      id: id,
      name: n,
      bio: cleanText(bio, max: 200),
      emoji: emoji,
      admin: me.username,
      members: [
        me.username
      ],
      isPrivate: isPrivate,
      roomNumber: await _newRoomNumber(),
    );
    try {
      await _db.collection('rooms').doc(id).set(r.toJson());
    } catch (e, s) {
      _log('create room', e, s);
      return 'Could not create the room. Please try again.';
    }
    return null;
  }

  /// Only the fields that were given are written.
  Future<String?> updateRoom(Room r, {String? name, String? bio, String? emoji, bool? adminsOnly, int? color}) async {
    if (r.admin != me.username) return 'Only the Room Admin can edit the room.';
    final patch = <String, dynamic>{};
    if (name != null) {
      final n = cleanText(name, max: 40);
      if (n.length < 3) return 'Room name must be at least 3 characters.';
      r.name = n;
      patch['name'] = n;
    }
    if (bio != null) {
      r.bio = cleanText(bio, max: 200);
      patch['bio'] = r.bio;
    }
    if (emoji != null) {
      r.emoji = emoji;
      patch['emoji'] = emoji;
    }
    if (adminsOnly != null) {
      r.adminsOnly = adminsOnly;
      patch['adminsOnly'] = adminsOnly;
    }
    if (color != null) {
      r.color = color;
      patch['color'] = color;
    }
    if (patch.isNotEmpty) _fire(_db.collection('rooms').doc(r.id).update(patch), 'update room');
    notifyListeners();
    return null;
  }

  /// Public rooms: anyone (18+) can join straight away.
  Future<String?> joinPublicRoom(Room r) async {
    if (iAmMinor) return kMinorRoomMessage;
    if (r.isPrivate) return 'This is a private room — send a join request instead.';
    if (r.members.contains(me.username)) return 'You are already in this room.';
    try {
      await _db.collection('rooms').doc(r.id).update({
        'members': FieldValue.arrayUnion([
          me.username
        ])
      });
    } catch (e, s) {
      _log('join room', e, s);
      return 'Could not join. Please try again.';
    }
    r.members.add(me.username);
    notifyListeners();
    return null;
  }

  /// Private rooms: ask the Room Admin for permission.
  Future<String?> requestToJoin(Room r) async {
    if (iAmMinor) return kMinorRoomMessage;
    if (r.members.contains(me.username)) return 'You are already in this room.';
    if (r.joinRequests.contains(me.username)) return 'Your join request is already pending.';
    try {
      await _db.collection('rooms').doc(r.id).update({
        'joinRequests': FieldValue.arrayUnion([
          me.username
        ])
      });
    } catch (e, s) {
      _log('room request', e, s);
      return 'Could not send the request. Please try again.';
    }
    r.joinRequests.add(me.username);
    _notify(r.admin, 'Events', 'Room join request', '${me.name} (@${me.username}) wants to join "${r.name}".');
    notifyListeners();
    return null;
  }

  Future<void> cancelJoinRequest(Room r) async {
    r.joinRequests.remove(me.username);
    _fire(
        _db.collection('rooms').doc(r.id).update({
          'joinRequests': FieldValue.arrayRemove([
            me.username
          ])
        }),
        'cancel room request');
    notifyListeners();
  }

  Future<void> acceptJoinRequest(Room r, String username) async {
    if (r.admin != me.username) return;
    final u = users[username];
    if (u != null && isMinorUser(u)) return; // nobody under 18 joins a room
    r.joinRequests.remove(username);
    if (!r.members.contains(username)) r.members.add(username);
    _fire(
      _db.collection('rooms').doc(r.id).update({
        'joinRequests': FieldValue.arrayRemove([
          username
        ]),
        'members': FieldValue.arrayUnion([
          username
        ]),
      }),
      'accept room request',
    );
    _notify(username, 'Events', 'Join request accepted', 'You can now chat in "${r.name}". 🎉');
    notifyListeners();
  }

  Future<void> rejectJoinRequest(Room r, String username) async {
    if (r.admin != me.username) return;
    r.joinRequests.remove(username);
    _fire(
        _db.collection('rooms').doc(r.id).update({
          'joinRequests': FieldValue.arrayRemove([
            username
          ])
        }),
        'reject room request');
    _notify(username, 'Events', 'Join request declined', 'The admin of "${r.name}" declined your request.');
    notifyListeners();
  }

  List<RoomMessage> roomThread(String id) {
    final l = roomMessages.where((m) => m.roomId == id && !m.deletedFor.contains(me.username)).toList();
    l.sort((a, b) => a.time.compareTo(b.time));
    return l;
  }

  Future<String?> sendRoomMessage(Room r, String text) async {
    if (iAmMinor) return kMinorRoomMessage;
    final s = filterBadWords(cleanText(text, max: 1000));
    if (s.isEmpty) return 'Type a message first.';
    if (!r.members.contains(me.username)) return 'Only room members can chat.';
    if (r.adminsOnly && r.admin != me.username) {
      return 'Only the Room Admin can send messages right now.';
    }
    if (msgGuard.blocked) return 'You are sending messages too fast. Please slow down.';
    await msgGuard.hit();
    final m = RoomMessage(roomId: r.id, from: me.username, text: s, time: clock.nowStamp);
    try {
      await _db.collection('roomMessages').add(m.toJson());
    } catch (e, st) {
      _log('room message', e, st);
      return 'Could not send the message. Please try again.';
    }
    return null;
  }

  Future<String?> addMember(Room r, String username) async {
    if (r.admin != me.username) return 'Only the Room Admin can add users.';
    final t = await fetchUser(username.trim().toLowerCase());
    if (t == null) return 'No registered user with that username.';
    if (isMinorUser(t)) return 'This user is under $kAdultAge and cannot be added to a room.';
    if (r.members.contains(t.username)) return '${t.name} is already in the room.';
    r.members.add(t.username);
    r.joinRequests.remove(t.username);
    _fire(
      _db.collection('rooms').doc(r.id).update({
        'members': FieldValue.arrayUnion([
          t.username
        ]),
        'joinRequests': FieldValue.arrayRemove([
          t.username
        ]),
      }),
      'add room member',
    );
    _notify(t.username, 'Events', 'Added to a Wish Room', '${me.name} added you to "${r.name}".');
    notifyListeners();
    return null;
  }

  void removeMember(Room r, String username) {
    if (r.admin != me.username || username == r.admin) return;
    r.members.remove(username);
    _fire(
        _db.collection('rooms').doc(r.id).update({
          'members': FieldValue.arrayRemove([
            username
          ])
        }),
        'remove room member');
    notifyListeners();
  }

  void leaveRoom(Room r) {
    r.members.remove(me.username);
    _fire(
        _db.collection('rooms').doc(r.id).update({
          'members': FieldValue.arrayRemove([
            me.username
          ])
        }),
        'leave room');
    notifyListeners();
  }

  /// The messages are deleted FIRST (the rules need the room to still exist), then the room.
  void deleteRoom(Room r) {
    if (r.admin != me.username) return;
    rooms.remove(r);
    _myRooms.removeWhere((x) => x.id == r.id);
    _foundRooms.remove(r.id);
    roomMessages.removeWhere((m) => m.roomId == r.id);
    notifyListeners();
    _fire(() async {
      await _deleteQuery(_db.collection('roomMessages').where('roomId', isEqualTo: r.id));
      await _db.collection('rooms').doc(r.id).delete();
    }(), 'delete room');
  }

  // ---------------- Notifications & activity ----------------
  List<AppNotification> get myNotifications => notifications.where((n) => n.to == me.username).toList()..sort((a, b) => b.time.compareTo(a.time));
  int get unreadNotifications => notifications.where((n) => n.to == me.username && !n.read).length;

  void markAllNotificationsRead() {
    for (final n in notifications) {
      if (n.to == me.username) n.read = true;
    }
    notifyListeners();
    _fire(
      _db.collection('notifications').where('to', isEqualTo: me.username).where('read', isEqualTo: false).get().then((snap) {
        final batch = _db.batch();
        for (final d in snap.docs) {
          batch.update(d.reference, {
            'read': true
          });
        }
        return batch.commit();
      }),
      'mark all notifications read',
    );
  }

  void readNotification(AppNotification n) {
    n.read = true;
    notifyListeners();
    final raw = n.rawTime.isNotEmpty ? n.rawTime : n.time.toIso8601String();
    _fire(
      _db.collection('notifications').where('to', isEqualTo: n.to).where('title', isEqualTo: n.title).where('time', isEqualTo: raw).get().then((snap) {
        for (final d in snap.docs) {
          d.reference.update({
            'read': true
          });
        }
      }),
      'read notification',
    );
  }

  Future<void> deleteNotifications(List<AppNotification> list) async {
    for (final n in list) {
      notifications.remove(n);
      final raw = n.rawTime.isNotEmpty ? n.rawTime : n.time.toIso8601String();
      final snap = await _db.collection('notifications').where('to', isEqualTo: n.to).where('title', isEqualTo: n.title).where('time', isEqualTo: raw).get();
      for (final d in snap.docs) {
        await d.reference.delete();
      }
    }
    notifyListeners();
  }

  Future<void> deleteActivities(List<ActivityItem> list) async {
    for (final a in list) {
      activity.remove(a);
      final raw = a.rawTime.isNotEmpty ? a.rawTime : a.time.toIso8601String();
      final snap = await _db.collection('activity').where('owner', isEqualTo: a.owner).where('time', isEqualTo: raw).get();
      for (final d in snap.docs) {
        await d.reference.delete();
      }
    }
    notifyListeners();
  }

  List<ActivityItem> get myActivity => activity.where((a) => a.owner == me.username).toList()..sort((a, b) => b.time.compareTo(a.time));

  void _notify(String to, String cat, String title, String body, {String? ref}) {
    if (user == null) return;
    // a person who turned notifications off gets none (reward notes are kept for their History)
    final target = users[to];
    if (target != null && !target.notificationsOn && cat != 'Rewards') return;
    final n = AppNotification(to: to, category: cat, title: title, body: body, time: clock.nowStamp, ref: ref ?? '');
    _fire(
        _db.collection('notifications').add({
          ...n.toJson(),
          'by': me.username
        }),
        'notification');
  }

  void _act(String owner, ActKind k, String text, String other) {
    if (user == null) return;
    final a = ActivityItem(owner: owner, kind: k, text: text, other: other, time: clock.nowStamp);
    _fire(
        _db.collection('activity').add({
          ...a.toJson(),
          'by': me.username
        }),
        'activity');
  }
}
