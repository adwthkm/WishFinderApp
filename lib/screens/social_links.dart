import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../error_reporter.dart';
import '../mailbox_service.dart';
import '../minor.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

FaIconData socialIcon(String id) {
  switch (id) {
    case 'instagram':
      return FontAwesomeIcons.instagram;
    case 'facebook':
      return FontAwesomeIcons.facebook;
    case 'x':
      return FontAwesomeIcons.xTwitter;
    case 'linkedin':
      return FontAwesomeIcons.linkedin;
    case 'discord':
      return FontAwesomeIcons.discord;
    default:
      return FontAwesomeIcons.globe; // website
  }
}

Color socialColor(String id) {
  switch (id) {
    case 'instagram':
      return const Color(0xFFE1306C);
    case 'facebook':
      return const Color(0xFF1877F2);
    case 'x':
      return const Color(0xFF111111);
    case 'linkedin':
      return const Color(0xFF0A66C2);
    case 'discord':
      return const Color(0xFF5865F2);
    default:
      return const Color(0xFF8E6BFF); // website
  }
}

/// A website link is a privilege of verified accounts (and the admin).
bool mayShowWebsite(AppUser u) => u.verified || u.authUid == kAdminUid;

/// The round link icons of a profile. A link is checked again before it opens.
/// Accounts under 18 show none.
class SocialLinksRow extends StatelessWidget {
  final AppUser u;
  final bool showHintWhenEmpty;
  const SocialLinksRow(this.u, {super.key, this.showHintWhenEmpty = false});

  Future<void> _open(BuildContext context, SocialPlatform p, String url) async {
    if (validateSocialUrl(p, url) != null) {
      toast(context, 'This link was blocked to keep you safe.');
      return;
    }
    try {
      final ok = await launchUrl(Uri.parse(normalizeSocialUrl(url)), mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) toast(context, 'Could not open the link.');
    } catch (e, s) {
      reportError(e, s, where: 'open link');
      if (context.mounted) toast(context, 'Could not open the link.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final minor = isMinorUser(u);
    final items = minor
        ? <SocialPlatform>[]
        : [
            for (final p in kSocialPlatforms)
              if ((u.socialLinks[p.id] ?? '').trim().isNotEmpty && (p.id != 'website' || mayShowWebsite(u))) p,
          ];
    if (items.isEmpty) {
      if (!showHintWhenEmpty) return const SizedBox.shrink();
      final hint = minor ? 'Social links unlock when you turn $kAdultAge.' : (mayShowWebsite(u) ? 'No links yet. Add your social links and website in Edit Profile.' : 'No links yet. Add your social media links in Edit Profile.');
      return Text(hint, style: ts(12.5, c: C.sub, w: FontWeight.w600));
    }
    return Wrap(spacing: 14, runSpacing: 12, children: [
      for (final p in items)
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _open(context, p, u.socialLinks[p.id]!),
          child: SizedBox(
            width: 64,
            child: Column(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: socialColor(p.id).withAlpha(120), width: 1.6),
                  boxShadow: [
                    BoxShadow(color: socialColor(p.id).withAlpha(45), blurRadius: 10, offset: const Offset(0, 4))
                  ],
                ),
                child: Center(child: FaIcon(socialIcon(p.id), color: socialColor(p.id), size: 24)),
              ),
              const SizedBox(height: 4),
              Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, w: FontWeight.w700, c: C.sub)),
            ]),
          ),
        ),
    ]);
  }
}
