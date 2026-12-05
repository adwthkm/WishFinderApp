import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

const String kAppName = 'Wish Finder';
const String kCompanyName = 'Starlit Labs'; // dummy company name — change it
const String kSite = 'https://wishfinder.example.com'; // dummy link — put your real website here

String sitePage(String path) => '$kSite$path';

/// Pages of your website (create them later).
final String kUrlManual = sitePage('/user-manual');
final String kUrlTestReport = sitePage('/test-report');
final String kUrlPrivacy = sitePage('/privacy-policy');
final String kUrlTerms = sitePage('/terms-and-conditions');
final String kUrlLicenses = sitePage('/open-source-licenses');
final String kUrlCredits = sitePage('/credits');
final String kUrlUpdates = sitePage('/updates');
final String kUrlReleaseNotes = sitePage('/release-notes');

/// Social media accounts of the app (dummy links).
final List<
    (
      String,
      String,
      FaIconData,
      Color
    )> kSocials = [
  (
    'Website',
    kSite,
    FontAwesomeIcons.globe,
    const Color(0xFF8E6BFF)
  ),
  (
    'Instagram',
    'https://instagram.com/wishfinderapp',
    FontAwesomeIcons.instagram,
    const Color(0xFFE1306C)
  ),
  (
    'Facebook',
    'https://facebook.com/wishfinderapp',
    FontAwesomeIcons.facebook,
    const Color(0xFF1877F2)
  ),
  (
    'X',
    'https://x.com/wishfinderapp',
    FontAwesomeIcons.xTwitter,
    const Color(0xFF111111)
  ),
  (
    'YouTube',
    'https://youtube.com/@wishfinder',
    FontAwesomeIcons.youtube,
    const Color(0xFFFF0000)
  ),
  (
    'Telegram',
    'https://t.me/wishfinder',
    FontAwesomeIcons.telegram,
    const Color(0xFF229ED9)
  ),
];

const String kStoryTitle = 'Never miss a birthday again';
const String kStory = '$kCompanyName started with a simple, very human problem: a friend forgot a birthday, '
    'and an apology message never feels as good as a wish on time.\n\n'
    'So we built $kAppName — a cheerful little corner of the internet where birthdays are never forgotten. '
    'See whose day is today, send a wish, a gift or a personal message, play a game with friends and collect '
    'rewards for every kind thing you do.\n\n'
    'We are a tiny team that believes small gestures make big memories. Thank you for being part of the party. 🎉';
