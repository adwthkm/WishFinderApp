import 'package:material_ui/material_ui.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';
import 'screens/social.dart';
import 'shop_service.dart';

/// Go back to the root and switch bottom tab.
void goTab(BuildContext c, int i) {
  Navigator.of(c).popUntil((r) => r.isFirst);
  store.tab.value = i;
}

/// Shows a success box from anywhere — also after the sheet that started the
/// action has already closed (it opens through the app's root navigator).
void _doneRoot({required String title, required String message}) {
  final root = appNavKey.currentContext;
  if (root != null) showDoneAlert(root, title: title, message: message);
}

const kWishMessages = [
  'Happy Birthday! 🎂 Wishing you a day full of joy!',
  'Many happy returns of the day! 🎉',
  'Hope all your birthday wishes come true! ✨',
  'Have an amazing birthday and a great year ahead! 💖',
  'Cheers to you on your special day! 🥳',
];

// ---------------------------------------------------------------------------
// BIRTHDAY WISH — only on the person's birthday, no friendship needed.
// ---------------------------------------------------------------------------
Future<void> openWish(BuildContext context, AppUser to) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => WishSheet(to: to),
    );

class WishSheet extends StatefulWidget {
  final AppUser to;
  const WishSheet({super.key, required this.to});
  @override
  State<WishSheet> createState() => _WishSheetState();
}

