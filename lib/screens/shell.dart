import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'celebrate.dart';
import 'extras.dart';
import 'home.dart';
import 'collection.dart';
import 'profile.dart';
import 'search.dart';
import 'social.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const _icons = [
    Icons.home_rounded,
    Icons.chat_bubble_outline_rounded,
    Icons.search_rounded,
    Icons.collections_bookmark_rounded,
    Icons.person_outline_rounded,
  ];
  static const _labels = ['HOME', 'MESSAGES', 'SEARCH', 'WISH GALLERY', 'PROFILE'];
  static const List<Widget> _pages = [HomeScreen(), MessagesScreen(), SearchScreen(), WishCollectionScreen(), ProfileScreen()];

  final Set<int> _built = {0};
  Timer? _t;

  @override
  void initState() {
    super.initState();
    // Home first, then one more page every 120 ms until all are ready.
    _t = Timer.periodic(const Duration(milliseconds: 120), (t) {
      if (!mounted) return;
      final next = [for (var k = 0; k < _pages.length; k++) if (!_built.contains(k)) k];
      if (next.isEmpty) {
        t.cancel();
        return;
      }
      setState(() => _built.add(next.first));
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: store.tab,
      builder: (context, i, _) {
        _built.add(i);
        return Scaffold(
          drawer: const AppDrawer(),
          drawerEnableOpenDragGesture: i == 0,
          body: BirthdayGiftHost(
            child: SafeArea(
              bottom: false,
              child: IndexedStack(
                index: i,
                children: [
                  for (var k = 0; k < _pages.length; k++)
                    _built.contains(k) ? TickerMode(enabled: i == k, child: _pages[k]) : const SizedBox.shrink(),
                ],
              ),
            ),
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(240),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [BoxShadow(color: C.cyan.withAlpha(50), blurRadius: 18)],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                child: Live((c) => Row(children: [
                      for (var k = 0; k < 5; k++)
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => store.tab.value = k,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Stack(clipBehavior: Clip.none, children: [
                                  Icon(_icons[k], size: 30, color: i == k ? C.pink : C.cyanDark),
                                  if (k == 1 && store.unreadMessages > 0)
                                    Positioned(right: -2, top: -2, child: Container(width: 10, height: 10, decoration: const BoxDecoration(color: C.pink, shape: BoxShape.circle))),
                                  if (k == 4 && store.incoming.isNotEmpty)
                                    Positioned(right: -2, top: -2, child: Container(width: 10, height: 10, decoration: const BoxDecoration(color: C.pink, shape: BoxShape.circle))),
                                ]),
                                const SizedBox(height: 2),
                                FittedBox(child: Text(_labels[k], style: ts(11, w: FontWeight.w800, c: i == k ? C.pink : C.cyanDark))),
                                const SizedBox(height: 3),
                                Container(height: 3, width: 46, decoration: BoxDecoration(gradient: i == k ? C.pinkGrad : null, borderRadius: BorderRadius.circular(3))),
                              ]),
                            ),
                          ),
                        ),
                    ])),
              ),
            ),
          ),
        );
      },
    );
  }
}