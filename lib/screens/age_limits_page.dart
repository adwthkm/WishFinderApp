import 'package:material_ui/material_ui.dart';
import '../minor.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Settings → "Under-18 limits": a plain explanation for teenagers, parents and everyone else.
class AgeLimitsScreen extends StatelessWidget {
  const AgeLimitsScreen({super.key});

  Widget _card(String emoji, String title, List<String> lines) => GlassCard(
        margin: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: ts(16.5, w: FontWeight.w900))),
          ]),
          const SizedBox(height: 8),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('•  ', style: ts(14, w: FontWeight.w900, c: C.pinkDark)),
                Expanded(child: Text(l, style: ts(13.5, c: C.ink))),
              ]),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Under-18 limits')),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              const Text('🛡️', style: TextStyle(fontSize: 34)),
              const SizedBox(width: 12),
              Expanded(child: Text('WISH FINDER is for people aged $kMinAge and older. Accounts of $kMinAge–${kAdultAge - 1} year olds have extra limits to keep them safe. This page is for parents, teenagers and everybody else.', style: ts(13, c: Colors.white, w: FontWeight.w700))),
            ]),
          ),
          const SizedBox(height: 14),
          _card('🚫', 'What an account under $kAdultAge cannot do', [
            'No free-text chat. Nobody can send them text messages, and they cannot send any.',
            'No Wish Rooms. They cannot join, create or be added to a room.',
            'No phone photo and no profile banner. They choose an emoji avatar.',
            'Stories are text and colour only, no photos.',
            'No social media links, no website, no Place and no Marital Status on the profile.',
            'No "Chat with a friend" daily task (the daily bonus needs the other 5 tasks).',
            'No QR code: they can neither show nor scan one.',
          ]),
          _card('✅', 'What they can still do', [
            'Send and receive Birthday Wishes, Custom Wishes and Gifts. They appear as cards, which cannot carry free text between a teenager and an adult chat.',
            'Play games with friends and react to friends\' stories.',
            'Earn Coins, collect rewards in the Mailbox and join the monthly ranking.',
            'Get Memory cards after their birthday.',
          ]),
          _card('🔎', 'Who can find them', [
            'Accounts under $kAdultAge never appear in Explore or in friend suggestions.',
            'Their profile is always protected by a 5-letter key: to open it from Search, a person must type the full username or User ID and then the key. They cannot turn this off before $kAdultAge.',
            'Nobody who is not a friend can see more than the public profile.',
          ]),
          _card('🎂', 'When do the limits end?', [
            'Automatically on the 18th birthday. Nothing needs to be done.',
            'Your date of birth is locked when you sign up and cannot be changed.',
          ]),
          _card('👨‍👩‍👧', 'For parents', [
            'You can see everything your teenager does in the app by looking at their screen together. Talk about who they accept as friends.',
            'Teach them never to share a phone number, address, OTP, password or bank / card details. The app warns about this too.',
            'Every story, chat message and room message has a flag button. Reports go to our Support Team.',
            'You can block a person from their profile (⋮ menu) and report them.',
            'To close an account, use Settings → Email & Password → Delete Account. If you cannot, write to $kOfficialEmail with the username and we will help.',
          ]),
          _card('🧹', 'Rules for everybody', [
            'Hate speech, bullying and threats are not allowed. Bad words are hidden as ****.',
            'Accounts that break the rules can be suspended or disabled. You always see the reason and can appeal.',
          ]),
          Center(child: Text('Questions? $kOfficialEmail', style: ts(12.5, c: C.sub, w: FontWeight.w700))),
        ]),
      );
}
