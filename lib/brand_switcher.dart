import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'screens/branding.dart';

const String kAppIconAsset = 'assets/images/app_icon.png';
const String kLogoAsset = 'assets/images/logo.png';

/// Shows the word logo and the heart-and-magnifier icon one after the other:
/// the current one fades out softly, then the other fades in. Slow and smooth.
/// If the icon file is missing, only the logo is shown.
class BrandSwitcher extends StatefulWidget {
  final double height;
  final Duration interval; // how long each one stays
  final Duration fade; // each soft fade (out, then in)
  final double iconScale; // icon height compared with the logo height
  final Alignment alignment;
  const BrandSwitcher({
    super.key,
    this.height = 44,
    this.interval = const Duration(seconds: 6),
    this.fade = const Duration(milliseconds: 900),
    this.iconScale = 0.95,
    this.alignment = Alignment.center,
  });

  @override
  State<BrandSwitcher> createState() => _BrandSwitcherState();
}

class _BrandSwitcherState extends State<BrandSwitcher> {
  Timer? _t;
  bool _icon = false, _has = true, _busy = false, _pre = false;
  double _op = 1;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(widget.interval, (_) => _swap());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_pre) {
      _pre = true;
      precacheImage(const AssetImage(kLogoAsset), context, onError: (e, s) {});
      precacheImage(const AssetImage(kAppIconAsset), context, onError: (e, s) {
        if (mounted) setState(() => _has = false);
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _swap() async {
    if (!mounted || !_has || _busy) return;
    _busy = true;
    setState(() => _op = 0); // fade out softly
    await Future<void>.delayed(widget.fade);
    if (!mounted) return;
    setState(() {
      _icon = !_icon; // swap while invisible
      _op = 1; // fade the new one in
    });
    await Future<void>.delayed(widget.fade);
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    return SizedBox(
      width: h * 1.3,
      height: h,
      child: Align(
        alignment: widget.alignment,
        child: AnimatedOpacity(
          opacity: _op,
          duration: widget.fade,
          curve: Curves.easeInOutCubic,
          child: AnimatedScale(
            scale: _op == 1 ? 1 : 0.94,
            duration: widget.fade,
            curve: Curves.easeInOutCubic,
            child: (_icon && _has) ? Image.asset(kAppIconAsset, height: h * widget.iconScale, fit: BoxFit.contain) : AppLogo(height: h),
          ),
        ),
      ),
    );
  }
}
