import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wish_finder/screens/branding.dart';
import '../clock.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import '../wishlist_service.dart';

const List<String> _wishEmojis = [
  '🎁',
  '👟',
  '📱',
  '🎧',
  '👗',
  '📚',
  '🎮',
  '⌚',
  '🎒',
  '💄',
  '🧸',
  '🍰',
  '☕',
  '🎨',
  '🏀',
  '💍'
];

// ---------------------------------------------------------------------------
// MY WISHLIST — add what you would love; your friends can see it
// ---------------------------------------------------------------------------
class MyWishlistScreen extends StatefulWidget {
  const MyWishlistScreen({super.key});
  @override
  State<MyWishlistScreen> createState() => _MyWishlistScreenState();
}

class _MyWishlistScreenState extends State<MyWishlistScreen> {
  @override
  void initState() {
    super.initState();
    wishlists.syncAudience();
  }

  Future<void> _add(List<WishItem> items) async {
    final r = await showDialog<WishItem>(context: context, builder: (_) => const _AddItemDialog());
    if (r == null || !mounted) return;
    final err = await wishlists.save([
      ...items,
      r
    ]);
    if (err != null && mounted) toast(context, err);
  }

  Future<void> _remove(List<WishItem> items, WishItem it) async {
    final ok = await confirmDialog(context, title: 'Remove "${it.title}"?', message: 'It disappears from your wishlist.', confirmLabel: 'Remove', danger: true);
    if (!ok || !mounted) return;
    final err = await wishlists.save(items.where((x) => x.id != it.id).toList());
    if (err != null && mounted) toast(context, err);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('My Wishlist', Icons.card_giftcard_rounded)),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: wishlists.list(store.me.username).snapshots(),
          builder: (c, snap) {
            final items = wishlists.parse(snap.data?.data());
            return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(24)),
                child: Row(children: [
                  const Text('🎁', style: TextStyle(fontSize: 38)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tell your friends what you would love. They can see this list and quietly choose a gift. You will not see who picks what — it stays a surprise!',
                      style: ts(13, c: Colors.white, w: FontWeight.w700),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              if (items.isEmpty) const EmptyNote('Your wishlist is empty.\nAdd the first thing you would love to get.'),
              for (final it in items)
                GlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    CircleAvatar(radius: 24, backgroundColor: C.pink.withAlpha(28), child: Text(it.emoji, style: const TextStyle(fontSize: 24))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(it.title, style: ts(16, w: FontWeight.w800)),
                        if (it.note.isNotEmpty) Text(it.note, style: ts(12.5, c: C.sub)),
                      ]),
                    ),
                    IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _remove(items, it)),
                  ]),
                ),
              const SizedBox(height: 6),
              GradBtn(items.length >= 30 ? 'LIST IS FULL (30)' : 'ADD AN ITEM', icon: Icons.add_rounded, height: 50, fontSize: 16, onTap: items.length >= 30 ? null : () => _add(items)),
            ]);
          },
        ),
      );
}

class _AddItemDialog extends StatefulWidget {
  const _AddItemDialog();
  @override
  State<_AddItemDialog> createState() => _AddItemDialogState();
}

class _AddItemDialogState extends State<_AddItemDialog> {
  final title = TextEditingController(), note = TextEditingController();
  String emoji = '🎁';

  @override
  void dispose() {
    title.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add to your wishlist'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in _wishEmojis)
                GestureDetector(
                  onTap: () => setState(() => emoji = e),
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: emoji == e ? C.pink.withAlpha(60) : Colors.grey.withAlpha(30),
                    child: Text(e, style: const TextStyle(fontSize: 20)),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(controller: title, maxLength: 60, decoration: const InputDecoration(labelText: 'What would you love?')),
            TextField(controller: note, maxLength: 120, decoration: const InputDecoration(labelText: 'Note (size, colour, link…) — optional')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final t = cleanTitle(title.text);
              if (t.isEmpty) return;
              Navigator.pop(context, WishItem(id: 'w${clock.now.microsecondsSinceEpoch}', title: t, note: cleanTitle(note.text), emoji: emoji));
            },
            child: const Text('Add'),
          ),
        ],
      );

  String cleanTitle(String s) => s.replaceAll(RegExp(r'[\u0000-\u001F\u007F\u200B-\u200F\u202A-\u202E]'), '').trim();
}

