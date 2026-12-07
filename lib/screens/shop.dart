import 'package:material_ui/material_ui.dart';
import '../shop_look.dart';
import '../shop_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';

/// Every page of the shop and the sections on it: (tab title, [(kind, section title, section hint)]).
const List<
    (
      String,
      List<
          (
            String,
            String,
            String
          )>
    )> _pages = [
  (
    '🔥 Boosters',
    [
      (
        'streak',
        'Streak Savers',
        'Keep your streak alive when life gets busy'
      ),
      (
        'boost',
        'Helpers',
        'Useful items that are used up'
      ),
    ]
  ),
  (
    '✍️ Fonts',
    [
      (
        'font',
        'Name fonts',
        'Change how your NAME looks. Your username never changes'
      ),
    ]
  ),
  (
    '🎨 Name',
    [
      (
        'namefx',
        'Name colours',
        'Colour your name. Everybody sees it'
      ),
      (
        'tag',
        'Name tags',
        'A small emoji after your name. Everybody sees it'
      ),
    ]
  ),
  (
    '💫 Frames',
    [
      (
        'frame',
        'Avatar frames',
        'A shining ring around your photo. Everybody sees it'
      ),
    ]
  ),
  (
    '🖼️ Profile',
    [
      (
        'header',
        'Header colours',
        'Colour the top of your profile'
      ),
      (
        'about',
        'About colours',
        'A soft colour behind your About section'
      ),
      (
        'showcase',
        'Showcase colours',
        'A soft colour behind your Showcase'
      ),
    ]
  ),
  (
    '💬 Chat',
    [
      (
        'bubble',
        'Bubble colours',
        'The colour of the messages you send. Everybody sees it'
      ),
      (
        'chatfx',
        'Message animations',
        'How your messages appear in chats and rooms. Everybody sees it'
      ),
      (
        'chatbg',
        'Chat backgrounds',
        'A soft colour behind your chats. Only you see it'
      ),
      (
        'emoji',
        'Emoji packs',
        'More emojis for your messages'
      ),
    ]
  ),
  (
    '🎴 Cards',
    [
      (
        'card',
        'Card themes',
        'For your Memory and Friendversary cards'
      ),
    ]
  ),
  (
    '🎒 My items',
    []
  ),
];

const _kindNames = {
  'streak': 'Streak Savers',
  'boost': 'Helpers',
  'font': 'Name fonts',
  'namefx': 'Name colours',
  'tag': 'Name tags',
  'frame': 'Avatar frames',
  'header': 'Header colours',
  'about': 'About colours',
  'showcase': 'Showcase colours',
  'bubble': 'Bubble colours',
  'chatfx': 'Message animations',
  'chatbg': 'Chat backgrounds',
  'emoji': 'Emoji packs',
  'card': 'Card themes',
};

const _equipKinds = {
  'font',
  'namefx',
  'tag',
  'frame',
  'header',
  'about',
  'showcase',
  'bubble',
  'chatfx',
  'chatbg',
  'card'
};

