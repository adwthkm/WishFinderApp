import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'store.dart';

/// Things a player removed "for me" that have no per-user field in the
/// database (Wish / Gift cards in a chat, game invitations). They are
/// remembered on this device, per account.
String entryKey(ChatEntry e) {
  if (e.msg != null) return 'm:${e.msg!.id}';
  if (e.wish != null) {
    final w = e.wish!;
    return 'w:${w.from}:${w.to}:${w.time.toIso8601String()}:${w.kind}';
  }
  final g = e.gift!;
  return 'g:${g.from}:${g.to}:${g.time.toIso8601String()}:${g.gift.name}';
}

final HiddenItems hiddenItems = HiddenItems();

class HiddenItems extends ChangeNotifier {
  HiddenItems() {
    store.addListener(_onStore);
    _onStore();
  }

  String? _uid;
  Set<String> _set = {};

  bool isHidden(String key) => _set.contains(key);

  Future<void> _onStore() async {
    final uid = store.user?.authUid;
    if (uid == _uid) return;
    _uid = uid;
    _set = {};
    if (uid == null) {
      notifyListeners();
      return;
    }
    try {
      final p = await SharedPreferences.getInstance();
      _set = (p.getStringList('hidden_$uid') ?? const []).toSet();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> hide(Iterable<String> keys) async {
    final uid = _uid;
    if (uid == null) return;
    _set.addAll(keys);
    var list = _set.toList();
    if (list.length > 1500) list = list.sublist(list.length - 1500);
    _set = list.toSet();
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('hidden_$uid', list);
    } catch (_) {}
  }
}
