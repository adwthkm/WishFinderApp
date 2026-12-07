import '../extra_links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_info.dart';
import '../brand_switcher.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

Future<void> openLink(BuildContext context, String url) async {
  try {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showFailAlert(context, title: 'Cannot open the link', message: 'Please try again later.');
  } catch (_) {
    if (context.mounted) showFailAlert(context, title: 'Cannot open the link', message: 'Please try again later.');
  }
}

Future<
    ({
      String version,
      String build
    })> _version() async {
  try {
    final i = await PackageInfo.fromPlatform();
    return (
      version: i.version,
      build: i.buildNumber
    );
  } catch (_) {
    return (
      version: '1.0.0',
      build: '1'
    );
  }
}

Widget _head(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 0, 8),
      child: Text(t, style: ts(16, w: FontWeight.w900, c: C.pinkDark)),
    );

Widget _tile(BuildContext context, IconData icon, String title, String sub, String url, {Color color = C.cyanDark}) => GlassCard(
      margin: const EdgeInsets.only(bottom: 8),
      onTap: () => openLink(context, url),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ts(14.5, w: FontWeight.w800)),
            Text(sub, style: ts(11.5, c: C.sub, w: FontWeight.w600)),
          ]),
        ),
        const Icon(Icons.open_in_new_rounded, color: C.sub, size: 18),
      ]),
    );

Widget _versionChip(
        ({
          String version,
          String build
        }) v) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(16), boxShadow: [
        BoxShadow(color: C.pink.withAlpha(60), blurRadius: 10)
      ]),
      child: Text('Version ${v.version} · Build ${v.build}', style: ts(13, w: FontWeight.w900, c: Colors.white)),
    );

// ---------------------------------------------------------------------------
// ABOUT WISH FINDER
// ---------------------------------------------------------------------------
class AboutWishFinderScreen extends StatelessWidget {
  const AboutWishFinderScreen({super.key});

  /// The website and social media accounts: small, all in ONE line.
  Widget _socialLine(BuildContext context) => GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: LayoutBuilder(builder: (c, box) {
          final n = kSocials.length;
          final size = ((box.maxWidth - 8.0 * (n - 1)) / n).clamp(30.0, 40.0);
          return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final s in kSocials)
              Tooltip(
                message: s.$1,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => openLink(context, s.$2),
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: s.$4.withAlpha(120), width: 1.4),
                      boxShadow: [
                        BoxShadow(color: s.$4.withAlpha(40), blurRadius: 6, offset: const Offset(0, 3))
                      ],
                    ),
                    child: Center(child: FaIcon(s.$3, color: s.$4, size: size * 0.5)),
                  ),
                ),
              ),
          ]);
        }),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('About $kAppName', Icons.info_outline_rounded)),
        body: FutureBuilder<
            ({
              String version,
              String build
            })>(
          future: _version(),
          builder: (context, snap) {
            final v = snap.data ??
                (
                  version: '…',
                  build: '…'
                );
            return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 30), children: [
              // logo and icon, switching softly
              Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xFFDDF4FE),
                    Color(0xFFFFFFFF),
                    Color(0xFFFFE6F3)
                  ], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(color: C.cyan.withAlpha(50), blurRadius: 18, offset: const Offset(0, 8))
                  ],
                ),
                child: Column(children: [
                  const BrandSwitcher(height: 150),
                  const SizedBox(height: 6),
                  _versionChip(v),
                  const SizedBox(height: 8),
                  Text('by $kCompanyName', style: ts(12.5, c: C.sub, w: FontWeight.w700)),
                ]),
              ),
              _head('Find us online'),
              _socialLine(context),
              _head('Help'),
              _tile(context, Icons.menu_book_rounded, 'User Manual', 'How to use $kAppName', kUrlManual),
              _tile(context, Icons.fact_check_rounded, 'Test Report', 'How we test the app', kUrlTestReport, color: C.pinkDark),
              _head('Legal'),
              _tile(context, Icons.privacy_tip_rounded, 'Privacy Policy', 'How we protect your data', kUrlPrivacy),
              _tile(context, Icons.gavel_rounded, 'Terms & Conditions', 'The rules of using the app', kUrlTerms, color: C.pinkDark),
              _tile(context, Icons.copyright_rounded, 'Copyright', 'Copyright and content rights', kUrlCopyright),
              _tile(context, Icons.code_rounded, 'Open-Source Licenses', 'Software we are grateful for', kUrlLicenses),
              _head('Thanks'),
              _tile(context, Icons.favorite_rounded, 'Credits', 'The people and tools behind the app', kUrlCredits, color: C.pinkDark),
              const SizedBox(height: 18),
              Center(child: Text('© ${DateTime.now().year} $kCompanyName · Made with love', style: ts(12, c: C.sub, w: FontWeight.w600))),
            ]);
          },
        ),
      );
}

// ---------------------------------------------------------------------------
// ABOUT UPDATES
// ---------------------------------------------------------------------------
class AboutUpdatesScreen extends StatelessWidget {
  const AboutUpdatesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Updates', Icons.system_update_rounded)),
        body: FutureBuilder<
            ({
              String version,
              String build
            })>(
          future: _version(),
          builder: (context, snap) {
            final v = snap.data ??
                (
                  version: '…',
                  build: '…'
                );
            return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 30), children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xFFFF6BBA),
                    Color(0xFF8E8CFF),
                    Color(0xFF3FD0F0)
                  ], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(color: C.pink.withAlpha(60), blurRadius: 18, offset: const Offset(0, 8))
                  ],
                ),
                child: Column(children: [
                  const Icon(Icons.system_update_alt_rounded, color: Colors.white, size: 44),
                  const SizedBox(height: 8),
                  Text('Current version', style: ts(13, w: FontWeight.w700, c: Colors.white)),
                  const SizedBox(height: 2),
                  Text(v.version, style: ts(40, w: FontWeight.w900, c: Colors.white)),
                  Text('Build ${v.build}', style: ts(13, w: FontWeight.w800, c: Colors.white)),
                ]),
              ),
              const SizedBox(height: 16),
              GradBtn('CHECK FOR UPDATES', icon: Icons.refresh_rounded, height: 52, fontSize: 16, onTap: () => openLink(context, kUrlUpdates)),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('Opens our website, where the newest version of the app is published.', textAlign: TextAlign.center, style: ts(12, c: C.sub, w: FontWeight.w600)),
              ),
              _head("What's new"),
              _tile(context, Icons.new_releases_rounded, "What's New / Release Notes", 'See what changed in each version', kUrlReleaseNotes, color: C.pinkDark),
            ]);
          },
        ),
      );
}