class _WishSheetState extends State<WishSheet> {
  int sel = 0;
  bool busy = false;
  final ctrl = TextEditingController();
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final custom = ctrl.text.trim();
    final msg = custom.isNotEmpty ? custom : kWishMessages[sel < 0 ? 0 : sel];
    final m = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final name = widget.to.name;
    setState(() => busy = true);
    final err = await store.sendWish(widget.to.username, msg);
    nav.pop();
    if (err != null) {
      snack(m, err);
    } else {
      _doneRoot(title: 'Birthday Wish sent!', message: 'Your wish reached $name. You earned +$kBirthdayWishBonus Wishes 💖');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5)))),
          const SizedBox(height: 14),
          Row(children: [
            Avatar(widget.to, size: 52),
            const SizedBox(width: 12),
            Expanded(child: Text('Birthday Wish for ${widget.to.name} 🎂', style: ts(21, w: FontWeight.w800))),
          ]),
          const SizedBox(height: 6),
          Text('You earn +$kBirthdayWishBonus Wishes for sending this! 🎉', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
          const SizedBox(height: 14),
          Text('Choose a birthday message', style: ts(14, w: FontWeight.w700, c: C.sub)),
          const SizedBox(height: 8),
          for (var i = 0; i < kWishMessages.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() {
                sel = i;
                ctrl.clear();
              }),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: sel == i ? C.pink.withAlpha(30) : C.cyan.withAlpha(20),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: sel == i ? C.pink : Colors.transparent, width: 1.5),
                ),
                child: Row(children: [
                  Expanded(child: Text(kWishMessages[i], style: ts(14))),
                  if (sel == i) const Icon(Icons.check_circle, color: C.pink, size: 20),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          TextField(
            controller: ctrl,
            minLines: 2,
            maxLines: 6,
            maxLength: kMaxWishLength, // up to 1000 characters
            onChanged: (v) => setState(() => sel = v.trim().isEmpty ? 0 : -1),
            decoration: const InputDecoration(hintText: 'Or write your own birthday message…'),
          ),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: GradBtn(busy ? 'Sending…' : 'Send Birthday Wish', icon: Icons.cake_rounded, onTap: busy ? null : send, height: 50, fontSize: 17)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CUSTOM WISH — a personal message, any day, to anyone. Free, +10 Wishes.
// ---------------------------------------------------------------------------
Future<void> openCustomWish(BuildContext context, AppUser to) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => CustomWishSheet(to: to),
    );

/// Occasions with ready-made wishes. Tap one to fill the box, then edit it.
const List<
    (
      String,
      String,
      List<String>
    )> kOccasions = [
  (
    '🎓',
    'Graduation',
    [
      'Congratulations on your graduation! 🎓 So proud of everything you have achieved.',
      'You did it! Wishing you a bright and amazing future after graduation ✨',
      'All your hard work paid off. Congratulations, graduate! 🎉',
    ]
  ),
  (
    '💍',
    'Anniversary',
    [
      'Happy Anniversary! 💍 Wishing you both a lifetime of love and happiness.',
      'Cheers to another year of love and laughter together. Happy Anniversary! 💖',
      'Wishing you endless joy on your special day. Happy Anniversary! 🥂',
    ]
  ),
  (
    '🏆',
    'Congratulations',
    [
      'Congratulations! 🏆 You truly deserve this success.',
      'So happy for you! Well done on this big achievement 🎉',
      'Great job! Your hard work has paid off. Keep shining ⭐',
    ]
  ),
  (
    '💼',
    'New Job',
    [
      'Congratulations on your new job! 💼 Wishing you great success.',
      'New job, new adventures! All the best for this exciting step 🌟',
      'So proud of you. You are going to do amazing things in your new role 🚀',
    ]
  ),
  (
    '👶',
    'New Baby',
    [
      'Congratulations on your little bundle of joy! 👶 Sending you lots of love.',
      'Welcome to the world, little one! Wishing your family endless happiness 💖',
      'Such wonderful news! Congratulations to the whole family 🍼',
    ]
  ),
  (
    '🏠',
    'New Home',
    [
      'Congratulations on your new home! 🏠 May it be filled with love and happy memories.',
      'Wishing you joy and warmth in your new place. Happy house-warming! 🔑',
      'A new chapter begins at home. Congratulations! 🌈',
    ]
  ),
  (
    '🙏',
    'Get Well',
    [
      'Get well soon! 🙏 Sending you strength and warm hugs.',
      'Wishing you a quick and full recovery. Take care of yourself 💖',
      'Thinking of you and hoping you feel better every day 🌸',
    ]
  ),
  (
    '💖',
    'Thinking of you',
    [
      'Just wanted to say you are on my mind today. Hope you are well 💖',
      'Thank you for being such a wonderful friend. I appreciate you! 🌟',
      'Sending you a big smile and a warm hug today 🤗',
    ]
  ),
  (
    '🪔',
    'Festival',
    [
      'Wishing you and your family a joyful and blessed festival! 🪔✨',
      'Happy festival! May your home be filled with light, love and sweets 🎆',
      'Warm festival greetings to you and your loved ones 🎉',
    ]
  ),
  (
    '🥳',
    'Just because',
    [
      'Hope you are having a great day! 🥳',
      'You make the world brighter. Never forget that ✨',
      'Cheers to you! Wishing you a day full of smiles 😊',
    ]
  ),
];

class CustomWishSheet extends StatefulWidget {
  final AppUser to;
  const CustomWishSheet({super.key, required this.to});
  @override
  State<CustomWishSheet> createState() => _CustomWishSheetState();
}

class _CustomWishSheetState extends State<CustomWishSheet> {
  final ctrl = TextEditingController();
  int occasion = 0;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> send() async {
    setState(() {
      busy = true;
      error = null;
    });
    final nav = Navigator.of(context);
    final name = widget.to.name;
    final err = await store.sendCustomWish(widget.to.username, ctrl.text);
    if (err != null) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = err;
      });
      return;
    }
    nav.pop();
    _doneRoot(title: 'Custom Wish sent!', message: 'Your wish was delivered to $name.');
  }

  @override
  Widget build(BuildContext context) {
    final occ = kOccasions[occasion];
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5)))),
          const SizedBox(height: 14),
          Row(children: [
            Avatar(widget.to, size: 52),
            const SizedBox(width: 12),
            Expanded(child: Text('Custom Wish for ${widget.to.name} 💌', style: ts(21, w: FontWeight.w800))),
          ]),
          const SizedBox(height: 6),
          Text('Free · up to $kMaxCustomWishesPerUserPerDay per person per day · +$kCustomWishBonus Wishes each', style: ts(13, c: C.sub, w: FontWeight.w600)),
          const SizedBox(height: 14),
          Text('Pick an occasion', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
          const SizedBox(height: 8),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: kOccasions.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text('${kOccasions[i].$1} ${kOccasions[i].$2}'),
                selected: occasion == i,
                selectedColor: C.pink.withAlpha(55),
                onSelected: (_) => setState(() => occasion = i),
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (final s in occ.$3)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => ctrl.text = s),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: C.cyan.withAlpha(22), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.cyan.withAlpha(70))),
                  child: Text(s, style: ts(13.5, w: FontWeight.w600)),
                ),
              ),
            ),
          const SizedBox(height: 6),
          TextField(
            controller: ctrl,
            minLines: 4,
            maxLines: 8,
            maxLength: kMaxWishLength, // up to 1000 characters
            decoration: const InputDecoration(hintText: 'Tap a suggestion above, or write your own…'),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800)),
            ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: GradBtn(busy ? 'SENDING…' : 'SEND WISH', icon: Icons.send_rounded, height: 50, fontSize: 17, onTap: busy ? null : send),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// GIFT sheet — compact rows, so the list does not fill the screen
