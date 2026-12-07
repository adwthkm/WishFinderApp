import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../actions.dart';
import '../daily_service.dart';
import '../mailbox_service.dart';
import '../shop_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'mailbox.dart';
import 'social.dart';
import 'spin_wheel.dart';

String _hms(Duration d) {
  String t(int n) => n.toString().padLeft(2, '0');
  return '${t(d.inHours)}:${t(d.inMinutes % 60)}:${t(d.inSeconds % 60)}';
}

void _start(BuildContext context, String id) {
  switch (id) {
    case 'custom':
      pickFriend(context, 'Send a Custom Wish to…', (u) => openCustomWish(context, u));
      break;
    case 'birthday':
      final t = store.todaysBirthdays;
      if (t.isNotEmpty) {
        openWish(context, t.first);
      } else {
        toast(context, 'Nobody you know has a birthday today. Check Search → Explore for birthdays today! 🎂');
      }
      break;
    case 'gift':
      pickFriend(context, 'Send a Gift to…', (u) => openGift(context, u));
      break;
    case 'chat':
      pickFriend(context, 'Chat with…', (u) => push(context, ChatScreen(u.username)));
      break;
    case 'friend':
      goTab(context, 2);
      break;
    default:
      break;
  }
}

/// Redesigned Daily Tasks page.
class DailyTasksScreen extends StatefulWidget {
  const DailyTasksScreen({super.key});
  @override
  State<DailyTasksScreen> createState() => _DailyTasksScreenState();
}

