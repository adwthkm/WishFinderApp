import 'package:material_ui/material_ui.dart';
import '../shop_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';

const _sections = [
  (
    'streak',
    '🔥 Streak Savers',
    'Keep your streak alive when life gets busy'
  ),
  (
    'boost',
    '🚀 Boosters',
    'Helpful one-time items'
  ),
  (
    'bubble',
    '💬 Chat bubbles',
    'A new colour for your sent messages'
  ),
  (
    'chatbg',
    '🖼️ Chat backgrounds',
    'A soft colour behind your chats'
  ),
  (
    'emoji',
    '😀 Emoji packs',
    'More emojis in the chat'
  ),
  (
    'card',
    '🎴 Card themes',
    'For your Memory and Friendversary cards'
  ),
  (
    'frame',
    '💫 Avatar frames',
    'A shining ring around your photo. Everybody sees it'
  ),
  (
    'namefx',
    '🎨 Name styles',
    'Colour your name. Everybody sees it'
  ),
  (
    'tag',
    '🏷️ Name tags',
    'A small emoji after your name. Everybody sees it'
  ),
];

const _equipKinds = {
  'bubble',
  'card',
  'chatbg',
  'frame',
  'namefx',
  'tag'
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
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: c == null
            ? C.heroGrad
            : (c.length == 1
                ? LinearGradient(colors: [
                    c.first,
                    c.first
                  ])
                : LinearGradient(colors: c)),
        borderRadius: BorderRadius.circular(it.kind == 'frame' ? 26 : 16),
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
      action = SizedBox(
        width: 96,
        child: GradBtn(
          equipped ? 'ON ✓' : 'USE',
          height: 36,
          fontSize: 12.5,
          // FIX: Use a fallback gradient instead of null
          gradient: equipped ? C.cyanGrad : C.heroGrad,
          onTap: () => shop.equip(it.kind, equipped ? '' : it.value),
        ),
      );
    } else if (!it.consumable && owned) {
      action = Text('OWNED ✓', style: ts(12.5, w: FontWeight.w900, c: C.green));
    } else {
      action = SizedBox(
        width: 96,
        child: GradBtn(
          '${it.cost}',
          icon: Icons.monetization_on_rounded,
          height: 36,
          fontSize: 13,
          gradient: canAfford
              ? C.pinkGrad
              : const LinearGradient(colors: [
                  Color(0xFFB8C0D8),
                  Color(0xFF9AA5C4)
                ]),
          onTap: () => _buy(context, it),
        ),
      );
    }

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        _preview(it),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(it.name, style: ts(15, w: FontWeight.w800)),
            Text(it.desc, style: ts(12, c: C.sub, w: FontWeight.w600)),
            if (it.consumable && have > 0) Text('You have $have', style: ts(12, w: FontWeight.w900, c: C.cyanDark)),
            if (it.kind == 'emoji' && owned) Text(kEmojiPacks[it.id]!.take(6).join(' '), style: const TextStyle(fontSize: 15)),
          ]),
        ),
        const SizedBox(width: 8),
        action,
      ]),
    );
  }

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
            return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(24)),
                child: Row(children: [
                  const Text('🛍️', style: TextStyle(fontSize: 34)),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Spend your Coins on useful and fun extras.', style: ts(13.5, w: FontWeight.w800, c: Colors.white))),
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
              for (final s in _sections) ...[
                Padding(padding: const EdgeInsets.fromLTRB(4, 16, 0, 2), child: Text(s.$2, style: ts(17, w: FontWeight.w900))),
                Padding(padding: const EdgeInsets.fromLTRB(4, 0, 0, 8), child: Text(s.$3, style: ts(12, c: C.sub, w: FontWeight.w600))),
                for (final it in kShopItems.where((i) => i.kind == s.$1)) _row(context, it),
              ],
              Padding(padding: const EdgeInsets.fromLTRB(4, 16, 0, 8), child: Text('💎 Coin packs & premium', style: ts(17, w: FontWeight.w900))),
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
            ]);
          },
        ),
      );
}

String formatCoins(int n) => n >= 1000000 ? '${(n / 1000000).toStringAsFixed(1)}M' : (n >= 10000 ? '${(n / 1000).toStringAsFixed(1)}K' : '$n');