// ---------------------------------------------------------------------------
Future<void> openGift(BuildContext context, AppUser to) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => Live((c) => ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * 0.7),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5)))),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text('Gift ${to.name} 🎁', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(19, w: FontWeight.w800))),
                  const CoinDot(size: 18),
                  const SizedBox(width: 4),
                  Text(formatK(store.me.coins), style: ts(15, w: FontWeight.w800)),
                ]),
                Text('${store.giftsSentToday(to.username)}/$kMaxGiftsPerUserPerDay gifts sent to ${to.name} today', style: ts(11.5, c: C.sub)),
                const SizedBox(height: 4),
                Flexible(
                  child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
                    for (final g in kGifts)
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => sendGiftFlow(context, to, g, closeSheet: true),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            CircleAvatar(radius: 18, backgroundColor: C.cyan.withAlpha(35), child: Text(g.emoji, style: const TextStyle(fontSize: 19))),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(g.name, style: ts(14.5, w: FontWeight.w700)),
                                Text('+${g.wishBonus} Wish${g.wishBonus == 1 ? '' : 'es'} for you', style: ts(11.5, c: C.pinkDark, w: FontWeight.w700)),
                              ]),
                            ),
                            const CoinDot(size: 15),
                            const SizedBox(width: 4),
                            Text('${g.cost}', style: ts(14, w: FontWeight.w800, c: store.me.coins >= g.cost ? C.ink : C.sub)),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          )),
    );

Future<void> sendGiftFlow(BuildContext context, AppUser to, GiftItem g, {bool closeSheet = false}) async {
  final cost = shop.owns('gift_coupon') ? (g.cost * 0.8).round() : g.cost;
  if (store.me.coins < cost) {
    toast(context, 'Not enough Coins. Complete daily tasks to earn more!');
    return;
  }
  final ok = await confirmDialog(
    context,
    title: 'Send ${g.name}?',
    message: '${g.emoji} ${g.name} costs $cost Coins${cost < g.cost ? ' (20% off with your Gift Coupon)' : ''}.\nSend it to ${to.name}?',
    confirmLabel: 'Send',
    icon: Icons.card_giftcard_rounded,
  );
  if (!ok || !context.mounted) return;
  final m = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  final name = to.name;
  final err = await store.sendGift(to.username, g);
  if (closeSheet) nav.pop();
  if (err != null) {
    snack(m, err);
  } else {
    _doneRoot(title: 'Gift sent!', message: '${g.name} was delivered to $name.\n-$cost Coins · +${g.wishBonus} Wishes');
  }
}

Future<void> pickFriend(BuildContext context, String title, void Function(AppUser) onPick) {
  final list = store.friends;
  if (list.isEmpty) {
    toast(context, 'Add some friends first!');
    return Future.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheet) => Padding(
      padding: const EdgeInsets.all(16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: ts(20, w: FontWeight.w800)),
        const SizedBox(height: 6),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            for (final u in list)
              ListTile(
                leading: Avatar(u, size: 44),
                title: Text(u.name, style: ts(16, w: FontWeight.w700)),
                subtitle: Text('@${u.username}'),
                onTap: () {
                  Navigator.pop(sheet);
                  onPick(u);
                },
              ),
          ]),
        ),
      ]),
    ),
  );
}

void startTask(BuildContext context, String id) {
  switch (id) {
    case 'wish':
      final t = store.todaysBirthdays;
      if (t.isNotEmpty) {
        openWish(context, t.first);
      } else {
        toast(context, 'Open a profile and send a Custom Wish — it is free and earns +$kCustomWishBonus Wishes!');
      }
      break;
    case 'gift':
    case 'chat':
      push(context, const FriendsScreen());
      break;
    case 'messages':
      goTab(context, 1);
      break;
    case 'friend':
      goTab(context, 2);
      break;
    default:
      break;
  }
}

class TaskCard extends StatelessWidget {
  final TaskDef t;
  final double? width;
  const TaskCard(this.t, {super.key, this.width});
  @override
  Widget build(BuildContext context) => Live((c) {
        final s = store.taskStatus(t.id);
        final done = s == 2;
        Widget btn;
        if (done) {
          btn = Container(
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.green.withAlpha(45), borderRadius: BorderRadius.circular(15)),
            child: Text('Completed', style: ts(12, w: FontWeight.w800, c: C.green)),
          );
        } else if (s == 1) {
          // Daily rewards are paid through the Mailbox (see Daily Tasks).
          btn = SizedBox(width: double.infinity, child: GradBtn('Mailbox', gradient: C.goldGrad, height: 30, fontSize: 13, onTap: () => toast(context, 'Your reward is waiting in the Mailbox 📬')));
        } else {
          btn = SizedBox(width: double.infinity, child: GradBtn('Start', height: 30, fontSize: 13, onTap: () => startTask(context, t.id)));
        }
        return Container(
          width: width,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: done ? const Color(0xFFE6F9EC) : Colors.white.withAlpha(235),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: done ? C.green.withAlpha(120) : C.cyan.withAlpha(70)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            done ? const Icon(Icons.check_circle_rounded, color: C.green, size: 30) : CircleAvatar(radius: 15, backgroundColor: C.pink.withAlpha(30), child: Icon(t.icon, color: C.pink, size: 18)),
            Text(t.title, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: ts(12)),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const CoinDot(size: 16),
              const SizedBox(width: 4),
              Text('+${t.reward}', style: ts(13, w: FontWeight.w800)),
            ]),
            btn,
          ]),
        );
      });
}
