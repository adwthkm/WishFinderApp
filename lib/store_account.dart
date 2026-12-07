part of 'store.dart';

/// Login, sign-up, email and password, banner, problem reports, logout and account deletion.
mixin _AccountPart on _StoreBase {
  // ---------------- Confirmation emails ----------------
  bool _isQuotaError(FirebaseAuthException e) => e.code == 'too-many-requests' || e.code == 'quota-exceeded';

  Future<String?> _sendConfirmation() async {
    try {
      await _auth.currentUser!.sendEmailVerification();
      return null;
    } on FirebaseAuthException catch (e) {
      return _isQuotaError(e) ? kServerBusyMessage : 'Could not send the confirmation email. Please try again.';
    } catch (e, s) {
      _log('confirmation email', e, s);
      return 'Could not send the confirmation email. Please try again.';
    }
  }

  /// "Resend" on the waiting screen for login / sign-up.
  Future<String?> resendConfirmation() => _sendConfirmation();

  /// True once the person has pressed Confirm in the email.
  Future<bool> isEmailConfirmed() async {
    try {
      await _auth.currentUser?.reload();
      return _auth.currentUser?.emailVerified ?? false;
    } catch (_) {
      return false; // polled every few seconds — a failed check simply tries again
    }
  }

  // ---------------- Login ----------------
  Future<
      ({
        String? error,
        bool needsConfirm
      })> startLogin(String email, String password) async {
    blockedUsername = null; // set again only if THIS login turns out to be suspended / disabled
    final e = validateGmail(email);
    if (e != null) {
      return (
        error: e,
        needsConfirm: false
      );
    }
    if (password.isEmpty) {
      return (
        error: 'Password cannot be empty.',
        needsConfirm: false
      );
    }
    if (loginGuard.blocked) {
      return (
        error: kTooManyAttempts,
        needsConfirm: false
      );
    }
    _authGate = true;
    UserCredential cred;
    try {
      cred = await _auth.signInWithEmailAndPassword(email: email.trim().toLowerCase(), password: password);
    } on FirebaseAuthException catch (ex) {
      _authGate = false;
      if (ex.code == 'too-many-requests') {
        return (
          error: kTooManyAttempts,
          needsConfirm: false
        );
      }
      await loginGuard.hit();
      if (loginGuard.blocked) {
        return (
          error: kTooManyAttempts,
          needsConfirm: false
        );
      }
      return (
        error: 'Incorrect email or password.',
        needsConfirm: false
      );
    }
    await loginGuard.clear();
    if (cred.user!.emailVerified) {
      await finishLogin();
      if (user == null) {
        return (
          error: takeAccountNotice() ?? 'No profile was found for this account. Please sign up.',
          needsConfirm: false
        );
      }
      return (
        error: null,
        needsConfirm: false
      );
    }
    final err = await _sendConfirmation();
    if (err != null) {
      await cancelPendingAuth();
      return (
        error: err,
        needsConfirm: false
      );
    }
    return (
      error: null,
      needsConfirm: true
    );
  }

  /// Opens the app once the email is confirmed.
  Future<void> finishLogin() async {
    _authGate = false;
    tab.value = 0;
    await _onAuthChanged(_auth.currentUser);
  }

  /// Backs out of a half-finished login/sign-up (waiting screen closed).
  Future<void> cancelPendingAuth() async {
    final wasSignup = _signup != null;
    _signup = null;
    _authGate = false;
    if (wasSignup) {
      try {
        await _auth.currentUser?.delete(); // free the email again
      } catch (e, s) {
        _log('cancel sign-up', e, s);
      }
    }
    await _auth.signOut();
  }

  // ---------------- Sign up ----------------
  Future<String?> startSignUp({
    required String username,
    required DateTime? dob,
    required String gender,
    required String nationality,
    required String email,
    required String password,
    required String confirm,
    required bool accepted,
    required bool ageConfirmed,
  }) async {
    final e = validateUsername(username);
    if (e != null) return e;
    final ge = validateGmail(email);
    if (ge != null) return ge;
    if (dob == null) return 'Please select your date of birth.';
    if (!ageConfirmed) return 'Please confirm that you are $kMinAge years of age or older.';
    if (!isAtLeastAge(dob, kMinAge)) return 'You must be at least $kMinAge years old to create an account.';
    if (gender.isEmpty) return 'Please select your gender.';
    if (nationality.isEmpty) return 'Please select your country.';
    if (password.length < 8) return 'Password must be at least 8 characters.';
    if (password != confirm) return 'Password and Confirm Password must match.';
    if (!accepted) return 'Please accept the Terms & Conditions.';
    final em = email.trim().toLowerCase();

    _authGate = true;
    UserCredential cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(email: em, password: password);
    } on FirebaseAuthException catch (ex) {
      if (ex.code != 'email-already-in-use') {
        _authGate = false;
        return 'Could not create that account. Please try again.';
      }
      // The email exists. A finished account → "already used". An abandoned half-finished sign-up → reuse it.
      try {
        cred = await _auth.signInWithEmailAndPassword(email: em, password: password);
      } on FirebaseAuthException {
        _authGate = false;
        return 'This email ID is already used.';
      }
      final profile = await _db.collection('users').where('authUid', isEqualTo: cred.user!.uid).limit(1).get();
      if (profile.docs.isNotEmpty) {
        await _auth.signOut();
        _authGate = false;
        return 'This email ID is already used.';
      }
    }

    // We are signed in now, so Firestore can be read: check the username.
    final taken = await _db.collection('users').doc(username).get();
    if (taken.exists) {
      try {
        await cred.user?.delete();
      } catch (_) {
        await _auth.signOut();
      }
      _authGate = false;
      return 'This username is already taken.';
    }

    try {
      await cred.user?.updateDisplayName(username); // visible in the Auth record
    } catch (e, s) {
      _log('display name', e, s);
    }
    _signup = _PendingSignup(username, dob, gender, nationality, em);
    if (cred.user!.emailVerified) return null; // already confirmed earlier — the waiting screen continues at once
    final err = await _sendConfirmation();
    if (err != null) {
      await cancelPendingAuth(); // removes the account just created so the email stays free
      return err;
    }
    return null;
  }

  Future<int> _nextUserId() async {
    final ref = _db.collection('meta').doc('counters');
    return _db.runTransaction<int>((tx) async {
      final snap = await tx.get(ref);
      final raw = snap.data()?['nextUserId'];
      final current = raw is num ? raw.toInt() : 10001;
      tx.set(
          ref,
          {
            'nextUserId': current + 1
          },
          SetOptions(merge: true));
      return current;
    });
  }

  /// Used only if the counter document cannot be read: highest id + 1.
  Future<int> _fallbackUserId() async {
    final q = await _db.collection('users').orderBy('userId', descending: true).limit(1).get();
    if (q.docs.isEmpty) return 10001;
    return ((q.docs.first.data()['userId'] ?? 10000) as num).toInt() + 1;
  }

  /// Called once the email is confirmed: creates the profile and opens the app.
  Future<String?> finishSignUp() async {
    final p = _signup;
    if (p == null) return 'Session expired. Please sign up again.';
    try {
      final taken = await _db.collection('users').doc(p.username).get();
      if (taken.exists) {
        await cancelPendingAuth();
        return 'This username was just taken. Please sign up again.';
      }
      clock.setCountry(p.nationality); // "user since" is in the player's own country time
      await clock.ensure();
      final u = AppUser(
        username: p.username,
        name: p.username,
        dob: p.dob, // locked forever
        authUid: _auth.currentUser!.uid,
        createdAt: clock.now,
        wishes: kStartWishes,
        coins: kStartCoins,
        emoji: '😀',
        color: 0xFFFFD6EC,
        online: true,
        onboarded: true,
      );
      u.gender = p.gender; // locked forever
      u.nationality = p.nationality; // locked forever
      u.showOnline = false; // new accounts start with Online Status OFF
      u.showInSuggestions = !isMinorDob(p.dob); // under 18: OFF until 18
      u.lockName = isMinorDob(p.dob); // accounts under 18 start with both locks ON
      u.lockId = isMinorDob(p.dob);
      try {
        u.userId = await _nextUserId();
      } catch (e, s) {
        _log('user id counter', e, s);
        u.userId = await _fallbackUserId();
      }
      await _db.collection('users').doc(p.username).set(u.toJson()); // the ONLY whole-profile write: creating it
      _signup = null;
      _authGate = false;
      tab.value = 0;
      await _onAuthChanged(_auth.currentUser);
      return null;
    } catch (e, s) {
      _log('finish sign-up', e, s);
      _authGate = false;
      return 'Could not finish creating your account (${e is FirebaseException ? e.code : 'error'}). Please try again — sign up again with the same email and password.';
    }
  }

  // ---------------- Forgot password (logged out) ----------------
  Future<String?> forgotPassword(String email) async {
    final e = validateGmail(email);
    if (e != null) return e;
    if (resetGuard.blocked) return kTooManyAttempts;
    await resetGuard.hit();
    try {
      await _auth.sendPasswordResetEmail(email: email.trim().toLowerCase());
    } on FirebaseAuthException catch (ex) {
      if (_isQuotaError(ex)) return kServerBusyMessage;
      if (ex.code != 'user-not-found') return 'Could not send the email. Please try again.';
    }
    return null;
  }

  // ---------------- Reauthentication helper ----------------
  Future<String?> reauthenticate(String password) async {
    try {
      final cred = EmailAuthProvider.credential(email: currentEmail, password: password);
      await _auth.currentUser!.reauthenticateWithCredential(cred);
      return null;
    } on FirebaseAuthException {
      return 'Incorrect password.';
    }
  }

  // ---------------- Change password ----------------
  Future<String?> startChangePassword(String currentPassword) async {
    final err = await reauthenticate(currentPassword);
    if (err != null) return err;
    return resendPasswordConfirmation();
  }

  Future<String?> resendPasswordConfirmation() async {
    try {
      await _auth.sendPasswordResetEmail(email: currentEmail);
      return null;
    } on FirebaseAuthException catch (e) {
      return _isQuotaError(e) ? kServerBusyMessage : 'Could not send the confirmation email. Please try again.';
    }
  }

  /// True once the person pressed the link and chose a new password.
  Future<bool> isPasswordChanged() async {
    try {
      await _auth.currentUser!.getIdToken(true);
      return false;
    } on FirebaseAuthException catch (e) {
      return e.code == 'user-token-expired' || e.code == 'invalid-user-token';
    } catch (_) {
      return false;
    }
  }

  /// Signs out after the password or email was changed elsewhere.
  Future<void> signOutAfterCredentialChange() async {
    tab.value = 0;
    await _auth.signOut();
  }

  // ---------------- Change email ----------------
  Future<String?> startChangeEmail(String password, String newEmail) async {
    final e = validateGmail(newEmail);
    if (e != null) return e;
    final em = newEmail.trim().toLowerCase();
    if (em == currentEmail.toLowerCase()) return 'That is already your current email ID.';
    final err = await reauthenticate(password);
    if (err != null) return err;
    _pendingNewEmail = em;
    return resendEmailChangeConfirmation();
  }

  Future<String?> resendEmailChangeConfirmation() async {
    final em = _pendingNewEmail;
    if (em == null) return 'Session expired. Please start again.';
    try {
      await _auth.currentUser!.verifyBeforeUpdateEmail(em);
      return null;
    } on FirebaseAuthException catch (ex) {
      if (ex.code == 'email-already-in-use') return 'This email ID is already used.';
      if (ex.code == 'requires-recent-login') return 'For security, please log out, log in again and retry.';
      return _isQuotaError(ex) ? kServerBusyMessage : 'Could not send the confirmation email. Please try again.';
    }
  }

  /// 0 = not confirmed yet, 1 = changed (still signed in), 2 = changed (log in again).
  Future<int> checkEmailChange() async {
    final em = _pendingNewEmail;
    if (em == null) return 0;
    try {
      await _auth.currentUser!.reload();
      if (_auth.currentUser!.email?.toLowerCase() == em) {
        _pendingNewEmail = null;
        notifyListeners();
        return 1;
      }
      return 0;
    } on FirebaseAuthException catch (ex) {
      if (ex.code == 'user-token-expired' || ex.code == 'invalid-user-token') {
        _pendingNewEmail = null;
        return 2;
      }
      return 0;
    } catch (_) {
      return 0;
    }
  }

  // ---------------- Delete account ----------------
  Future<String?> checkDeleteCredentials(String typedEmail, String password) async {
    if (typedEmail.trim().toLowerCase() != currentEmail.toLowerCase()) {
      return 'That is not the email ID of this account.';
    }
    if (password.isEmpty) return 'Enter your password.';
    return reauthenticate(password);
  }

  /// Permanently erases the account. What is personal is DELETED; what protects against double payment
  /// or against coming back after a ban is ANONYMIZED or kept (it holds only ids and a username):
  ///  • Mailbox letters  → "Deleted letter" (text removed; id, Coins and claimed flag stay, so nothing is paid twice)
  ///  • Invite record    → marked deleted (a new account with the same username cannot redeem a code again)
  ///  • Season receipts, scores, game reward markers and a suspension record → kept (ids / username only)
  Future<String?> deleteAccountPermanently() async {
    final u = me.username;
    final uid = _auth.currentUser!.uid;
    _authGate = true; // ignore the auth/profile churn until we are done
    presence.stop();
    try {
      await _try('wishes', () => _deleteQuery(_db.collection('wishes').where('participants', arrayContains: u)));
      await _try('gifts', () => _deleteQuery(_db.collection('gifts').where('participants', arrayContains: u)));
      await _try('messages', () => _deleteMyMessages(uid, u));
      await _try('requests', () => _deleteQuery(_db.collection('requests').where('participantUids', arrayContains: uid)));
      await _try('activity', () => _deleteQuery(_db.collection('activity').where('owner', isEqualTo: u)));
      await _try('notifications', () => _deleteQuery(_db.collection('notifications').where('to', isEqualTo: u)));
      await _try('reports', () => _deleteQuery(_db.collection('reports').where('by', isEqualTo: u)));
      await _try('room messages', () => _deleteQuery(_db.collection('roomMessages').where('from', isEqualTo: u)));
      await _try('daily tasks', () => _deleteQuery(_db.collection('dailyTasks').where(FieldPath.documentId, isGreaterThanOrEqualTo: '${u}_').where(FieldPath.documentId, isLessThan: '${u}_\uf8ff')));
      await _try('auto wishes (mine)', () => _deleteQuery(_db.collection('autoWishes').where('sender', isEqualTo: u)));
      await _try('auto wishes (for me)', () => _deleteQuery(_db.collection('autoWishes').where('recipient', isEqualTo: u)));
      await _try('rooms', () async {
        final owned = await _db.collection('rooms').where('admin', isEqualTo: u).get();
        for (final r in owned.docs) {
          await _deleteQuery(_db.collection('roomMessages').where('roomId', isEqualTo: r.id));
          await r.reference.delete();
        }
      });
      await _try('room membership', () => _arrayRemoveFrom(_db.collection('rooms').where('members', arrayContains: u), 'members', u));
      await _try('room requests', () => _arrayRemoveFrom(_db.collection('rooms').where('joinRequests', arrayContains: u), 'joinRequests', u));
      for (final f in const [
        'friends',
        'blocked',
        'notifyBirthdays',
        'wishedFriends'
      ]) {
        await _try('lists ($f)', () => _arrayRemoveFrom(_db.collection('users').where(f, arrayContains: u), f, u));
      }
      await _try('stories and games', () => features.deleteAllMyData());
      await _try('wishlist', () => _db.collection('wishlists').doc(u).delete());
      await _try('wishlist marks', () => _db.collection('wishclaims').doc(u).delete());
      await _try('problem reports', () => _deleteQuery(_db.collection('problemReports').where('authUid', isEqualTo: uid)));
      await _try('banner', () => _db.collection('banners').doc(u).delete());
      await _try('events', () => _deleteQuery(_db.collection('events').where('ownerUid', isEqualTo: uid)));
      await _try('devices', () => _deleteQuery(_db.collection('devices').where('uid', isEqualTo: uid)));
      await _try('inventory', () => _db.collection('inventory').doc(u).delete());
      await _try('friendships', () => _deleteQuery(_db.collection('friendships').where('participantUids', arrayContains: uid)));
      await _try('invite codes', () => _deleteQuery(_db.collection('referralCodes').where('owner', isEqualTo: u)));
      await _try('appeal', () => _db.collection('appeals').doc(u).delete());
      await _try('profile key', () => profileLock.deleteMine(u));
      await _try('presence', () => _db.collection('presence').doc(u).delete());
      // ---- anonymize (keeps ids, so nothing can be paid or redeemed twice) ----
      await _try('mailbox letters', () async {
        final snap = await _db.collection('mailbox').where('toUid', isEqualTo: uid).get();
        for (var i = 0; i < snap.docs.length; i += 400) {
          final b = _db.batch();
          for (final d in snap.docs.skip(i).take(400)) {
            b.update(d.reference, {
              'title': 'Deleted letter',
              'message': '',
              'to': '',
              'deleted': true
            });
          }
          await b.commit();
        }
      });
      await _try('invite record', () async {
        final ref = _db.collection('referrals').doc(u);
        if ((await ref.get()).exists) {
          await ref.update({
            'deleted': true
          });
        }
      });
      await _try('clock', () => _db.collection('clock').doc(uid).delete());
      await _db.collection('users').doc(u).delete(); // username is free again
      await _try('uid link', () => _db.collection('uids').doc(uid).delete());
      await _auth.currentUser!.delete();
    } on FirebaseAuthException catch (ex) {
      _authGate = false;
      return ex.code == 'requires-recent-login' ? 'For security, please log out, log in again and retry.' : 'Could not delete the account. Please try again.';
    } catch (e, s) {
      _log('delete account', e, s);
      _authGate = false;
      return 'Could not delete the account. Please try again.';
    }
    _authGate = false;
    tab.value = 0;
    await _onAuthChanged(null);
    return null;
  }

  /// One-time upgrade of old messages: adds the private participant-uid list.
  Future<void> _migrateMessageUids(AppUser mine) async {
    try {
      final snap = await _db.collection('messages').where('participants', arrayContains: mine.username).get();
      for (final d in snap.docs) {
        final j = d.data();
        if (j.containsKey('participantUids')) continue;
        final p = (j['participants'] as List).cast<String>();
        final uids = <String>[];
        for (final n in p) {
          uids.add((await fetchUser(n))?.authUid ?? '');
        }
        if (uids.any((x) => x.isEmpty)) continue;
        await d.reference.update({
          'participantUids': uids,
          'ms': DateTime.tryParse(j['time'] ?? '')?.millisecondsSinceEpoch ?? 0,
          if (!j.containsKey('kind')) 'kind': 'text',
        });
      }
    } catch (e) {
      debugPrint('message migration skipped: $e'); // expected once the old query is no longer allowed
    }
  }

  /// Account deletion: removes the messages I sent.
  Future<void> _deleteMyMessages(String uid, String u) async {
    final snap = await _db.collection('messages').where('participantUids', arrayContains: uid).get();
    final mine = snap.docs.where((d) => d.data()['from'] == u).toList();
    for (var i = 0; i < mine.length; i += 400) {
      final batch = _db.batch();
      for (final d in mine.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }

  Future<void> logout() async {
    await devices.markLoggedOut();
    await presence.goOffline(); // while still signed in
    tab.value = 0;
    await _auth.signOut();
  }

  // ---------------- Profile banner ----------------
  Stream<String?> bannerStream(String username) => _db.collection('banners').doc(username).snapshots().map<String?>((d) => d.data()?['data'] as String?).handleError((Object e, StackTrace s) => _log('banner', e, s));

  Future<String?> loadBanner(String username) async {
    try {
      final d = await _db.collection('banners').doc(username).get();
      return d.data()?['data'] as String?;
    } catch (e, s) {
      _log('banner load', e, s);
      return null;
    }
  }

  /// [data] is the base64 image; null/empty removes the banner.
  /// Accounts under 18 cannot set a banner.
  Future<void> saveBanner(String? data) async {
    final ref = _db.collection('banners').doc(me.username);
    if (data == null || data.isEmpty) {
      await ref.delete();
    } else {
      if (iAmMinor) return;
      await ref.set({
        'authUid': _auth.currentUser!.uid,
        'data': data,
        'updatedAt': clock.nowStamp.toIso8601String(),
      });
    }
  }

  // ---------------- Problem reports ----------------
  Future<void> submitProblemReport(String text) async {
    await _db.collection('problemReports').add({
      'authUid': _auth.currentUser!.uid,
      'by': me.username,
      'userId': me.userId,
      'email': currentEmail,
      'text': cleanText(text, max: 3000),
      'time': clock.nowStamp.toIso8601String(),
    });
  }
}
