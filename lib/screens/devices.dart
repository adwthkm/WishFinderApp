import 'package:material_ui/material_ui.dart';
import '../clock.dart';
import '../country_zones.dart';
import '../device_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';

IconData _icon(String name) {
  if (name.contains('phone') || name == 'iPhone') return Icons.smartphone_rounded;
  if (name.contains('browser')) return Icons.language_rounded;
  return Icons.computer_rounded;
}

class DeviceManagementScreen extends StatelessWidget {
  const DeviceManagementScreen({super.key});

  Future<void> _one(BuildContext context, DeviceInfo d) async {
    final ok = await confirmDialog(context, title: d.current ? 'Log out of this device?' : 'Log out ${d.name}?', message: d.current ? 'You will need your email and password to log in again.' : 'That device will be logged out the next time it is online.', confirmLabel: 'Log out', danger: true);
    if (!ok || !context.mounted) return;
    await devices.logoutDevice(d);
    if (context.mounted && !d.current) showDoneAlert(context, title: 'Logout requested', message: '${d.name} will be logged out.');
  }

  Future<void> _others(BuildContext context) async {
    final ok = await confirmDialog(context, title: 'Log out of all other devices?', message: 'Every other device will be logged out. This device stays logged in.', confirmLabel: 'Log out all', danger: true);
    if (!ok || !context.mounted) return;
    final n = await devices.logoutOthers();
    if (context.mounted) {
      showDoneAlert(context, title: n == 0 ? 'No other devices' : 'Done', message: n == 0 ? 'You are only logged in on this device.' : '$n device${n == 1 ? '' : 's'} will be logged out.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Devices', Icons.devices_rounded)),
        body: ListenableBuilder(
          listenable: devices,
          builder: (context, _) {
            final l = devices.items;
            return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(24)),
                child: Row(children: [
                  const Icon(Icons.shield_rounded, color: Colors.white, size: 34),
                  const SizedBox(width: 12),
                  Expanded(child: Text('These are the devices logged in to your account. Log out any device you do not recognise.', style: ts(13, w: FontWeight.w700, c: Colors.white))),
                ]),
              ),
              const SizedBox(height: 14),
              if (l.isEmpty) const EmptyNote('Loading your devices…'),
              for (final d in l)
                GlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  gradient: d.current
                      ? const LinearGradient(colors: [
                          Color(0xFFE6F9EC),
                          Color(0xFFE2F6FF)
                        ])
                      : null,
                  child: Row(children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(15)),
                      child: Icon(_icon(d.name), color: Colors.white, size: 25),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(child: Text(d.name, style: ts(15, w: FontWeight.w800))),
                          if (d.current) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: C.green.withAlpha(35), borderRadius: BorderRadius.circular(8)),
                              child: Text('This device', style: ts(10.5, w: FontWeight.w900, c: C.green)),
                            ),
                          ],
                        ]),
                        Builder(builder: (_) {
                          final t = clock.local(d.lastActive);
                          return Text('Last active ${fmtDate(t)} ${fmtTime(t).substring(0, 5)} · ${timeAgo(d.lastActive)}', style: ts(11.5, c: C.sub, w: FontWeight.w600));
                        }),
                      ]),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(width: 84, child: GradBtn('LOGOUT', height: 34, fontSize: 12, onTap: () => _one(context, d))),
                  ]),
                ),
              const SizedBox(height: 10),
              GradBtn('LOG OUT OF ALL OTHER DEVICES', icon: Icons.phonelink_erase_rounded, height: 50, fontSize: 14, onTap: l.length > 1 ? () => _others(context) : null),
              const SizedBox(height: 8),
              Text('A device is logged out as soon as it is online and the app is open.', textAlign: TextAlign.center, style: ts(11.5, c: C.sub, w: FontWeight.w600)),
            ]);
          },
        ),
      );
}
