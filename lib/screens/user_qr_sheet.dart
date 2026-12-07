import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../minor.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Shows [u]'s QR code with an ADD FRIEND button. 18+ only (for both people).
Future<void> showUserQr(BuildContext context, AppUser u) async {
  if (store.iAmMinor) {
    showFailAlert(context, title: 'QR Code is locked 🔒', message: 'QR Codes unlock when you turn $kAdultAge.');
    return;
  }
  await showDialog<void>(context: context, builder: (_) => _QrDialog(u));
}

class _QrDialog extends StatefulWidget {
  final AppUser u;
  const _QrDialog(this.u);
  @override
  State<_QrDialog> createState() => _QrDialogState();
}

class _QrDialogState extends State<_QrDialog> {
  bool busy = false;

  /// The result is shown through the app's own navigator, so it still opens after this box has closed.
  void _tell(String? error, String name) {
    final root = appNavKey.currentContext;
    if (root == null) return;
    if (error != null) {
      showFailAlert(root, title: 'Could not add', message: error);
    } else {
      showDoneAlert(root, emoji: '🤝', title: 'Request sent!', message: 'Your friend request was sent to $name.');
    }
  }

  Future<void> _add() async {
    setState(() => busy = true);
    final name = widget.u.name;
    final e = await store.sendRequest(widget.u.username);
    if (!mounted) return;
    setState(() => busy = false);
    Navigator.pop(context);
    _tell(e, name);
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        final u = widget.u;
        final friend = store.isFriend(u.username);
        final sent = store.hasOutgoing(u.username);
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 30),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30), boxShadow: [
              BoxShadow(color: C.pink.withAlpha(50), blurRadius: 24, offset: const Offset(0, 8))
            ]),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(u.name, style: ts(19, w: FontWeight.w900)),
              Text('@${u.username}', style: ts(12.5, c: C.sub, w: FontWeight.w700)),
              const SizedBox(height: 12),
              QrImageView(data: 'wishfinder:friend:${u.username}', size: 200, backgroundColor: Colors.white),
              const SizedBox(height: 6),
              Text('Scan this code with WISH FINDER to add ${u.name}.', textAlign: TextAlign.center, style: ts(12, c: C.sub, w: FontWeight.w600)),
              const SizedBox(height: 12),
              if (friend) Text('You are friends ✓', style: ts(13.5, w: FontWeight.w900, c: C.green)) else if (sent) Text('Request sent ✓', style: ts(13.5, w: FontWeight.w900, c: C.sub)) else GradBtn(busy ? 'SENDING…' : 'ADD FRIEND', icon: Icons.person_add_alt_1, height: 46, fontSize: 15, onTap: busy ? null : _add),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('CLOSE')),
            ]),
          ),
        );
      });
}
