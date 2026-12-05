import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'error_reporter.dart';
import 'models.dart';
import 'security.dart';
import 'store.dart';

bool _leap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

/// A personal event the user added to the calendar (anniversary, exam,
/// trip, graduation …). Only its owner can see it.
class UserEvent {
  final String id, title, note, emoji;
  final DateTime date; // date only
  final bool yearly;
  const UserEvent({required this.id, required this.title, required this.date, this.note = '', this.emoji = '📅', this.yearly = false});

  static String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson(String owner, String ownerUid) => {
        'owner': owner,
        'ownerUid': ownerUid,
        'title': title,
        'note': note,
        'emoji': emoji,
        'date': _ymd(date),
        'yearly': yearly,
      };

  static UserEvent? fromDoc(String id, Map<String, dynamic> j) {
    final p = ((j['date'] ?? '') as String).split('-');
    if (p.length != 3) return null;
    final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
    if (y == null || m == null || d == null) return null;
    return UserEvent(
      id: id,
      title: (j['title'] ?? '') as String,
      note: (j['note'] ?? '') as String,
      emoji: (j['emoji'] ?? '📅') as String,
      date: DateTime(y, m, d),
      yearly: j['yearly'] == true,
    );
  }

  /// The day of the month this yearly event falls on in [year] (29 Feb → 28 Feb in non-leap years).
  int _dayIn(int year) => (date.month == 2 && date.day == 29 && !_leap(year)) ? 28 : date.day;

  /// Does this event happen on [day]?
  bool occursOn(DateTime day) => yearly ? (day.month == date.month && day.day == _dayIn(day.year) && day.year >= date.year) : sameDay(day, date);

  /// The next day on or after [from] on which this event happens (null = it is over).
  DateTime? nextOn(DateTime from) {
    final f = DateTime(from.year, from.month, from.day);
    if (!yearly) return date.isBefore(f) ? null : date;
    var c = DateTime(f.year, date.month, _dayIn(f.year));
    if (c.isBefore(f)) c = DateTime(f.year + 1, date.month, _dayIn(f.year + 1));
    if (c.isBefore(date)) c = date;
    return c;
  }
}

final EventsService eventsService = EventsService();

/// Keeps the logged-in user's calendar events (collection `events`) live.
/// It follows login / logout by itself.
class EventsService extends ChangeNotifier {
  EventsService() {
    store.addListener(_onStore);
    _onStore();
  }

  StreamSubscription? _sub;
  String? _uid;
  List<UserEvent> items = [];

  void _onStore() {
    final uid = store.user?.authUid;
    if (uid == _uid) return;
    _sub?.cancel();
    _sub = null;
    _uid = uid;
    items = [];
    if (uid == null) {
      notifyListeners();
      return;
    }
    _sub = FirebaseFirestore.instance.collection('events').where('ownerUid', isEqualTo: uid).snapshots().listen((snap) {
      items = snap.docs.map((d) => UserEvent.fromDoc(d.id, d.data())).whereType<UserEvent>().toList()..sort((a, b) => a.date.compareTo(b.date));
      notifyListeners();
    }, onError: (Object e, StackTrace s) => reportError(e, s, where: 'events listener'));
    notifyListeners();
  }

  List<UserEvent> on(DateTime day) => items.where((e) => e.occursOn(day)).toList();

  /// Upcoming events (today onwards), soonest first.
  List<
      ({
        UserEvent e,
        DateTime when
      })> upcoming(DateTime from, {int withinDays = 366}) {
    final out = <({
      UserEvent e,
      DateTime when
    })>[];
    for (final e in items) {
      final w = e.nextOn(from);
      if (w == null) continue;
      if (w.difference(DateTime(from.year, from.month, from.day)).inDays > withinDays) continue;
      out.add((
        e: e,
        when: w
      ));
    }
    out.sort((a, b) => a.when.compareTo(b.when));
    return out;
  }

  Future<String?> add({required String title, required DateTime date, String note = '', String emoji = '📅', bool yearly = false}) async {
    final t = cleanText(title, max: 60);
    if (t.length < 2) return 'Give your event a name (at least 2 characters).';
    if (items.length >= 100) return 'You can keep up to 100 events. Delete some first.';
    try {
      final ev = UserEvent(id: '', title: t, note: cleanText(note, max: 200), emoji: emoji, date: DateTime(date.year, date.month, date.day), yearly: yearly);
      await FirebaseFirestore.instance.collection('events').add(ev.toJson(store.me.username, store.me.authUid));
      return null;
    } catch (e, s) {
      reportError(e, s, where: 'add event');
      return 'Could not save the event. Please try again.';
    }
  }

  Future<void> remove(String id) async {
    try {
      await FirebaseFirestore.instance.collection('events').doc(id).delete();
    } catch (e, s) {
      reportError(e, s, where: 'delete event');
    }
  }
}
