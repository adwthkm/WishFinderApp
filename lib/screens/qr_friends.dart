import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../minor.dart';
import '../profile_lock.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';
import 'profile.dart';

const String _prefix = 'wishfinder:friend:';

/// QR codes to add friends. 18+ only: an account under 18 can neither show nor scan one.
class QrFriendsScreen extends StatefulWidget {
  const QrFriendsScreen({super.key});
  @override
  State<QrFriendsScreen> createState() => _QrFriendsScreenState();
}

class _QrFriendsScreenState extends State<QrFriendsScreen> {
  int tab = 0;
  MobileScannerController? _cam;
  bool _busy = false;

  @override
  void dispose() {
    _cam?.dispose();
    super.dispose();
  }

  void _setTab(int v) {
    _cam?.dispose();
    _cam = null;
    if (v == 1 && !kIsWeb) {
      _cam = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates, formats: const [
        BarcodeFormat.qrCode
      ]);
    }
    setState(() => tab = v);
  }

  Future<void> _onDetect(BarcodeCapture cap) async {
    if (_busy || store.user == null) return;
    String? raw;
    for (final b in cap.barcodes) {
      if (b.rawValue != null) {
        raw = b.rawValue;
        break;
      }
    }
    if (raw == null) return;
    _busy = true;
    final m = RegExp(r'^wishfinder:friend:([a-z0-9_.]{3,20})$').firstMatch(raw.trim());
    if (m == null) {
      toast(context, 'This is not a WISH FINDER code.');
      await Future<void>.delayed(const Duration(seconds: 2));
      _busy = false;
      return;
    }
    final name = m.group(1)!;
    if (name == store.me.username) {
      toast(context, 'That is your own code 😄');
      await Future<void>.delayed(const Duration(seconds: 2));
      _busy = false;
      return;
    }
    final u = await store.fetchUser(name);
    if (!mounted) return;
    String? problem;
    if (u == null || store.isHidden(name)) {
      problem = 'This user was not found.';
    } else if (isMinorUser(u)) {
      problem = 'This account cannot be added with a QR code.';
    } else if (!store.canContact(u)) {
      problem = 'You cannot add this user.';
    }
    if (problem != null) {
      toast(context, problem);
      await Future<void>.delayed(const Duration(seconds: 2));
      _busy = false;
      return;
    }
    profileLock.unlock(name); // you were with them in person: no key needed
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserProfileScreen(name)));
    _busy = false;
  }

  Widget _locked() => Scaffold(
        appBar: AppBar(title: const Text('QR CODE')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 110, height: 110, decoration: BoxDecoration(color: C.sub.withAlpha(30), shape: BoxShape.circle), child: const Icon(Icons.lock_rounded, size: 56, color: C.sub)),
              const SizedBox(height: 18),
              Text('QR code is locked 🔒', style: ts(22, w: FontWeight.w900)),
              const SizedBox(height: 10),
              Text('Showing and scanning QR codes unlocks when you turn $kAdultAge. You can still add friends by typing their full username or User ID in Search.', textAlign: TextAlign.center, style: ts(14, c: C.sub, w: FontWeight.w600)),
            ]),
          ),
        ),
      );

  Widget _myCode() {
    final me = store.me;
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), boxShadow: [
          BoxShadow(color: C.pink.withAlpha(40), blurRadius: 18, offset: const Offset(0, 8))
        ]),
        child: Column(children: [
          QrImageView(data: '$_prefix${me.username}', size: 240, backgroundColor: Colors.white),
          const SizedBox(height: 8),
          Text(me.name, style: ts(20, w: FontWeight.w900)),
          Text('@${me.username} · ID ${me.userId}', style: ts(13, c: C.sub, w: FontWeight.w700)),
        ]),
      ),
      const SizedBox(height: 14),
      Text('Let a friend scan this code with WISH FINDER. Their phone opens your profile with the ADD FRIEND button.', textAlign: TextAlign.center, style: ts(12.5, c: C.sub, w: FontWeight.w600)),
      const SizedBox(height: 14),
      GradBtn('SHARE MY ID', icon: Icons.ios_share_rounded, height: 48, fontSize: 15, gradient: C.cyanGrad, onTap: () => Share.share('Add me on WISH FINDER 🎂 @${me.username} (User ID ${me.userId})')),
    ]);
  }

  Widget _scan() {
    if (kIsWeb || _cam == null) {
      return const EmptyNote('Scanning works in the phone app, not in the browser.');
    }
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: SizedBox(
          width: double.infinity,
          height: 340,
          child: MobileScanner(
            controller: _cam,
            onDetect: _onDetect,
            errorBuilder: (context, error, child) => Container(
              color: Colors.black,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(20),
              child: Text('The camera could not start. Allow the camera for WISH FINDER in your phone settings.', textAlign: TextAlign.center, style: ts(13, c: Colors.white, w: FontWeight.w700)),
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Text('Point the camera at a friend\'s WISH FINDER QR code.', textAlign: TextAlign.center, style: ts(13, c: C.sub, w: FontWeight.w700)),
    ]);
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        if (store.user == null) return const SizedBox.shrink();
        if (store.iAmMinor) return _locked();
        return Scaffold(
          appBar: AppBar(title: const Text('QR CODE')),
          body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
            PillTabs<int>(
              items: const [
                (
                  0,
                  'MY CODE',
                  Icons.qr_code_2_rounded
                ),
                (
                  1,
                  'SCAN',
                  Icons.qr_code_scanner_rounded
                )
              ],
              value: tab,
              onChanged: _setTab,
            ),
            const SizedBox(height: 16),
            tab == 0 ? _myCode() : _scan(),
          ]),
        );
      });
}
