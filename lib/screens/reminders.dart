import 'package:material_ui/material_ui.dart';
import 'package:wish_finder/screens/branding.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile.dart';

/// The bell on a profile: birthday reminder + automated birthday wish.
Future<void> showReminderSheet(BuildContext context, AppUser u) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ReminderSheet(u.username),
    );

class _ReminderSheet extends StatelessWidget {
  final String username;
  const _ReminderSheet(this.username);

  @override
  Widget build(BuildContext context) => Live((c) {
        final u = store.users[username];
        if (u == null) return const SizedBox(height: 120, child: EmptyNote('User not found.'));
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5))),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Avatar(u, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.name, style: ts(19, w: FontWeight.w900)),
                  Text('Birthday: ${birthdayText(u)} · ${countdownText(daysUntil(u.dob))}', style: ts(12, c: C.sub)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            _ReminderSwitches(u),
          ]),
        );
      });
}

class _ReminderSwitches extends StatelessWidget {
  final AppUser u;
  const _ReminderSwitches(this.u);
  @override
  Widget build(BuildContext context) => Column(children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: C.pink,
          title: Text('Notify me on their birthday', style: ts(14, w: FontWeight.w800)),
          subtitle: Text('A notification on ${u.name}\'s birthday', style: ts(12, c: C.sub)),
          value: store.notifiesBirthday(u.username),
          onChanged: (_) async {
            final on = await store.toggleBirthdayNotify(u);
            if (context.mounted) toast(context, on ? 'Reminder on 🔔' : 'Reminder off');
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: C.pink,
          title: Text('Send an automated Birthday Wish', style: ts(14, w: FontWeight.w800)),
          subtitle: Text('Delivered at 12:00 AM on their birthday, even if you are offline. The wish is marked "This wish is automated." Sent once per birthday.', style: ts(12, c: C.sub)),
          value: store.autoWishOn(u.username),
          onChanged: (v) async {
            final e = await store.setAutoWish(u, v);
            if (!context.mounted) return;
            toast(context, e ?? (v ? 'Automated wish scheduled 🎂' : 'Automated wish turned off'));
          },
        ),
      ]);
}

// ---------------------------------------------------------------------------
// REMINDERS screen (side drawer)
// ---------------------------------------------------------------------------
class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Reminders', Icons.notifications_active_rounded)),
        body: Live((c) {
          final names = <String>{
            ...store.me.notifyBirthdays,
            ...store.autoWishRecipients
          };
          final list = names.map((n) => store.users[n]).whereType<AppUser>().toList()..sort((a, b) => daysUntil(a.dob).compareTo(daysUntil(b.dob)));
          return ListView(padding: const EdgeInsets.all(14), children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
              child: Row(children: [
                const Text('🎂', style: TextStyle(fontSize: 34)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Birthday reminders and automated wishes.\nOpen anyone\'s profile and tap the 🔔 to add them.',
                    style: ts(13, c: Colors.white, w: FontWeight.w700),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty) const EmptyNote('Nobody here yet.'),
            for (final u in list)
              GlassCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: Column(children: [
                  InkWell(
                    onTap: () => push(context, UserProfileScreen(u.username)),
                    child: Row(children: [
                      Avatar(u, size: 48),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          NameWithTick(u, ts(16, w: FontWeight.w800)),
                          Text('${birthdayText(u)} · ${countdownText(daysUntil(u.dob))}', style: ts(12, w: FontWeight.w700, c: daysUntil(u.dob) == 0 ? C.pinkDark : C.cyanDark)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: C.sub),
                    ]),
                  ),
                  const Divider(height: 18),
                  _ReminderSwitches(u),
                ]),
              ),
          ]);
        }),
      );
}
