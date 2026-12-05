import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'clock.dart';
import 'error_reporter.dart';
import 'mailbox_service.dart';
import 'models.dart';
import 'shop_service.dart';
import 'store.dart';

class DailyTask {
  final String id, title, hint;
  final int coins;
  final IconData icon;
  const DailyTask(this.id, this.title, this.hint, this.coins, this.icon);
}

const List<DailyTask> kDailyTasks = [
  DailyTask('login', 'Daily Login', 'Open Wish Finder today', 50, Icons.login_rounded),
  DailyTask('custom', 'Send a Custom Wish', 'Write a personal wish to anyone', 20, Icons.edit_note_rounded),
  DailyTask('birthday', 'Send a Birthday Wish', "On someone's birthday", 20, Icons.cake_rounded),
  DailyTask('gift', 'Send a Gift', 'Gift anyone from the list', 20, Icons.card_giftcard_rounded),
  DailyTask('chat', 'Chat with a Friend', 'Send a message to a friend', 20, Icons.chat_bubble_rounded),
  DailyTask('friend', 'Send a Friend Request', 'Add someone new', 20, Icons.person_add_alt_1_rounded),
];

/// OLD: the "all tasks" bonus Coins were replaced by the Bonus Spin. Kept at 0 only so older code still compiles.
const int kDailyBonusCoins = 0;

/// The Bonus Spin: Coins and the chance (in percent) of each. The percentages add up to 100.
const Map<int, int> kSpinChances = {
  50: 25,
  100: 20,
  150: 20,
  200: 10,
  250: 10,
  500: 10,
  1000: 5
};

/// The order of the prizes around the wheel (big and small prizes mixed).
const List<int> kWheelOrder = [
  50,
  250,
  100,
  1000,
  150,
  500,
  200
];

/// Picks a prize by the chances above.
int pickSpinPrize([Random? rng]) {
  final r = (rng ?? Random.secure()).nextInt(100);
  var acc = 0;
  for (final e in kSpinChances.entries) {
    acc += e.value;
    if (r < acc) return e.key;
  }
  return 50;
}

final DailyService daily = DailyService();

/// Tracks the daily tasks and the Bonus Spin. A task counts as done
/// when its reward letter exists in the Mailbox (its id is `task_UID_DAY_TASK`),
/// so progress and rewards can never get out of step or be paid twice.
/// After EVERY task is done, one Bonus Spin unlocks; its prize is the Mailbox letter `spin_UID_DAY`.
/// Everything resets at 00:00 in the player's country.
///
/// Accounts under 18 cannot chat, so they have 5 tasks (no "Chat with a Friend")
/// and the spin needs those 5.
class DailyService extends ChangeNotifier {
  DailyService() {
    store.addListener(_onStore);
    mailbox.addListener(_onMail);
    _onStore();
  }

  Timer? _debounce, _midnight, _later;
  final Set<String> _local = {}; // "<day>_<task>" granted in this session
  final Map<String, int> _failedAt = {}; // key -> in-app clock ms
  bool _busy = false, _again = false, _spinning = false;
  int _lastRun = 0;

  void ensureStarted() {}

  /// The tasks of THIS player (no chat task under 18).
  List<DailyTask> get tasks => store.user == null || !store.iAmMinor
      ? kDailyTasks
      : [
          for (final t in kDailyTasks)
            if (t.id != 'chat') t
        ];

