import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../widgets.dart';

/// The WISH FINDER logo (assets/images/logo.png — a transparent PNG, so it
/// sits cleanly on any background). [height] is its height; the width follows
/// the picture. If the file is missing, the app name is drawn as text instead.
class AppLogo extends StatelessWidget {
  final double height;
  const AppLogo({super.key, this.height = 50});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/logo.png',
        height: height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => SizedBox(height: height, child: const FittedBox(child: WishLogo())),
      );
}

/// Square brand tile used in page headers (same look as the Search and
/// Wish Gallery tabs): gradient tile + a page icon, with the small WISH
/// FINDER heart badge in the corner.
/// Square brand tile used in page headers: gradient tile + a page icon.
class LogoMark extends StatelessWidget {
  final double size;
  final IconData icon;
  const LogoMark({super.key, this.size = 48, this.icon = Icons.favorite_rounded});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: C.heroGrad,
          borderRadius: BorderRadius.circular(size * 0.33),
          boxShadow: [
            BoxShadow(color: C.pink.withAlpha(60), blurRadius: 10, offset: const Offset(0, 4))
          ],
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.54),
      );
}

/// A modern gradient heading used by every page title.
class GradientTitle extends StatelessWidget {
  final String text;
  final double size;
  const GradientTitle(this.text, {super.key, this.size = 26});
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(colors: [
          Color(0xFFFF3F9F),
          Color(0xFF8E6BFF),
          Color(0xFF1AAEF5)
        ]).createShader(r),
        child: Text(
          text.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, letterSpacing: 1.3, height: 1.1, color: Colors.white),
        ),
      );
}

/// App-bar title with a small logo tile: use as `AppBar(title: const AppTitle('Friends', Icons.groups_rounded))`.
class AppTitle extends StatelessWidget {
  final String text;
  final IconData icon;
  const AppTitle(this.text, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        LogoMark(size: 34, icon: icon),
        const SizedBox(width: 14),
        Flexible(child: GradientTitle(text, size: 20)),
      ]);
}

/// Page header: logo tile + modern gradient title (+ optional trailing widget).
/// [subtitle] is kept so old calls still compile, but it is no longer shown.
class PageHeader extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final Widget? trailing;
  const PageHeader({super.key, required this.title, this.subtitle = '', this.icon = Icons.favorite_rounded, this.trailing});
  @override
  Widget build(BuildContext context) => Row(children: [
        LogoMark(icon: icon),
        const SizedBox(width: 14),
        Expanded(child: GradientTitle(title)),
        if (trailing != null) trailing!,
      ]);
}

/// Pink-highlight pill tabs (same look as the Search tab).
class PillTabs<T> extends StatelessWidget {
  final List<
      (
        T,
        String,
        IconData
      )> items;
  final T value;
  final ValueChanged<T> onChanged;
  const PillTabs({super.key, required this.items, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(235),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: [
            BoxShadow(color: C.cyan.withAlpha(45), blurRadius: 14, offset: const Offset(0, 5))
          ],
        ),
        child: Row(children: [
          for (final it in items)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(it.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    gradient: it.$1 == value ? C.pinkGrad : null,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: it.$1 == value
                        ? [
                            BoxShadow(color: C.pink.withAlpha(90), blurRadius: 10, offset: const Offset(0, 4))
                          ]
                        : null,
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(it.$3, size: 19, color: it.$1 == value ? Colors.white : C.sub),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(it.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w800, c: it.$1 == value ? Colors.white : C.sub)),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      );
}