class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  Future<void> _buy(BuildContext context, ShopItem it) async {
    final ok = await confirmDialog(context, title: 'Buy ${it.name}?', message: '${it.emoji} ${it.name} costs ${it.cost} Coins.', confirmLabel: 'Buy', icon: Icons.shopping_cart_rounded);
    if (!ok || !context.mounted) return;
    final e = await shop.buy(it);
    if (!context.mounted) return;
    if (e != null) {
      showFailAlert(context, title: 'Could not buy', message: e);
    } else {
      showDoneAlert(context, emoji: it.emoji, title: 'It is yours!', message: '${it.name} was added. ${_equipKinds.contains(it.kind) ? 'Press USE to switch it on.' : ''}');
    }
  }

  Widget _preview(ShopItem it) {
    final c = it.colors;
    if (it.kind == 'font') {
      return Container(
        width: 56,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: C.cyan.withAlpha(28), borderRadius: BorderRadius.circular(16)),
        child: Text('Aa', style: applyNameFont(ts(24, w: FontWeight.w800, c: C.pinkDark), it.value)),
      );
    }
    if (it.kind == 'frame' && c != null) {
      return Container(
        width: 56,
        height: 56,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: c)),
        child: Container(decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), alignment: Alignment.center, child: Text(it.emoji, style: const TextStyle(fontSize: 22))),
      );
    }
    return Container(
      width: 56,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: c == null
            ? C.heroGrad
            : LinearGradient(
                colors: c.length == 1
                    ? [
                        c.first,
                        c.first
                      ]
                    : c,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        border: (it.kind == 'about' || it.kind == 'showcase' || it.kind == 'chatbg') ? Border.all(color: C.sub.withAlpha(60)) : null,
      ),
      child: Text(it.emoji, style: const TextStyle(fontSize: 26)),
    );
  }

  Widget _row(BuildContext context, ShopItem it) {
    final owned = shop.owns(it.id);
    final canEquip = _equipKinds.contains(it.kind) && owned;
    final equipped = shop.isEquipped(it);
    final canAfford = store.me.coins >= it.cost;
    final haveKey = it.consumable ? it.grant.keys.first : '';
    final have = it.consumable ? shop.count(haveKey) : 0;
    Widget action;
    if (canEquip) {
      action = SizedBox(width: 92, child: GradBtn(equipped ? 'ON ✓' : 'USE', height: 36, fontSize: 12.5, gradient: equipped ? C.cyanGrad : C.pinkGrad, onTap: () => shop.equip(it.kind, equipped ? '' : it.value)));
    } else if (!it.consumable && owned) {
      action = Text('OWNED ✓', style: ts(12.5, w: FontWeight.w900, c: C.green));
    } else {
      action = SizedBox(
        width: 92,
        child: GradBtn('${it.cost}',
            icon: Icons.monetization_on_rounded,
            height: 36,
            fontSize: 13,
            gradient: canAfford
                ? C.pinkGrad
                : const LinearGradient(colors: [
                    Color(0xFFB8C0D8),
                    Color(0xFF9AA5C4)
                  ]),
            onTap: () => _buy(context, it)),
      );
    }
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(children: [
        _preview(it),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(it.name, style: it.kind == 'font' ? applyNameFont(ts(15, w: FontWeight.w800), it.value) : ts(15, w: FontWeight.w800)),
            Text(it.desc, style: ts(11.5, c: C.sub, w: FontWeight.w600)),
            if (it.consumable && have > 0) Text('You have $have', style: ts(12, w: FontWeight.w900, c: C.cyanDark)),
            if (it.kind == 'emoji' && owned) Text(kEmojiPacks[it.id]!.take(6).join(' '), style: const TextStyle(fontSize: 15)),
          ]),
        ),
        const SizedBox(width: 8),
        action,
      ]),
    );
  }

  Widget _section(BuildContext context, String kind, String title, String hint) {
    final list = kShopItems.where((i) => i.kind == kind).toList();
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, 14, 0, 2), child: Text(title, style: ts(17, w: FontWeight.w900))),
      Padding(padding: const EdgeInsets.fromLTRB(4, 0, 0, 8), child: Text(hint, style: ts(12, c: C.sub, w: FontWeight.w600))),
      for (final it in list) _row(context, it),
    ]);
  }

  /// Everything the player owns, grouped, with USE buttons.
  Widget _mine(BuildContext context) {
    final owned = kShopItems.where((i) => shop.owns(i.id) || (i.consumable && shop.count(i.grant.keys.first) > 0)).toList();
    // packs and singles give the same thing: show each consumable only once
    final seen = <String>{};
    final shown = [
      for (final i in owned)
        if (!i.consumable || seen.add(i.grant.keys.first)) i,
    ];
    if (shown.isEmpty) return const EmptyNote('You do not own anything yet.\nVisit the other pages and pick something you like!');
    final kinds = <String>[
      for (final k in _kindNames.keys)
        if (shown.any((i) => i.kind == k)) k
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final k in kinds) ...[
        Padding(padding: const EdgeInsets.fromLTRB(4, 14, 0, 8), child: Text(_kindNames[k]!, style: ts(17, w: FontWeight.w900))),
        for (final it in shown.where((i) => i.kind == k)) _row(context, it),
      ],
    ]);
  }

  Widget _tabs() => Container(
        margin: const EdgeInsets.symmetric(horizontal: 14),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(235),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: [
            BoxShadow(color: C.cyan.withAlpha(40), blurRadius: 12, offset: const Offset(0, 4))
          ],
        ),
        child: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(gradient: C.pinkGrad, borderRadius: BorderRadius.circular(20)),
          labelColor: Colors.white,
          unselectedLabelColor: C.sub,
          labelPadding: const EdgeInsets.symmetric(horizontal: 14),
          labelStyle: ts(12.5, w: FontWeight.w800),
          unselectedLabelStyle: ts(12.5, w: FontWeight.w700),
          tabs: [
            for (final p in _pages) Tab(height: 38, text: p.$1)
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Shop', Icons.shopping_cart_rounded)),
        body: ListenableBuilder(
          listenable: Listenable.merge([
            shop,
            store
          ]),
          builder: (context, _) {
            if (store.user == null) return const SizedBox.shrink();
            return DefaultTabController(
              length: _pages.length,
              child: Column(children: [
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(24)),
                  child: Row(children: [
                    const Text('🛍️', style: TextStyle(fontSize: 30)),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Slide through the pages and spend your Coins on useful and fun extras.', style: ts(13, w: FontWeight.w800, c: Colors.white))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(16)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const CoinDot(size: 18),
                        const SizedBox(width: 5),
                        Text(formatCoins(store.me.coins), style: ts(16, w: FontWeight.w900)),
                      ]),
                    ),
                  ]),
                ),
                _tabs(),
                const SizedBox(height: 4),
                Expanded(
                  child: TabBarView(children: [
                    for (var i = 0; i < _pages.length; i++)
                      ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 28), children: [
                        if (i == _pages.length - 1)
                          _mine(context)
                        else ...[
                          for (final s in _pages[i].$2) _section(context, s.$1, s.$2, s.$3),
                          if (i == 0) ...[
                            Padding(padding: const EdgeInsets.fromLTRB(4, 18, 0, 8), child: Text('💎 Coin packs & premium', style: ts(17, w: FontWeight.w900))),
                            GlassCard(
                              child: Row(children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: C.sub.withAlpha(35), borderRadius: BorderRadius.circular(16)),
                                  child: const Icon(Icons.lock_rounded, color: C.sub, size: 28),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('Buy with real money', style: ts(15, w: FontWeight.w800, c: C.sub)),
                                    Text('This section is locked for now. 🔒 Coin packs and premium items are coming soon.', style: ts(12, c: C.sub, w: FontWeight.w600)),
                                  ]),
                                ),
                              ]),
                            ),
                          ],
                        ],
                      ]),
                  ]),
                ),
              ]),
            );
          },
        ),
      );
}

String formatCoins(int n) => n >= 1000000 ? '${(n / 1000000).toStringAsFixed(1)}M' : (n >= 10000 ? '${(n / 1000).toStringAsFixed(1)}K' : '$n');