  String get dayKey {
    final n = clock.now;
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  String _id(String task) => 'task_${store.me.authUid}_${dayKey}_$task';

  bool isDone(String task) {
    if (store.user == null) return false;
    return _local.contains('${dayKey}_$task') || mailbox.items.any((m) => m.id == _id(task));
  }

  bool isClaimed(String task) {
    if (store.user == null) return false;
    final id = _id(task);
    return mailbox.items.any((m) => m.id == id && m.claimed);
  }

  int get doneCount => tasks.where((t) => isDone(t.id)).length;
  bool get allDone => doneCount == tasks.length;
  int get totalCoins => tasks.fold(0, (a, t) => a + t.coins);

  // ---------------- Bonus Spin ----------------
  String get spinId => 'spin_${store.me.authUid}_$dayKey';

  /// Has today's spin been used?
  bool get spunToday {
    if (store.user == null) return false;
    return _local.contains('${dayKey}_spin') || mailbox.items.any((m) => m.id == spinId);
  }

  /// OLD name, kept so older code compiles.
  bool get bonusDone => spunToday;

  /// Every task is done and today's spin is still free.
  bool get canSpin => store.user != null && allDone && !spunToday;

  /// Decides the prize and saves it in the Mailbox FIRST (the fixed id makes a second spin impossible).
  /// Returns the Coins, or null when it could not be saved.
  Future<int?> claimSpin() async {
    if (!canSpin || _spinning) return null;
    _spinning = true;
    try {
      if (!await clock.ensure()) return null;
      final prize = pickSpinPrize();
      final ok = await mailbox.grant(
        id: spinId,
        type: 'spin',
        title: 'Bonus Spin: $prize Coins 🎡',
        message: 'You finished every daily task and won $prize Coins on the Bonus Wheel.',
        coins: prize,
      );
      if (!ok) return null;
      _local.add('${dayKey}_spin');
      notifyListeners();
      return prize;
    } catch (e, s) {
      reportError(e, s, where: 'bonus spin');
      return null;
    } finally {
      _spinning = false;
    }
  }

  Duration get untilReset {
    final n = clock.now;
    return DateTime(n.year, n.month, n.day + 1).difference(n);
  }

  void _onMail() => notifyListeners();

  void _onStore() {
    if (store.user == null) {
      _midnight?.cancel();
      _later?.cancel();
      _local.clear();
      _failedAt.clear();
      return;
    }
    _scheduleMidnight();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), evaluate);
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final wait = untilReset + const Duration(seconds: 1);
    _midnight = Timer(wait, () {
      notifyListeners();
      evaluate();
      _scheduleMidnight();
    });
  }

  /// Looks at today's real activity and grants the rewards that are due.
  /// It runs at most once every 15 seconds; a call that comes too early is
  /// repeated automatically as soon as the pause is over.
  Future<void> evaluate() async {
    if (store.user == null) return;
    final nowMs = clock.nowUtc.millisecondsSinceEpoch;
    final wait = _lastRun + 15000 - nowMs;
    if (wait > 0) {
      _later?.cancel();
      _later = Timer(Duration(milliseconds: wait + 50), evaluate);
      return;
    }
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        _lastRun = clock.nowUtc.millisecondsSinceEpoch;
        if (!await clock.ensure()) break;
        final me = store.me.username;
        final now = clock.now;
        await _complete('login');
        if (store.wishes.any((w) => w.from == me && w.isCustom && sameDay(clock.local(w.time), now))) await _complete('custom');
        if (store.wishes.any((w) => w.from == me && !w.isCustom && !w.auto && sameDay(clock.local(w.time), now))) await _complete('birthday');
        if (store.gifts.any((g) => g.from == me && sameDay(clock.local(g.time), now))) await _complete('gift');
        if (!store.iAmMinor && store.messages.any((m) => m.from == me && m.kind == 'text' && sameDay(clock.local(m.time), now) && store.isFriend(m.to))) await _complete('chat');
      } while (_again);
    } catch (e, s) {
      reportError(e, s, where: 'daily tasks');
    } finally {
      _busy = false;
    }
  }

  /// Called by the store right after an action really happened.
  Future<void> complete(String task) async {
    if (store.user == null) return;
    if (task == 'chat' && store.iAmMinor) return; // no chat task under 18
    if (!await clock.ensure()) return;
    await _complete(task);
  }

  bool _cooling(String key) {
    final t = _failedAt[key];
    return t != null && clock.nowUtc.millisecondsSinceEpoch - t < 45000;
  }

  Future<void> _complete(String task) async {
    final t = tasks.where((x) => x.id == task);
    if (t.isEmpty) return;
    final key = '${dayKey}_$task';
    if (_local.contains(key) || _cooling(key)) return;
    final def = t.first;
    final ok = await mailbox.grant(
      id: _id(task),
      type: 'task',
      title: 'Daily task: ${def.title}',
      message: 'You completed "${def.title}" and earned ${def.coins} Coins.',
      coins: def.coins,
    );
    if (ok) {
      _local.add(key);
      _failedAt.remove(key);
      notifyListeners();
    } else {
      _failedAt[key] = clock.nowUtc.millisecondsSinceEpoch;
    }
  }

  /// Task Pass (from the Shop): completes one task that is not done yet.
  Future<String?> useTaskPass(String task) async {
    if (store.user == null) return 'Please log in again.';
    final t = tasks.where((x) => x.id == task);
    if (t.isEmpty || task == 'login') return 'This task cannot use a pass.';
    if (isDone(task)) return 'This task is already done.';
    if (!shop.owns('task_pass')) return 'You have no Task Pass. Buy one in the Shop.';
    if (!await clock.ensure()) return 'Please check your internet connection.';
    final def = t.first;
    final ok = await mailbox.grant(id: _id(task), type: 'task', title: 'Daily task: ${def.title}', message: 'You used a Task Pass for "${def.title}" and earned ${def.coins} Coins.', coins: def.coins);
    if (!ok) return 'Could not use the Task Pass. Please try again.';
    _local.add('${dayKey}_$task');
    shop.consume('task_pass', 1);
    notifyListeners();
    return null;
  }
}
