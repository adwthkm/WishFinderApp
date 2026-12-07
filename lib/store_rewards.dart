part of 'store.dart';

/// Wishes, gifts, ranking and seasons, milestones, automated wishes, login streak and daily counters.
mixin _RewardsPart on _SocialPart {
  // ---------------- Global Ranking & seasons ----------------
  /// A season ends on the last day of the month at 10:00 UTC — the same moment
  /// for everyone. The old counter's final score is archived (with the moment
  /// it was reached) so the reward can still be paid, and a new counter starts.
  /// The CALLER saves the changed fields.
  void _ensureSeason(AppUser u) {
    final key = currentSeasonKey();
    if (u.seasonMonth != key) {
      final mine = user != null && u.username == user!.username;
      if (mine && u.seasonWishes > 0 && u.seasonMonth.isNotEmpty) {
        _fire(
          _db.collection('seasonScores').doc('${u.seasonMonth}_${u.username}').set({
            'season': u.seasonMonth,
            'username': u.username,
            'wishes': u.seasonWishes,
            'reached': u.wishesAt,
            'time': clock.nowStamp.toIso8601String(),
          }),
          'season archive',
        );
      }
      u.seasonMonth = key;
      u.seasonWishes = 0;
    }
  }

  /// Fires at the exact end of the running season (plus a random 0–5 minute
  /// spread). Every phone archives and resets ITS OWN counter; only the main
  /// admin's phone pays the rewards.
  void _scheduleSeasonEnd() {
    _seasonTimer?.cancel();
    if (user == null) return;
    final wait = seasonTimeLeft() + Duration(seconds: 2 + Random().nextInt(300));
    _seasonTimer = Timer(wait, () async {
      if (user == null) return;
      try {
        final before = me.toJson();
        _ensureSeason(me); // archive the final score, start the new season
        _patchMe(_diff(before, me.toJson()));
        _rankCache.clear();
        _posCache.clear();
        notifyListeners();
        await seasonRewards.run();
      } catch (e, s) {
        _log('season end', e, s);
      }
      _scheduleSeasonEnd();
    });
  }

  /// Adds Wishes and remembers WHEN the new number was reached (the tie-break).
  void _addWishes(AppUser u, int n) {
    _ensureSeason(u);
    u.wishes += n;
    u.seasonWishes += n;
    if (n > 0) u.wishesAt = clock.nowUtc.millisecondsSinceEpoch;
  }

  /// More Wishes first; on a tie the player who reached the number EARLIER first.
  int _cmpRank(AppUser a, AppUser b, bool season) {
    final sa = season ? a.seasonWishes : a.wishes;
    final sb = season ? b.seasonWishes : b.wishes;
    final c = sb.compareTo(sa);
    if (c != 0) return c;
    final r = a.wishesAt.compareTo(b.wishesAt); // earlier (smaller) first; unknown (0) counts as earliest
    if (r != 0) return r;
    return a.username.compareTo(b.username);
  }

  // ---- ranking (top 50, refreshed every 10 minutes) ----
  /// Users with 0 Wishes are not ranked. Ties: who reached the number first.
  List<AppUser> globalRanking({required bool season, String? country, int limit = kRankingSize}) {
    final key = '${season ? 's' : 'c'}|${country ?? ''}';
    final c = _rankCache[key];
    if ((c == null || clock.nowUtc.difference(c.at) > const Duration(minutes: 10)) && !_rankBusy.contains(key)) {
      _fetchRanking(key, season, country);
    }
    if (c == null) return const [];
    return [
      for (final n in c.names)
        if (users[n] != null) users[n]!,
    ].take(limit).toList();
  }

  Future<void> _fetchRanking(String key, bool season, String? country) async {
    _rankBusy.add(key);
    await Future<void>.delayed(Duration.zero);
    try {
      final col = _db.collection('users');
      final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
      if (country != null && country.isNotEmpty) {
        docs = (await col.where('nationality', isEqualTo: country).limit(300).get()).docs;
      } else if (season) {
        final k = currentSeasonKey();
        docs = (await col.where('seasonRank', isGreaterThan: '$k|').where('seasonRank', isLessThan: '$k|\uf8ff').orderBy('seasonRank', descending: true).limit(kRankingSize).get()).docs;
      } else {
        docs = (await col.where('careerRank', isGreaterThanOrEqualTo: '000000001').orderBy('careerRank', descending: true).limit(kRankingSize).get()).docs;
      }
      final list = <AppUser>[];
      for (final d in docs) {
        final isMe = d.id == user?.username;
        final u = isMe ? users[d.id]! : AppUser.fromJson(d.data());
        if (!isMe) {
          if (isHidden(d.id)) continue; // disabled accounts are not ranked
          _put(u);
        }
        if (u.seasonMonth != currentSeasonKey()) {
          // someone else's old counter: show it as 0 (their own phone resets it for real)
          if (!isMe) u.seasonWishes = 0;
        }
        if ((season ? u.seasonWishes : u.wishes) > 0) list.add(u);
      }
      list.removeWhere((u) => u.authUid == kAdminUid); // the admin is never ranked
      list.sort((a, b) => _cmpRank(a, b, season));
      _rankCache[key] = (
        names: [
          for (final u in list.take(kRankingSize)) u.username
        ],
        at: clock.nowUtc
      );
      notifyListeners();
    } catch (e, s) {
      _log('ranking', e, s);
      _rankCache[key] = (
        names: const <String>[],
        at: clock.nowUtc
      );
    } finally {
      _rankBusy.remove(key);
    }
  }

  /// 1-indexed position, or 0 when not ranked (0 Wishes). Counted on the server.
  int globalPosition(AppUser u, {required bool season}) {
    if (u.authUid == kAdminUid) return 0; // the admin is never ranked
    final key = '${season ? 's' : 'c'}|${u.username}';
    final c = _posCache[key];
    // Career position is re-checked every minute so the top-five effects vanish quickly.
    if ((c == null || clock.nowUtc.difference(c.at) > Duration(minutes: season ? 10 : 1)) && !_posBusy.contains(key)) {
      _fetchPosition(key, u, season);
    }
    return c?.pos ?? 0;
  }

  Future<void> _fetchPosition(String key, AppUser u, bool season) async {
    _posBusy.add(key);
    await Future<void>.delayed(Duration.zero); // never notify while a screen is being built
    try {
      final k = currentSeasonKey();
      final w = season ? (u.seasonMonth == k ? u.seasonWishes : 0) : u.wishes;
      var pos = 0;
      if (w > 0) {
        final col = _db.collection('users');
        final mineKey = season ? u.seasonRankKey : u.careerRankKey;
        // everybody whose ranking text is higher (more Wishes, or equal Wishes reached earlier) is ahead
        final r = season ? await col.where('seasonRank', isGreaterThan: mineKey).where('seasonRank', isLessThan: '$k|\uf8ff').count().get() : await col.where('careerRank', isGreaterThan: mineKey).count().get();
        pos = (r.count ?? 0) + 1;
        // the admin does not count: if the admin is ahead, everybody moves up one place
        final a = await _db.collection('users').doc(kMainAdmin).get();
        final aj = a.data();
        if (aj != null && aj['authUid'] == kAdminUid) {
          final aKey = '${(season ? aj['seasonRank'] : aj['careerRank']) ?? ''}';
          if (aKey.compareTo(mineKey) > 0 && pos > 1) pos -= 1;
        }
      }
      final changed = _posCache[key]?.pos != pos;
      _posCache[key] = (
        pos: pos,
        at: clock.nowUtc
      );
      if (changed) notifyListeners();
    } catch (e, s) {
      _log('position', e, s);
      _posCache[key] = (
        pos: _posCache[key]?.pos ?? 0,
        at: clock.nowUtc
      );
    } finally {
      _posBusy.remove(key);
    }
  }

  // ---------------- Season rewards ----------------
  // Paid by season.dart from ONE place: the main admin's phone (with a lock).
  Future<void> _maybeDistributeSeasonRewards() => seasonRewards.run();

  // ---------------- Milestones (Wish Gallery) ----------------
  /// Collects the Coin reward of a reached milestone (once).
  int? claimMilestone(MilestoneDef d, int current) {
    if (current < d.target || me.claimedRewards.contains(d.id)) return null;
    me.claimedRewards.add(d.id);
    me.coins += d.coins;
    _patchMe({
      'claimedRewards': FieldValue.arrayUnion([
        d.id
      ]),
      'coins': FieldValue.increment(d.coins),
    });
    _notify(me.username, 'Rewards', 'Milestone: ${d.title}', '+${d.coins} Coins ${d.emoji}');
    notifyListeners();
    return d.coins;
  }

  /// Accounts made before milestones existed: raise the stored totals to what
  /// the loaded records prove.
  void _backfillTotals() {
    if (user == null) return;
    final u = me.username;
    final sent = wishes.where((w) => w.from == u).length;
    final gSent = gifts.where((g) => g.from == u).length;
    final patch = <String, dynamic>{};
    if (me.wishesSentTotal < sent) {
      patch['wishesSentTotal'] = FieldValue.increment(sent - me.wishesSentTotal);
      me.wishesSentTotal = sent;
    }
    if (me.giftsSentTotal < gSent) {
      patch['giftsSentTotal'] = FieldValue.increment(gSent - me.giftsSentTotal);
      me.giftsSentTotal = gSent;
    }
    _patchMe(patch);
  }

  // ---------------- Automated Birthday Wishes ----------------
  bool autoWishOn(String to) => _autoOut[to] == true;
  List<String> get autoWishRecipients => [
        for (final e in _autoOut.entries)
          if (e.value) e.key
      ];

  Future<String?> setAutoWish(AppUser to, bool on) async {
    if (to.username == me.username) return 'You cannot schedule a wish for yourself.';
    if (on && !canContact(to)) return 'You cannot contact this user.';
    try {
      await _db.collection('autoWishes').doc('${me.username}__${to.username}').set({
        'sender': me.username,
        'recipient': to.username,
        'enabled': on,
      }, SetOptions(merge: true));
    } catch (e, s) {
      _log('auto wish switch', e, s);
      return 'Could not save. Please try again.';
    }
    _autoOut[to.username] = on;
    notifyListeners();
    if (on) _processAutoWishes();
    return null;
  }

  /// Delivers every automated wish whose birthday is today (in the RECEIVER's
  /// country), from any device that has the app open — checked once a minute.
  Future<void> _processAutoWishes() async {
    if (user == null || _autoBusy) return;
    _autoBusy = true;
    try {
      await ensureUsers([
        ...autoWishRecipients,
        ..._autoIn
      ]);
      for (final r in autoWishRecipients) {
        final ru = users[r];
        if (ru != null && isBirthdayToday(ru)) await _deliverAutoWish(me.username, r);
      }
      if (isBirthdayToday(me)) {
        for (final s in List<String>.of(_autoIn)) {
          await _deliverAutoWish(s, me.username);
        }
      }
    } catch (e, s) {
      _log('automated wish', e, s);
    } finally {
      _autoBusy = false;
    }
  }

  Future<void> _deliverAutoWish(String sender, String recipient) async {
    final su = users[sender], ru = users[recipient];
    if (su == null || ru == null) return;
    if (su.blocked.contains(recipient) || ru.blocked.contains(sender)) return;
    final off = ru.tzMin ?? clock.deviceOffsetMinutes;
    final w0 = clock.wall(off); // the receiver's wall clock right now
    final year = w0.year;
    // The wish is stamped 12:00 AM of the receiver's birthday, in THEIR country time.
    final midnight = DateTime.utc(w0.year, w0.month, w0.day).subtract(Duration(minutes: off));
    final ref = _db.collection('wishes').doc('bw_${sender}_${recipient}_$year'); // same id as a manual wish
    final created = await _db.runTransaction<bool>((tx) async {
      if ((await tx.get(ref)).exists) return false; // already delivered this birthday
      tx.set(ref, {
        ...WishRecord(from: sender, to: recipient, message: kAutoWishMessage, time: midnight, kind: 'birthday', auto: true).toJson(),
        'participantUids': [
          su.authUid,
          ru.authUid
        ],
      });
      return true;
    });
    if (!created) return;
    // The SENDER's +100 Wishes are credited by the sender's own phone (see _settleAutoRewards).
    _notify(recipient, 'Wishes', 'Birthday Wish received', '${su.name} sent you a Birthday Wish 🎂💖 (This wish is automated.)', ref: sender);
    _notify(sender, 'Wishes', 'Automated wish delivered', 'Your automated Birthday Wish reached ${ru.name}. +$kBirthdayWishBonus Wishes', ref: recipient);
    _act(sender, ActKind.wishOut, 'Your automated Birthday Wish reached ${ru.name}', ru.name);
    _act(recipient, ActKind.wishIn, 'You received an automated Birthday Wish from ${su.name}', su.name);
  }

  /// Pays MY OWN +100 Wishes for every automated wish of mine that was delivered.
  /// The first time it only learns how many were already paid — nobody is paid twice.
  void _settleAutoRewards() {
    if (user == null || _settling) return;
    final mine = wishes.where((w) => w.from == me.username && w.auto).toList();
    if (_autoPaid == null) {
      if (wishes.isEmpty && mine.isEmpty) return; // not loaded yet
      _autoPaid = mine.length;
      _patchMe({
        'autoWishesPaid': mine.length
      });
      return;
    }
    final pending = mine.length - _autoPaid!;
    if (pending <= 0) return;
    final n = min(pending, 3); // the database accepts at most 300 Wishes per write
    _settling = true;
    try {
      _addWishes(me, kBirthdayWishBonus * n);
      me.wishesSentTotal += n;
      _autoPaid = _autoPaid! + n;
      _patchMe({
        ..._seasonFields(kBirthdayWishBonus * n),
        'wishesSentTotal': FieldValue.increment(n),
        'wishedFriends': FieldValue.arrayUnion(mine.map((w) => w.to).toSet().toList()),
        'autoWishesPaid': FieldValue.increment(n),
      });
    } finally {
      _settling = false;
    }
  }

  // ---------------- Wishes ----------------
  /// Birthday Wish: ONLY on the recipient's birthday, once per birthday.
  Future<String?> sendWish(String to, String msg) async {
    final t = users[to];
    final text = filterBadWords(cleanText(msg, max: kMaxWishLength));
    if (t == null) return 'User not found.';
    if (t.username == me.username) return 'You cannot send a Wish to yourself.';
    if (!canContact(t)) return 'You cannot contact this user.';
    if (text.isEmpty) return 'Choose or type a birthday message first.';
    if (_wishBusy) return 'One moment…';
    _wishBusy = true;
    try {
      if (!await clock.ensure()) return 'Please check your internet connection.';
      if (!canBirthdayWish(t)) return 'You can only send ${t.name} a Birthday Wish on their birthday.';
      final year = clock.wall(t.tzMin ?? clock.deviceOffsetMinutes).year;
      final ref = _db.collection('wishes').doc('bw_${me.username}_${to}_$year');
      final w = WishRecord(from: me.username, to: to, message: text, time: clock.nowStamp, kind: 'birthday');
      final created = await _db.runTransaction<bool>((tx) async {
        if ((await tx.get(ref)).exists) return false;
        tx.set(ref, {
          ...w.toJson(),
          'participantUids': [
            me.authUid,
            t.authUid
          ]
        });
        return true;
      });
      if (!created) return 'You already sent ${t.name} a Birthday Wish this year.';
      _addWishes(me, kBirthdayWishBonus);
      me.wishedFriends.add(to);
      me.wishesSentTotal += 1;
      _patchMe({
        ..._seasonFields(kBirthdayWishBonus),
        'wishedFriends': FieldValue.arrayUnion([
          to
        ]),
        'wishesSentTotal': FieldValue.increment(1),
      });
      _act(me.username, ActKind.wishOut, 'You sent a Birthday Wish to ${t.name}', t.name);
      _act(to, ActKind.wishIn, 'You received a Birthday Wish from ${me.name}', me.name);
      _notify(to, 'Wishes', 'Birthday Wish received', '${me.name} sent you a Birthday Wish 🎂💖', ref: me.username);
      _markTask('wish');
      daily.complete('birthday');
      notifyListeners();
      return null;
    } catch (e, s) {
      _log('send wish', e, s);
      return 'Could not send the wish. Please try again.';
    } finally {
      _wishBusy = false;
    }
  }

  /// Custom Wish: a personal message, any day, to anyone. Free, up to two a day
  /// per person, +10 Wishes (for up to 10 a day). The wish is saved FIRST.
  Future<String?> sendCustomWish(String to, String msg) async {
    final t = users[to];
    final text = filterBadWords(cleanText(msg, max: kMaxWishLength));
    if (t == null) return 'User not found.';
    if (t.username == me.username) return 'You cannot send a Wish to yourself.';
    if (!canContact(t)) return 'You cannot contact this user.';
    if (text.isEmpty) return 'Type your wish first.';
    if (_customBusy) return 'One moment…';
    _customBusy = true;
    try {
      if (!await clock.ensure()) return 'Please check your internet connection.';
      if (customWishesSentToday(to) >= kMaxCustomWishesPerUserPerDay) {
        return 'You can send ${t.name} only $kMaxCustomWishesPerUserPerDay Custom Wishes a day. Try again tomorrow.';
      }
      // 1) the wish itself
      final w = WishRecord(from: me.username, to: to, message: text, time: clock.nowStamp, kind: 'custom');
      await _db.collection('wishes').add({
        ...w.toJson(),
        'participantUids': [
          me.authUid,
          t.authUid
        ]
      });
      // 2) now count it and pay the reward
      final sentToday = _dt.customTo.values.fold<int>(0, (a, b) => a + b);
      _dt.customTo[to] = customWishesSentToday(to) + 1;
      _syncDaily();
      final rewarded = sentToday < kCustomWishRewardCap;
      if (rewarded) _addWishes(me, kCustomWishBonus);
      me.wishesSentTotal += 1;
      _patchMe({
        if (rewarded) ..._seasonFields(kCustomWishBonus),
        'wishesSentTotal': FieldValue.increment(1),
      });
      _act(me.username, ActKind.wishOut, 'You sent a Custom Wish to ${t.name}', t.name);
      _act(to, ActKind.wishIn, 'You received a Custom Wish from ${me.name}', me.name);
      _notify(to, 'Wishes', 'Custom Wish received', '${me.name} sent you a Custom Wish 💌', ref: me.username);
      _markTask('wish');
      daily.complete('custom');
      notifyListeners();
      return null;
    } catch (e, s) {
      _log('send custom wish', e, s);
      return 'Could not send the wish. Please try again.';
    } finally {
      _customBusy = false;
    }
  }

  int customWishesSentToday(String to) => _dt.customTo[to] ?? 0;

  /// The Birthday Wish button is shown only on the person's birthday (in their time zone).
  bool canBirthdayWish(AppUser u) => u.username != me.username && birthdayVisible(u) && isBirthdayToday(u);

  List<WishRecord> get receivedWishes => wishes.where((w) => w.to == me.username).toList()..sort((a, b) => b.time.compareTo(a.time));
  List<WishRecord> get sentWishes => wishes.where((w) => w.from == me.username).toList()..sort((a, b) => b.time.compareTo(a.time));

  int achievementProgress(String id) => achievementProgressOf(me, id);

  int achievementProgressOf(AppUser u, String id) {
    switch (id) {
      case 'hero':
        return u.wishedFriends.length;
      case 'streak':
        return u.bestStreak;
      default:
        return u.wishes;
    }
  }

  /// Gifts received by [u], grouped by gift (shown in the Wish Gallery).
  Map<GiftItem, int> giftsReceivedBy(AppUser u) {
    final m = <GiftItem, int>{};
    for (final e in u.giftsReceivedCounts.entries) {
      final matches = kGifts.where((x) => x.name == e.key);
      if (matches.isNotEmpty && e.value > 0) m[matches.first] = e.value;
    }
    return m;
  }

  /// Days in a row on which the person opened the app (days by the player's country time).
  /// A missed day is covered by a Streak Freeze from the Shop (one Freeze per missed day).
  void _updateLoginStreak(AppUser u) {
    final n = clock.now;
    final last = u.lastWishDay; // = last login day
    if (last != null && sameDay(last, n)) return;
    final y = DateTime(n.year, n.month, n.day - 1);
    var keep = last != null && sameDay(last, y);
    var froze = 0;
    if (!keep && last != null) {
      final missed = DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(last.year, last.month, last.day)).inDays - 1;
      if (missed >= 1 && missed <= 30 && shop.useFreezes(u.username, missed)) {
        keep = true;
        froze = missed;
      }
    }
    u.streak = keep ? u.streak + 1 : 1;
    if (u.streak > u.bestStreak) u.bestStreak = u.streak;
    u.lastWishDay = n;
    if (froze > 0) {
      _notify(u.username, 'Wishes', 'Streak Freeze used ❄️', 'You missed $froze day${froze == 1 ? '' : 's'}, but your ${u.streak}-day streak is safe.');
    } else if (u.streak > 1) {
      _notify(u.username, 'Wishes', 'Login streak', 'You are on a ${u.streak}-day streak! 🔥');
    }
  }

  // ---------------- Gifts ----------------
  int giftsSentToday(String to) => _dt.giftsTo[to] ?? 0;

  Future<String?> sendGift(String to, GiftItem g) async {
    final t = users[to];
    if (t == null) return 'User not found.';
    if (!canContact(t)) return 'You cannot contact this user.';
    if (t.username == me.username) return 'You cannot send a Gift to yourself.';
    final coupon = shop.owns('gift_coupon');
    final cost = coupon ? (g.cost * 0.8).round() : g.cost;
    if (me.coins < cost) return 'Not enough Coins.';
    if (giftsSentToday(to) >= kMaxGiftsPerUserPerDay) {
      return 'You can only send $kMaxGiftsPerUserPerDay gifts to one user a day.';
    }
    if (_giftBusy) return 'One moment…';
    _giftBusy = true;
    try {
      if (!await clock.ensure()) return 'Please check your internet connection.';
      // 1) The gift itself. If this fails nothing is charged.
      final rec = GiftRecord(from: me.username, to: to, gift: g, time: clock.nowStamp);
      await _db.collection('gifts').add({
        ...rec.toJson(),
        'participantUids': [
          me.authUid,
          t.authUid
        ]
      });
      // 2) Now charge the Coins and count it (only these fields are written).
      me.coins -= cost;
      _dt.giftsTo[to] = giftsSentToday(to) + 1;
      _syncDaily();
      if (g.wishBonus > 0) _addWishes(me, g.wishBonus);
      me.giftsSentTotal += 1;
      _patchMe({
        'coins': FieldValue.increment(-cost),
        if (g.wishBonus > 0) ..._seasonFields(g.wishBonus),
        'giftsSentTotal': FieldValue.increment(1),
      });
      if (coupon) shop.consume('gift_coupon', 1);
      t.giftsReceivedCounts[g.name] = (t.giftsReceivedCounts[g.name] ?? 0) + 1;
      _fire(
        _db.collection('users').doc(to).update(<Object, Object?>{
          FieldPath([
            'giftsReceivedCounts',
            g.name
          ]): FieldValue.increment(1),
        }),
        'gift: receiver counter',
      );
      _act(me.username, ActKind.giftOut, 'You sent a Gift to ${t.name}', t.name);
      _act(to, ActKind.giftIn, 'You received a Gift from ${me.name}', me.name);
      _notify(to, 'Gifts', 'Gift received', '${me.name} sent you ${g.emoji} ${g.name}', ref: me.username);
      _notify(me.username, 'Gifts', 'Gift sent', 'Your ${g.name} was delivered to ${t.name}.${g.wishBonus > 0 ? ' (+${g.wishBonus} Wishes)' : ''}');
      _markTask('gift');
      notifyListeners();
      daily.complete('gift'); // Daily task: Send a Gift → reward goes to the Mailbox now
      return null;
    } on FirebaseException catch (e, s) {
      _log('send gift', e, s);
      return e.code == 'permission-denied' ? 'The gift could not be sent (permission denied). Your Coins were not charged.' : 'Could not send the gift. Your Coins were not charged.';
    } catch (e, s) {
      _log('send gift', e, s);
      return 'Could not send the gift. Your Coins were not charged.';
    } finally {
      _giftBusy = false;
    }
  }

  List<GiftRecord> get receivedGifts => gifts.where((g) => g.to == me.username).toList()..sort((a, b) => b.time.compareTo(a.time));
  List<GiftRecord> get sentGifts => gifts.where((g) => g.from == me.username).toList()..sort((a, b) => b.time.compareTo(a.time));
  int giftSentCount(String name) => gifts.where((g) => g.gift.name == name).length;

  bool toggleReminder(String u) {
    final on = reminders.add(u);
    if (!on) reminders.remove(u);
    notifyListeners();
    return on;
  }

  // ---------------- Daily tasks & challenges ----------------
  Future<void> _hydrateDaily() async {
    final doc = await _db.collection('dailyTasks').doc(_dailyDocId).get();
    if (doc.exists) {
      _daily[me.username] = _DayTasks.fromJson(doc.data()!);
    } else {
      // ignore: unnecessary_statements
      _dt;
    }
    notifyListeners();
  }

  /// Midnight of the player's own country: a new day of tasks starts.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final n = clock.now;
    final next = DateTime(n.year, n.month, n.day + 1, 0, 0, 1);
    _midnight = Timer(next.difference(n), () {
      notifyListeners();
      _processAutoWishes(); // a new day started — deliver today's automated wishes
      _scheduleMidnight();
    });
  }

  int taskStatus(String id) => _dt.status[id] ?? 0;

  void markTask(String id) {
    _markTask(id);
    notifyListeners();
  }

  /// OLD system — switched off: Coins are no longer given here. Daily rewards are claimed in the Mailbox.
  int? claimTask(TaskDef t) => null;

  int challengeProgress(String id) {
    if (id == 'c1') {
      final n = clock.now;
      return wishes.where((w) => w.from == me.username && sameDay(w.time, n)).length;
    }
    return _dt.status.values.where((v) => v == 2).length;
  }

  bool challengeClaimed(String id) => _dt.challenges.contains(id);

  /// OLD system — switched off (see [claimTask]).
  int? claimChallenge(ChallengeDef c) => null;
}
