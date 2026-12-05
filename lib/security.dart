import 'package:shared_preferences/shared_preferences.dart';
import 'clock.dart';

const String kTooManyAttempts = 'TOO MANY ATTEMPTS... PLEASE TRY AFTER A MINUTE';

/// Sliding-window rate limiter. With [persist] the hits are stored on the
/// device, so closing and reopening the app does not reset the limit.
/// Time comes from the in-app clock, so changing the phone's clock does not help.
class RateLimiter {
  final String name;
  final int max;
  final Duration window;
  final bool persist;
  final List<int> _hits = [];
  RateLimiter(this.name, {this.max = 3, this.window = const Duration(minutes: 1), this.persist = true});

  int get _now => clock.nowUtc.millisecondsSinceEpoch;

  void _prune() {
    final cut = _now - window.inMilliseconds;
    _hits.removeWhere((t) => t < cut);
  }

  Future<void> load() async {
    if (!persist) return;
    try {
      final p = await SharedPreferences.getInstance();
      _hits
        ..clear()
        ..addAll((p.getStringList('rl_$name') ?? const <String>[]).map(int.tryParse).whereType<int>());
      _prune();
    } catch (_) {
      // a damaged saved value simply starts the count again
    }
  }

  Future<void> _save() async {
    if (!persist) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('rl_$name', _hits.map((e) => '$e').toList());
    } catch (_) {
      // not being able to save only means the limit is not remembered after a restart
    }
  }

  /// True when [max] hits happened inside the window.
  bool get blocked {
    _prune();
    return _hits.length >= max;
  }

  Future<void> hit() async {
    _prune();
    _hits.add(_now);
    await _save();
  }

  Future<void> clear() async {
    _hits.clear();
    await _save();
  }
}

/// 3 failed logins per minute.
final RateLimiter loginGuard = RateLimiter('login');

/// 3 password-reset emails per minute.
final RateLimiter resetGuard = RateLimiter('reset');

/// 20 chat messages per 10 seconds (spam protection).
final RateLimiter msgGuard = RateLimiter('msg', max: 20, window: const Duration(seconds: 10), persist: false);

/// 10 stories per hour.
final RateLimiter storyGuard = RateLimiter('story', max: 10, window: const Duration(hours: 1), persist: false);

/// 6 game invitations per minute.
final RateLimiter gameGuard = RateLimiter('game', max: 6, persist: false);

/// Removes control characters and invisible direction-override characters
/// (used for spoofing), trims and caps the length. The zero-width JOINER and
/// NON-JOINER (U+200D / U+200C) are kept: composite emoji and some scripts
/// need them. Every user-typed text goes through this before it is saved.
String cleanText(String s, {int max = 500}) {
  final t = s.replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u200B\u200E\u200F\u202A-\u202E\u2060\u2066-\u2069\uFEFF]'), '').trim();
  return t.length > max ? t.substring(0, max) : t;
}