class _DailyTasksScreenState extends State<DailyTasksScreen> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    daily.evaluate();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _row(BuildContext context, DailyTask t) {
    final done = daily.isDone(t.id);
    final claimed = daily.isClaimed(t.id);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      gradient: done
          ? const LinearGradient(colors: [
              Color(0xFFE8F9EE),
              Color(0xFFE2F6FF)
            ])
          : null,
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: done
                ? const LinearGradient(colors: [
                    Color(0xFF52D98A),
                    Color(0xFF3FD0F0)
                  ])
                : const LinearGradient(colors: [
                    Color(0xFFFF8AC4),
                    Color(0xFF8E8CFF)
                  ]),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(done ? Icons.check_rounded : t.icon, color: Colors.white, size: 25),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.title, style: ts(14.5, w: FontWeight.w800)),
            Text(done ? (claimed ? 'Reward claimed ✓' : 'Done! Claim it in your Mailbox') : t.hint, style: ts(11.5, c: done ? C.green : C.sub, w: FontWeight.w600)),
          ]),
        ),
        const SizedBox(width: 8),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            const CoinDot(size: 15),
            const SizedBox(width: 3),
            Text('+${t.coins}', style: ts(13.5, w: FontWeight.w900)),
          ]),
          const SizedBox(height: 5),
          if (!done && t.id != 'login')
            SizedBox(width: 70, child: GradBtn('Start', height: 30, fontSize: 12.5, onTap: () => _start(context, t.id)))
          else if (done && !claimed)
            InkWell(
              onTap: () => push(context, const MailboxScreen()),
              child: Text('Mailbox ›', style: ts(11.5, w: FontWeight.w900, c: C.pinkDark)),
            ),
          if (!done && t.id != 'login' && shop.owns('task_pass'))
            InkWell(
              onTap: () async {
                final e = await daily.useTaskPass(t.id);
                if (!context.mounted) return;
                if (e != null) toast(context, e);
              },
              child: Padding(padding: const EdgeInsets.only(top: 3), child: Text('Use Task Pass ›', style: ts(11, w: FontWeight.w900, c: C.cyanDark))),
            ),
        ]),
      ]),
    );
  }

  /// The Bonus Spin (it replaces the old bonus Coins).
  Widget _spinCard(BuildContext context) {
    final can = daily.canSpin, spun = daily.spunToday;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      gradient: can
          ? const LinearGradient(colors: [
              Color(0xFFFFF3D6),
              Color(0xFFFFE3F2)
            ])
          : null,
      onTap: () => push(context, const BonusWheelScreen()),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(gradient: C.goldGrad, borderRadius: BorderRadius.circular(15)),
          child: const Text('🎡', style: TextStyle(fontSize: 24)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Bonus Spin', style: ts(14.5, w: FontWeight.w800)),
            Text(spun ? 'Spin today — come back tomorrow' : (can ? 'You unlocked a spin! Win up to 1000 Coins' : 'Finish every task above to unlock the spin'), style: ts(11.5, c: can ? C.green : C.sub, w: FontWeight.w600)),
          ]),
        ),
        const SizedBox(width: 8),
        SizedBox(width: 78, child: GradBtn(spun ? 'DONE' : 'SPIN', height: 34, fontSize: 13, onTap: can ? () => push(context, const BonusWheelScreen()) : null)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Daily Tasks')),
        body: ListenableBuilder(
          listenable: Listenable.merge([
            daily,
            mailbox,
            shop
          ]),
          builder: (context, _) {
            final list = daily.tasks; // under 18: no chat task
            final n = daily.doneCount;
            final total = list.length;
            return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xFFFF6BBA),
                    Color(0xFF8E8CFF),
                    Color(0xFF3FD0F0)
                  ]),
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(color: C.pink.withAlpha(50), blurRadius: 16, offset: const Offset(0, 6))
                  ],
                ),
                child: Column(children: [
                  Row(children: [
                    Stack(alignment: Alignment.center, children: [
                      SizedBox(
                        width: 62,
                        height: 62,
                        child: CircularProgressIndicator(value: n / total, strokeWidth: 6, color: Colors.white, backgroundColor: Colors.white.withAlpha(70)),
                      ),
                      Text('$n/$total', style: ts(16, w: FontWeight.w900, c: Colors.white)),
                    ]),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(daily.allDone ? 'All done today! 🎉' : 'Today\'s tasks', style: ts(20, w: FontWeight.w900, c: Colors.white)),
                        Text('Earn up to ${daily.totalCoins} Coins + a Bonus Spin', style: ts(12.5, w: FontWeight.w700, c: Colors.white)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white.withAlpha(60), borderRadius: BorderRadius.circular(14)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.timer_outlined, color: Colors.white, size: 17),
                      const SizedBox(width: 6),
                      Text('Resets in ${_hms(daily.untilReset)}', style: ts(13, w: FontWeight.w800, c: Colors.white)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              for (final t in list) _row(context, t),
              _spinCard(context),
              const SizedBox(height: 12),
              Text('Task rewards are sent to your Mailbox. Tasks reset every day at 00:00.', textAlign: TextAlign.center, style: ts(12, c: C.sub)),
            ]);
          },
        ),
      );
}

/// Compact version for the Home screen.
class DailyTasksCard extends StatelessWidget {
  const DailyTasksCard({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([
          daily,
          mailbox,
          shop
        ]),
        builder: (context, _) {
          final n = daily.doneCount;
          final total = daily.tasks.length;
          return GlassCard(
            onTap: () => push(context, const DailyTasksScreen()),
            gradient: const LinearGradient(colors: [
              Color(0xFFFFEAF5),
              Color(0xFFE4F8FF)
            ]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.task_alt_rounded, color: C.pinkDark),
                const SizedBox(width: 8),
                Expanded(child: Text('Daily Tasks', style: ts(18, w: FontWeight.w800))),
                Text(n == total ? 'All done 🎉' : '$n/$total done', style: ts(12.5, w: FontWeight.w900, c: C.pinkDark)),
                const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: n / total, minHeight: 8, color: C.pink, backgroundColor: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(daily.canSpin ? '🎡 Your Bonus Spin is ready — tap to spin!' : (daily.spunToday ? 'You used today\'s spin. See you at 00:00!' : 'Earn up to ${daily.totalCoins} Coins + a Bonus Spin today'), style: ts(12, c: daily.canSpin ? C.green : C.sub, w: FontWeight.w700)),
            ]),
          );
        },
      );
}
