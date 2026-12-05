import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../clock.dart';
import '../error_reporter.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'friend_suggestions.dart';

/// Wraps the main screen. A NEW account (made in the last 3 days) sees the tour once.
/// Skipping or finishing it removes it for good; older accounts never see it.
class TourHost extends StatefulWidget {
  final Widget child;
  const TourHost({super.key, required this.child});
  @override
  State<TourHost> createState() => _TourHostState();
}

class _TourHostState extends State<TourHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    final u = store.user;
    if (u == null) return;
    final key = 'tour_done_${u.username}';
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(key) == true) return;
      // an older account never gets the tour
      if (clock.now.difference(u.createdAt).inDays >= 3) {
        await prefs.setBool(key, true);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      final go = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => const _TourDialog());
      await prefs.setBool(key, true); // skipped or finished: gone for good
      if (go == true && mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FriendSuggestionsScreen()));
      }
    } catch (e, s) {
      reportError(e, s, where: 'welcome tour');
      try {
        await prefs?.setBool(key, true);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _TourDialog extends StatefulWidget {
  const _TourDialog();
  @override
  State<_TourDialog> createState() => _TourDialogState();
}

class _TourDialogState extends State<_TourDialog> {
  final pc = PageController();
  int page = 0;

  static const slides = [
    (
      '🎂',
      'Welcome to WISH FINDER',
      'Never miss a birthday. Send Birthday Wishes, earn Wishes and climb the monthly ranking.'
    ),
    (
      '👥',
      'Start with friends',
      'Add friends from the suggestions or invite them. Only your friends see your stories.'
    ),
    (
      '🎁',
      'Wishes, Gifts & Coins',
      'A Birthday Wish can be sent on the person\'s birthday. Finish Daily Tasks and collect your Coins in the Mailbox.'
    ),
    (
      '💖',
      'Memories & safety',
      'After your birthday you get a card to share. Use the flag button to report anything, and read the limits for under-18 accounts in Settings.'
    ),
  ];

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = page == slides.length - 1;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 460),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Colors.white,
            Color(0xFFF1FAFF)
          ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Skip', style: ts(14, w: FontWeight.w800, c: C.sub)))),
          Flexible(
            child: SizedBox(
              height: 250,
              child: PageView.builder(
                controller: pc,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => page = i),
                itemBuilder: (_, i) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(slides[i].$1, style: const TextStyle(fontSize: 62)),
                  const SizedBox(height: 14),
                  Text(slides[i].$2, textAlign: TextAlign.center, style: ts(22, w: FontWeight.w900)),
                  const SizedBox(height: 10),
                  Text(slides[i].$3, textAlign: TextAlign.center, style: ts(14, c: C.sub, w: FontWeight.w600)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == page ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(color: i == page ? C.pink : C.sub.withAlpha(70), borderRadius: BorderRadius.circular(6)),
              ),
          ]),
          const SizedBox(height: 14),
          if (last) ...[
            GradBtn('FIND FRIENDS', icon: Icons.group_add_rounded, height: 50, fontSize: 15, onTap: () => Navigator.pop(context, true)),
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Start exploring', style: ts(14, w: FontWeight.w800, c: C.cyanDark))),
          ] else
            GradBtn('NEXT', icon: Icons.arrow_forward_rounded, height: 50, fontSize: 15, onTap: () => pc.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOut)),
        ]),
      ),
    );
  }
}