// ---------------------------------------------------------------------------
// A FRIEND'S WISHLIST — mark "I'll get this"
// ---------------------------------------------------------------------------
class FriendWishlistScreen extends StatelessWidget {
  final String username;
  const FriendWishlistScreen(this.username, {super.key});

  @override
  Widget build(BuildContext context) {
    final owner = store.users[username];
    final me = store.me.username;
    return Scaffold(
      appBar: AppBar(title: Text("${owner?.name ?? username}'s Wishlist")),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: wishlists.list(username).snapshots(),
        builder: (c, ls) {
          if (ls.hasError) return const EmptyNote('This wishlist is not available.');
          if (!ls.hasData) return const Center(child: CircularProgressIndicator());
          final items = wishlists.parse(ls.data!.data());
          if (items.isEmpty) return const EmptyNote('No wishlist yet.\nCheck back before their birthday! 🎁');
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: wishlists.claims(username).snapshots(),
            builder: (c, cs) {
              final taken = Map<String, dynamic>.from((cs.data?.data()?['claims'] as Map?) ?? const {});
              return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(gradient: C.cyanGrad, borderRadius: BorderRadius.circular(22)),
                  child: Text(
                    'Tap "I\'ll get this" so other friends do not buy the same thing. ${owner?.name ?? 'They'} will not see who picked what.',
                    style: ts(13, c: Colors.white, w: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 14),
                for (final it in items)
                  Builder(builder: (_) {
                    final by = taken[it.id] as String?;
                    Widget action;
                    if (by == null) {
                      action = GradBtn("I'LL GET THIS", icon: Icons.card_giftcard, height: 38, fontSize: 13, onTap: () async {
                        final e = await wishlists.claim(username, it.id, true);
                        if (e != null && context.mounted) toast(context, e);
                      });
                    } else if (by == me) {
                      action = Row(children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(color: C.green.withAlpha(35), borderRadius: BorderRadius.circular(16)),
                            child: Center(child: Text("You're getting this ✓", style: ts(13, w: FontWeight.w800, c: C.green))),
                          ),
                        ),
                        TextButton(onPressed: () => wishlists.claim(username, it.id, false), child: const Text('Undo')),
                      ]);
                    } else {
                      action = Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(color: C.sub.withAlpha(30), borderRadius: BorderRadius.circular(16)),
                        child: Center(child: Text('${store.users[by]?.name ?? 'A friend'} is getting this', style: ts(13, w: FontWeight.w700, c: C.sub))),
                      );
                    }
                    return GlassCard(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Column(children: [
                        Row(children: [
                          CircleAvatar(radius: 24, backgroundColor: C.pink.withAlpha(28), child: Text(it.emoji, style: const TextStyle(fontSize: 24))),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(it.title, style: ts(16, w: FontWeight.w800)),
                              if (it.note.isNotEmpty) Text(it.note, style: ts(12.5, c: C.sub)),
                            ]),
                          ),
                        ]),
                        const SizedBox(height: 10),
                        SizedBox(width: double.infinity, child: action),
                      ]),
                    );
                  }),
              ]);
            },
          );
        },
      ),
    );
  }
}

/// Card shown on a FRIEND's profile.
class WishlistCard extends StatelessWidget {
  final AppUser u;
  const WishlistCard(this.u, {super.key});
  @override
  Widget build(BuildContext context) => GlassCard(
        onTap: () => push(context, FriendWishlistScreen(u.username)),
        child: Row(children: [
          const Text('🎁', style: TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Wishlist', style: ts(18, w: FontWeight.w800)),
              Text('See what ${u.name} would love', style: ts(12, c: C.sub)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
        ]),
      );
}
