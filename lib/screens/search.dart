import 'package:material_ui/material_ui.dart';
import '../actions.dart';
import '../badges.dart';
import '../mailbox_service.dart';
import '../minor.dart';
import '../models.dart';
import '../profile_lock.dart';
import '../safe_dispose.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';
import 'create_room.dart';
import 'explore.dart';
import 'lock_profile.dart';
import 'minor_notice.dart';
import 'profile.dart';
import 'social.dart';

// ---------------------------------------------------------------------------
// Action buttons on someone else's profile
// ---------------------------------------------------------------------------
class _ActionBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Gradient gradient;
  final VoidCallback onTap;
  const _ActionBtn(this.label, this.icon, this.gradient, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Ink(
          height: 46,
          decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(16)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, color: Colors.white, size: 18),
                    const SizedBox(width: 6),
                    Text(label, style: ts(13, w: FontWeight.w800, c: Colors.white)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class FriendActions extends StatelessWidget {
  final AppUser u;
  const FriendActions(this.u, {super.key});

  @override
  Widget build(BuildContext context) => Live((c) {
        if (u.username == store.me.username) return const SizedBox.shrink();
        final friend = store.isFriend(u.username);
        final contactable = store.canContact(u);
        final birthdayToday = contactable && store.canBirthdayWish(u);
        const grey = LinearGradient(colors: [
          Color(0xFF9AA5C4),
          Color(0xFFB8C0D8)
        ]);

        Widget friendState() {
          if (friend) return const SizedBox.shrink();
          if (store.hasIncoming(u.username)) {
            return Wrap(spacing: 8, runSpacing: 8, children: [
              GradBtn('ACCEPT', icon: Icons.check, height: 40, fontSize: 13, onTap: () {
                store.acceptRequest(u.username);
                toast(context, 'You and ${u.name} are now friends 🎉');
              }),
              GradBtn('REJECT', icon: Icons.close, gradient: grey, height: 40, fontSize: 13, onTap: () => store.rejectRequest(u.username)),
            ]);
          }
          if (store.hasOutgoing(u.username)) {
            return GradBtn('REQUEST SENT · CANCEL', icon: Icons.hourglass_top, height: 40, fontSize: 13, gradient: grey, onTap: () {
              store.cancelRequest(u.username);
              toast(context, 'Friend request cancelled');
            });
          }
          return GradBtn('ADD FRIEND', icon: Icons.person_add_alt_1, height: 40, fontSize: 13, onTap: () async {
            final e = await store.sendRequest(u.username);
            if (!context.mounted) return;
            if (e != null) {
              toast(context, e);
            } else {
              showDoneAlert(context, emoji: '🤝', title: 'Request sent!', message: 'Your friend request was sent to ${u.name}.');
            }
          });
        }

        final buttons = <Widget>[
          _ActionBtn('CUSTOM WISH', Icons.edit_note_rounded, C.cyanGrad, () => openCustomWish(context, u)),
          _ActionBtn('GIFT', Icons.card_giftcard, C.pinkGrad, () => openGift(context, u)),
          // a MESSAGE button only when free-text chat is allowed (both 18 or older)
          if (store.canChat(u)) _ActionBtn('MESSAGE', Icons.chat_bubble_rounded, C.cyanGrad, () => push(context, ChatScreen(u.username))),
        ];

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // BIRTHDAY WISH — large and highlighted, only on the birthday.
          if (birthdayToday)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(color: const Color(0xFFFF3F9F).withAlpha(110), blurRadius: 22, spreadRadius: 1, offset: const Offset(0, 6))
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  height: 62,
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [
                        Color(0xFFFF3F9F),
                        Color(0xFF3FD0F0)
                      ]),
                      borderRadius: BorderRadius.circular(16)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => openWish(context, u),
                    child: Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('🎂  BIRTHDAY WISH', style: ts(19, w: FontWeight.w900, c: Colors.white)),
                        Text('Earn +$kBirthdayWishBonus Wishes', style: ts(11, w: FontWeight.w700, c: Colors.white)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          if (contactable)
            Row(children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: buttons[i]),
              ],
            ]),
          if (!friend) ...[
            if (contactable) const SizedBox(height: 10),
            friendState(),
          ],
        ]);
      });
}

/// Brief search result row — tapping anywhere opens the full profile.
/// A protected profile shows only a lock; the 5-letter key is asked before it opens.
class UserCard extends StatelessWidget {
  final AppUser u;
  final String query;
  const UserCard(this.u, {super.key, this.query = ''});

  Widget _locked(BuildContext context) => GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        onTap: () => openProtectedProfile(context, u),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: C.pink.withAlpha(28), shape: BoxShape.circle),
            child: const Icon(Icons.lock_rounded, color: C.pinkDark, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('@${u.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w800)),
              Text('Protected profile — enter the 5-letter key', style: ts(12, c: C.sub, w: FontWeight.w600)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(gradient: C.pinkGrad, borderRadius: BorderRadius.circular(12)),
            child: Text('ENTER KEY', style: ts(11, w: FontWeight.w900, c: Colors.white)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: profileLock,
        builder: (context, _) => Live((c) {
          if (query.trim().isNotEmpty && profileLock.gate(u, query) == Gate.key) return _locked(context);
          // their birthday is judged by THEIR country's date
          final bToday = store.birthdayVisible(u) && store.isBirthdayToday(u);
          return GlassCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            onTap: () => push(context, UserProfileScreen(u.username)),
            gradient: bToday
                ? const LinearGradient(colors: [
                    Color(0xFFFFE0F1),
                    Color(0xFFD9F6FF)
                  ])
                : null,
            child: Row(children: [
              Avatar(u, size: 50),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NameWithTick(u, ts(16, w: FontWeight.w800), suffix: bToday ? ' 🎂' : ''),
                Text('@${u.username} · ID ${u.userId}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, c: C.sub)),
              ])),
              const SizedBox(width: 6),
              WishPill(u.wishes),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
            ]),
          );
        }),
      );
}

// ---------------------------------------------------------------------------
// Attractive pill tab bar (SEASON / CAREER)
// ---------------------------------------------------------------------------
class _PillTabs<T> extends StatelessWidget {
  final List<
      (
        T,
        String,
        IconData
      )> items;
  final T value;
  final ValueChanged<T> onChanged;
  const _PillTabs({required this.items, required this.value, required this.onChanged});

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
                  curve: Curves.easeOut,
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
                    Text(it.$2, style: ts(13, w: FontWeight.w800, c: it.$1 == value ? Colors.white : C.sub)),
                  ]),
                ),
              ),
            ),
        ]),
      );
}

// ---------------------------------------------------------------------------
// SEARCH tab: USER · ROOM · RANK · EXPLORE
// ---------------------------------------------------------------------------
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  int mode = 0;
  final ctrl = TextEditingController();
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void createRoom() => showCreateRoomSheet(context);

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 0, 8),
        child: Text(t, style: ts(14, w: FontWeight.w800, c: C.sub)),
      );

  @override
  Widget build(BuildContext context) {
    return Live((c) {
      final minor = store.iAmMinor;
      final roomsLocked = mode == 1 && minor;
      final searching = ctrl.text.trim().isNotEmpty;
      final users = mode != 0
          ? <AppUser>[]
          : searching
              ? store.searchUsers(ctrl.text)
              : store.friends;
      final rooms = (mode == 1 && !minor) ? store.searchRooms(ctrl.text) : <Room>[];

      return ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
        Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.search_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          const Expanded(child: GradientTitle('Search')),
        ]),
        const SizedBox(height: 14),
        PillTabs<int>(
          items: const [
            (
              0,
              'USER',
              Icons.person_search_rounded
            ),
            (
              1,
              'ROOM',
              Icons.groups_rounded
            ),
            (
              2,
              'RANK',
              Icons.emoji_events_rounded
            ),
            (
              3,
              'EXPLORE',
              Icons.explore_rounded
            ),
          ],
          value: mode,
          onChanged: (v) => setState(() {
            mode = v;
            ctrl.clear();
          }),
        ),
        const SizedBox(height: 14),
        if (roomsLocked) const MinorLockedNote(title: 'Wish Rooms are locked', message: kMinorRoomMessage),
        if (mode == 0 || (mode == 1 && !minor)) ...[
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(color: C.cyan.withAlpha(40), blurRadius: 14, offset: const Offset(0, 5))
              ],
            ),
            child: TextField(
              controller: ctrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: mode == 0 ? 'Search by User ID or username' : 'Search rooms by name or room number',
                prefixIcon: const Icon(Icons.search_rounded, color: C.pink),
                suffixIcon: ctrl.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(ctrl.clear)),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: C.pink.withAlpha(170), width: 1.5)),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (mode == 1 && !minor) Padding(padding: const EdgeInsets.only(bottom: 14), child: GradBtn('CREATE WISH ROOM', icon: Icons.add_circle_outline, gradient: C.cyanGrad, onTap: createRoom)),
        if (mode == 0 && !searching) _label('Your friends'),
        if (mode == 0 && searching && users.isNotEmpty) _label('${users.length} result${users.length == 1 ? '' : 's'}'),
        if (mode == 1 && rooms.isNotEmpty) _label('${rooms.length} room${rooms.length == 1 ? '' : 's'}'),
        if (mode == 0 && users.isEmpty) EmptyNote(searching ? 'No user found.' : 'No users found.'),
        if (mode == 1 && !minor && rooms.isEmpty) const EmptyNote('No Wish Rooms found. Create one!'),
        if (mode == 0)
          for (final u in users) UserCard(u, query: searching ? ctrl.text : ''),
        if (mode == 1)
          for (final r in rooms) _RoomRow(r),
        if (mode == 2) const GlobalRankingBody(),
        if (mode == 3) const ExploreBody(),
      ]);
    });
  }
}

// ---------------------------------------------------------------------------
// RANKING page
// ---------------------------------------------------------------------------
class GlobalRankingBody extends StatefulWidget {
  const GlobalRankingBody({super.key});
  @override
  State<GlobalRankingBody> createState() => _GlobalRankingBodyState();
}

class _GlobalRankingBodyState extends State<GlobalRankingBody> {
  bool season = true;
  String country = '';

  /// "12d left" · "5h left" · "30m left" — exact near the end of the season.
  String _left() {
    final d = seasonTimeLeft();
    if (d.inHours >= 24) return '${daysUntilSeasonEnd()}d left';
    if (d.inHours >= 1) return '${d.inHours}h left';
    return '${d.inMinutes.clamp(0, 59)}m left';
  }

  void _pickCountry() {
    final search = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => StatefulBuilder(builder: (sheet, setSheet) {
        final q = search.text.trim().toLowerCase();
        final list = kCountries.where((c) => q.isEmpty || c.name.toLowerCase().contains(q)).toList();
        return SizedBox(
          height: MediaQuery.of(sheet).size.height * 0.75,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 12 + MediaQuery.of(sheet).viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Filter by country', style: ts(20, w: FontWeight.w900)),
              const SizedBox(height: 10),
              TextField(controller: search, onChanged: (_) => setSheet(() {}), decoration: const InputDecoration(hintText: 'Search country', prefixIcon: Icon(Icons.search_rounded))),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(children: [
                  ListTile(
                    leading: const Text('🌍', style: TextStyle(fontSize: 22)),
                    title: const Text('All countries'),
                    trailing: country.isEmpty ? const Icon(Icons.check_circle, color: C.pink) : null,
                    onTap: () {
                      setState(() => country = '');
                      Navigator.pop(sheet);
                    },
                  ),
                  for (final c in list)
                    ListTile(
                      leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                      title: Text(c.name),
                      trailing: country == c.name ? const Icon(Icons.check_circle, color: C.pink) : null,
                      onTap: () {
                        setState(() => country = c.name);
                        Navigator.pop(sheet);
                      },
                    ),
                ]),
              ),
            ]),
          ),
        );
      }),
    ).whenComplete(() => disposeLater([
          search
        ]));
  }

  void _showRewards() {
    const rows = [
      [
        '🥇 1st',
        '10,000 Coins',
        'Diamond Badge · 1'
      ],
      [
        '🥈 2nd',
        '5,000 Coins',
        'Platinum Badge · 2'
      ],
      [
        '🥉 3rd',
        '3,000 Coins',
        'Gold Badge · 3'
      ],
      [
        '4th',
        '2,000 Coins',
        'Silver Badge · 4'
      ],
      [
        '5th',
        '1,000 Coins',
        'Bronze Badge · 5'
      ],
      [
        '6th – 100th',
        '500 Coins',
        'Badge with your position'
      ],
      [
        '101st – 1000th',
        '100 Coins',
        '—'
      ],
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Season rewards', style: ts(20, w: FontWeight.w900)),
          Text('Paid when the season ends', style: ts(12, c: C.sub)),
          const SizedBox(height: 10),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(width: 104, child: Text(r[0], style: ts(13, w: FontWeight.w800))),
                Expanded(child: Text(r[1], style: ts(13, w: FontWeight.w800, c: C.pinkDark))),
                Expanded(child: Text(r[2], style: ts(12, c: C.sub), textAlign: TextAlign.right)),
              ]),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Live((c) {
      final ranked = store.globalRanking(season: season, country: country.isEmpty ? null : country);
      final me = store.me;
      final myPos = store.globalPosition(me, season: season);
      final myCount = season ? me.seasonWishes : me.wishes;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _PillTabs<bool>(
          items: const [
            (
              true,
              'SEASON',
              Icons.calendar_month_rounded
            ),
            (
              false,
              'CAREER',
              Icons.public_rounded
            )
          ],
          value: season,
          onChanged: (v) => setState(() => season = v),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _ToolChip(icon: Icons.filter_alt_rounded, label: country.isEmpty ? 'All countries' : country, color: C.cyanDark, onTap: _pickCountry)),
          const SizedBox(width: 8),
          _ToolChip(icon: season ? Icons.timer_outlined : Icons.all_inclusive, label: season ? '${seasonLabel(currentSeasonKey())} · ${_left()}' : 'Career', color: C.pinkDark),
          if (season) ...[
            const SizedBox(width: 8),
            _ToolChip(icon: Icons.card_giftcard_rounded, label: 'Rewards', color: C.pinkDark, onTap: _showRewards),
          ],
        ]),
        if (!season)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
            child: Text('Career ranking has no rewards. The top 5 earn a shining tag for as long as they stay there ✨', style: ts(11.5, c: C.sub, w: FontWeight.w600)),
          ),
        const SizedBox(height: 10),
        _MyRankCard(me: me, pos: myPos, count: myCount),
        const SizedBox(height: 10),
        if (ranked.isEmpty) const EmptyNote('No ranked users here yet. Users with 0 Wishes are not ranked.') else _Podium(top: ranked.take(3).toList(), season: season),
        const SizedBox(height: 12),
        for (var i = 3; i < ranked.length; i++) _RankRow(ranked[i], i + 1, season),
      ]);
    });
  }
}

/// Slim pill used for the ranking filter / season info.
class _ToolChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  const _ToolChip({required this.icon, required this.label, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: StadiumBorder(side: BorderSide(color: color.withAlpha(90), width: 1.2)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w800, c: color))),
              if (onTap != null) Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: color),
            ]),
          ),
        ),
      );
}

/// "Your rank" card at the top of the ranking.
class _MyRankCard extends StatelessWidget {
  final AppUser me;
  final int pos, count;
  const _MyRankCard({required this.me, required this.pos, required this.count});

  @override
  Widget build(BuildContext context) {
    final admin = me.authUid == kAdminUid;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: C.heroGrad,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: C.pink.withAlpha(50), blurRadius: 16, offset: const Offset(0, 6))
        ],
      ),
      child: Row(children: [
        Avatar(me, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your rank', style: ts(12, c: Colors.white, w: FontWeight.w700)),
            Text(admin ? 'The admin is never ranked' : (pos == 0 ? 'Not ranked yet' : '#$pos'), style: ts((pos == 0 || admin) ? 16 : 24, w: FontWeight.w900, c: Colors.white)),
            if (pos == 0 && !admin) Text('Send a Birthday Wish to enter!', style: ts(11, c: Colors.white)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(18)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.favorite, color: C.pink, size: 16),
            const SizedBox(width: 5),
            Text(formatK(count), style: ts(16, w: FontWeight.w900)),
          ]),
        ),
      ]),
    );
  }
}

/// Top 3 on a podium: 1st in the middle (tallest), 2nd left, 3rd right.
class _Podium extends StatelessWidget {
  final List<AppUser> top;
  final bool season;
  const _Podium({required this.top, required this.season});

  Widget _slot(BuildContext context, int idx, double avatar, double pedestal) {
    if (idx >= top.length) return const SizedBox.shrink();
    final u = top[idx];
    final tier = kRankTiers[idx];
    final count = season ? u.seasonWishes : u.wishes;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => push(context, UserProfileScreen(u.username)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (idx == 0) const Text('👑', style: TextStyle(fontSize: 26)),
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: tier.colorDark.withAlpha(120), blurRadius: 14)
          ]),
          child: Avatar(u, size: avatar),
        ),
        const SizedBox(height: 6),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: NameWithTick(u, ts(13, w: FontWeight.w800), align: TextAlign.center)),
        const SizedBox(height: 2),
        Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.favorite, size: 12, color: C.pink),
          const SizedBox(width: 3),
          Text(formatK(count), style: ts(12, w: FontWeight.w800, c: C.pinkDark)),
        ]),
        const SizedBox(height: 8),
        Container(
          height: pedestal,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              tier.color,
              tier.colorDark
            ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Center(child: Text('${idx + 1}', style: ts(30, w: FontWeight.w900, c: Colors.white))),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              Color(0xFFFFF3FA),
              Color(0xFFEFFDFF)
            ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            border: Border.all(color: Colors.white, width: 1.5),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: _slot(context, 1, 62, 70)),
            const SizedBox(width: 6),
            Expanded(child: _slot(context, 0, 80, 96)),
            const SizedBox(width: 6),
            Expanded(child: _slot(context, 2, 56, 54)),
          ]),
        ),
      );
}

class _RankRow extends StatelessWidget {
  final AppUser u;
  final int position;
  final bool season;
  const _RankRow(this.u, this.position, this.season);

  @override
  Widget build(BuildContext context) {
    final tier = rankTierFor(position);
    final count = season ? u.seasonWishes : u.wishes;
    final mine = u.username == store.me.username;
    final country = '${u.nationality.isEmpty ? '🏳️' : flagFor(u.nationality)} ${u.nationality.isEmpty ? 'Unknown' : u.nationality}';

    // #4 and #5 keep their Silver / Bronze medal cards.
    if (tier != null) {
      return GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        onTap: () => push(context, UserProfileScreen(u.username)),
        gradient: LinearGradient(colors: [
          tier.color,
          Colors.white
        ], begin: Alignment.centerLeft, end: Alignment.centerRight),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: tier.colorDark),
            child: Text('$position', style: ts(16, w: FontWeight.w900, c: Colors.white)),
          ),
          const SizedBox(width: 10),
          RankedAvatar(u, size: 58),
          const SizedBox(width: 14),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tier.name.toUpperCase(), style: ts(11, w: FontWeight.w900, c: tier.colorDark)),
            NameWithTick(u, ts(17, w: FontWeight.w900)),
            Text(country, style: ts(12, c: C.sub)),
          ])),
          WishPill(count),
        ]),
      );
    }

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      onTap: () => push(context, UserProfileScreen(u.username)),
      gradient: mine
          ? const LinearGradient(colors: [
              Color(0xFFEFFDFF),
              Color(0xFFFFF3FA)
            ])
          : null,
      child: Row(children: [
        SizedBox(width: 34, child: Text('#$position', textAlign: TextAlign.center, style: ts(13, w: FontWeight.w800, c: C.sub))),
        const SizedBox(width: 8),
        Avatar(u, size: 42),
        const SizedBox(width: 10),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NameWithTick(u, ts(15, w: FontWeight.w700)),
          Text(country, style: ts(11, c: C.sub)),
        ])),
        WishPill(count),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Rooms
// ---------------------------------------------------------------------------
class _RoomRow extends StatelessWidget {
  final Room r;
  const _RoomRow(this.r);
  @override
  Widget build(BuildContext context) => GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        onTap: () => push(context, RoomScreen(r.id)),
        child: Row(children: [
          CircleAvatar(radius: 24, backgroundColor: Color(r.color), child: Text(r.emoji, style: const TextStyle(fontSize: 22))),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17, w: FontWeight.w800))),
              const SizedBox(width: 6),
              Icon(r.isPrivate ? Icons.lock_outline : Icons.public, size: 15, color: C.sub),
            ]),
            Text('Room #${r.roomNumber} · ${r.members.length} members · ${r.isPrivate ? 'Private' : 'Public'}', style: ts(12, c: C.sub)),
          ])),
          if (r.members.contains(store.me.username)) Padding(padding: const EdgeInsets.only(right: 6), child: Text('Joined', style: ts(12, w: FontWeight.w800, c: C.green))),
          const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
        ]),
      );
}

class RoomScreen extends StatefulWidget {
  final String id;
  const RoomScreen(this.id, {super.key});
  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  final addCtrl = TextEditingController();
  static const emojis = [
    '🎈',
    '🎂',
    '🎉',
    '🎁',
    '🥳',
    '🌟',
    '💖',
    '🎊',
    '🍰',
    '👑',
    '🔥',
    '🌈'
  ];
  static const colors = [
    0xFFFFD6EC,
    0xFFC8F1FF,
    0xFFFFE3A3,
    0xFFD6FFE0,
    0xFFE3D6FF,
    0xFFFFC8C8
  ];

  @override
  void dispose() {
    addCtrl.dispose();
    super.dispose();
  }

  // ---- actions live in the State, so `mounted` is the right check after an await ----
  Future<void> _acceptRequest(Room r, String name) async {
    await store.acceptJoinRequest(r, name);
    if (!mounted) return;
    toast(context, '${store.users[name]?.name ?? name} joined the room');
  }

  Future<void> _rejectRequest(Room r, String name) async {
    final ok = await confirmDialog(context, title: 'Reject request?', message: 'Reject ${store.users[name]?.name ?? name}\'s request to join "${r.name}"?', confirmLabel: 'Reject', danger: true);
    if (!ok || !mounted) return;
    await store.rejectJoinRequest(r, name);
  }

  Future<void> _removeMember(Room r, String m) async {
    final ok = await confirmDialog(context, title: 'Remove ${store.users[m]?.name ?? m}?', message: 'They will be removed from "${r.name}" and can no longer chat here.', confirmLabel: 'Remove', danger: true);
    if (!ok || !mounted) return;
    store.removeMember(r, m);
  }

  Future<void> _addMember(Room r) async {
    final e = await store.addMember(r, addCtrl.text);
    if (!mounted) return;
    toast(context, e ?? 'Member added');
    if (e == null) addCtrl.clear();
  }

  Future<void> _deleteRoom(Room r) async {
    final ok = await confirmDialog(context, title: 'Delete this room?', message: 'This permanently deletes "${r.name}" and its whole chat for everyone. This cannot be undone.', confirmLabel: 'Delete', danger: true);
    if (!ok || !mounted) return;
    Navigator.pop(context);
    store.deleteRoom(r);
  }

  Future<void> _leaveRoom(Room r) async {
    final ok = await confirmDialog(context, title: 'Leave "${r.name}"?', message: r.isPrivate ? 'You will need the Admin to accept a new request to join again.' : 'You can join again any time.', confirmLabel: 'Leave', danger: true);
    if (!ok || !mounted) return;
    Navigator.pop(context);
    store.leaveRoom(r);
  }

  void editRoom(Room r) {
    final name = TextEditingController(text: r.name);
    final bio = TextEditingController(text: r.bio);
    String emoji = r.emoji;
    int color = r.color;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => StatefulBuilder(builder: (sheet, setSheet) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(sheet).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Edit Room', style: ts(22, w: FontWeight.w800)),
              const SizedBox(height: 12),
              Text('Room picture', style: ts(13, w: FontWeight.w700, c: C.sub)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in emojis)
                  InkWell(
                    onTap: () => setSheet(() => emoji = e),
                    borderRadius: BorderRadius.circular(30),
                    child: CircleAvatar(radius: 24, backgroundColor: emoji == e ? C.pink.withAlpha(60) : Colors.grey.withAlpha(30), child: Text(e, style: const TextStyle(fontSize: 24))),
                  ),
              ]),
              const SizedBox(height: 12),
              Text('Background color', style: ts(13, w: FontWeight.w700, c: C.sub)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final col in colors)
                  InkWell(
                    onTap: () => setSheet(() => color = col),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(width: 36, height: 36, decoration: BoxDecoration(color: Color(col), shape: BoxShape.circle, border: Border.all(color: color == col ? C.pinkDark : Colors.transparent, width: 3))),
                  ),
              ]),
              const SizedBox(height: 14),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Room name')),
              const SizedBox(height: 12),
              TextField(controller: bio, maxLines: 2, decoration: const InputDecoration(labelText: 'Room bio')),
              const SizedBox(height: 16),
              GradBtn('SAVE', height: 48, fontSize: 16, onTap: () async {
                final e = await store.updateRoom(r, name: name.text, bio: bio.text, emoji: emoji, color: color);
                if (!sheet.mounted) return;
                if (e != null) {
                  toast(sheet, e);
                } else {
                  Navigator.pop(sheet);
                }
              }),
            ]),
          ),
        );
      }),
    ).whenComplete(() => disposeLater([
          name,
          bio
        ]));
  }

  Widget _joinArea(Room r) {
    final requested = r.joinRequests.contains(store.me.username);
    if (!r.isPrivate) {
      return GradBtn('JOIN ROOM', icon: Icons.login_rounded, height: 48, fontSize: 15, onTap: () async {
        final e = await store.joinPublicRoom(r);
        if (!mounted) return;
        toast(context, e ?? 'You joined "${r.name}" 🎉');
      });
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GlassCard(
        child: Row(children: [
          const Icon(Icons.lock_outline, color: C.cyanDark),
          const SizedBox(width: 10),
          Expanded(child: Text('This is a private room. The Room Admin must accept your join request.', style: ts(13, w: FontWeight.w700))),
        ]),
      ),
      const SizedBox(height: 10),
      if (requested)
        GradBtn('REQUEST SENT · CANCEL',
            icon: Icons.hourglass_top,
            height: 48,
            fontSize: 14,
            gradient: const LinearGradient(colors: [
              Color(0xFF9AA5C4),
              Color(0xFFB8C0D8)
            ]), onTap: () async {
          await store.cancelJoinRequest(r);
          if (mounted) toast(context, 'Join request cancelled');
        })
      else
        GradBtn('REQUEST TO JOIN', icon: Icons.send_rounded, height: 48, fontSize: 15, onTap: () async {
          final e = await store.requestToJoin(r);
          if (mounted) toast(context, e ?? 'Join request sent to the Room Admin');
        }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Live((c) {
      if (store.iAmMinor) {
        return Scaffold(appBar: AppBar(title: const Text('Wish Room')), body: const Padding(padding: EdgeInsets.all(14), child: MinorLockedNote(title: 'Wish Rooms are locked', message: kMinorRoomMessage)));
      }
      final matches = store.rooms.where((r) => r.id == widget.id);
      if (matches.isEmpty) {
        return Scaffold(appBar: AppBar(title: const Text('Wish Room')), body: const EmptyNote('This room no longer exists.'));
      }
      final r = matches.first;
      final admin = r.admin == store.me.username;
      final member = r.members.contains(store.me.username);
      final canSeeInside = member || !r.isPrivate;
      return Scaffold(
        appBar: AppBar(title: Text(r.name), actions: [
          if (admin) IconButton(tooltip: 'Edit room', icon: const Icon(Icons.edit_outlined), onPressed: () => editRoom(r)),
        ]),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          GlassCard(
            child: Column(children: [
              CircleAvatar(radius: 36, backgroundColor: Color(r.color), child: Text(r.emoji, style: const TextStyle(fontSize: 34))),
              const SizedBox(height: 8),
              Text(r.name, style: ts(20, w: FontWeight.w900)),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: C.cyan.withAlpha(40), borderRadius: BorderRadius.circular(12)),
                  child: Text('Room #${r.roomNumber}', style: ts(12, w: FontWeight.w800, c: C.cyanDark)),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: (r.isPrivate ? C.pink : C.green).withAlpha(35), borderRadius: BorderRadius.circular(12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(r.isPrivate ? Icons.lock_outline : Icons.public, size: 13, color: r.isPrivate ? C.pinkDark : C.green),
                    const SizedBox(width: 4),
                    Text(r.isPrivate ? 'Private' : 'Public', style: ts(12, w: FontWeight.w800, c: r.isPrivate ? C.pinkDark : C.green)),
                  ]),
                ),
              ]),
              const SizedBox(height: 8),
              Text(r.bio.isEmpty ? (admin ? 'Add a bio to tell members what this room is about.' : 'No bio yet.') : r.bio, textAlign: TextAlign.center, style: ts(13, c: C.sub)),
              const SizedBox(height: 8),
              Text(admin ? 'You are the Room Admin 👑' : 'Room Admin: @${r.admin}', style: ts(13, w: FontWeight.w700, c: C.pinkDark)),
            ]),
          ),
          const SizedBox(height: 12),
          if (!member) _joinArea(r),
          if (member) ...[
            GlassCard(
              child: Row(children: [
                Icon(r.adminsOnly ? Icons.lock_outline : Icons.chat_bubble_outline, color: C.cyanDark),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Admins only chat', style: ts(14, w: FontWeight.w700)),
                  Text(r.adminsOnly ? 'Only the Room Admin can send messages.' : 'All members can send messages.', style: ts(12, c: C.sub)),
                ])),
                if (admin)
                  Switch(
                      value: r.adminsOnly,
                      activeThumbColor: C.pink,
                      onChanged: (v) {
                        store.updateRoom(r, adminsOnly: v);
                      })
                else
                  Icon(r.adminsOnly ? Icons.lock : Icons.lock_open, color: C.sub, size: 20),
              ]),
            ),
            const SizedBox(height: 12),
            GradBtn('OPEN ROOM CHAT', icon: Icons.chat_bubble_rounded, height: 48, fontSize: 15, onTap: () => push(context, RoomChatScreen(r.id))),
          ],
          // ---- Admin: pending join requests ----
          if (admin && r.joinRequests.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Join requests (${r.joinRequests.length})', style: ts(18, w: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final name in r.joinRequests)
              if (store.users[name] != null)
                GlassCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Avatar(store.users[name]!, size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      NameWithTick(store.users[name]!, ts(15, w: FontWeight.w800)),
                      Text('@$name · wants to join', style: ts(12, c: C.sub)),
                    ])),
                    IconButton.filled(style: IconButton.styleFrom(backgroundColor: C.green), tooltip: 'Accept', onPressed: () => _acceptRequest(r, name), icon: const Icon(Icons.check, color: Colors.white)),
                    const SizedBox(width: 6),
                    IconButton.filled(style: IconButton.styleFrom(backgroundColor: Colors.red), tooltip: 'Reject', onPressed: () => _rejectRequest(r, name), icon: const Icon(Icons.close, color: Colors.white)),
                  ]),
                ),
          ],
          if (admin) ...[
            const SizedBox(height: 12),
            GlassCard(
              child: Row(children: [
                Expanded(child: TextField(controller: addCtrl, inputFormatters: usernameFormatters, decoration: const InputDecoration(hintText: 'Add user by username'))),
                const SizedBox(width: 8),
                GradBtn('Add', icon: Icons.person_add, height: 46, onTap: () => _addMember(r)),
              ]),
            ),
          ],
          if (canSeeInside) ...[
            const SizedBox(height: 12),
            Text('Members (${r.members.length})', style: ts(18, w: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final m in r.members)
              if (store.users[m] != null)
                GlassCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  onTap: () => push(context, UserProfileScreen(m)),
                  child: Row(children: [
                    Avatar(store.users[m]!, size: 46),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      NameWithTick(store.users[m]!, ts(16, w: FontWeight.w800)),
                      Text('@$m${m == r.admin ? ' · Admin' : ''}', style: ts(12, c: C.sub)),
                    ])),
                    if (admin && m != r.admin) IconButton(tooltip: 'Remove member', icon: const Icon(Icons.person_remove, color: C.pinkDark), onPressed: () => _removeMember(r, m)),
                  ]),
                ),
          ],
          const SizedBox(height: 12),
          if (admin) GradBtn('DELETE ROOM', icon: Icons.delete_outline, height: 46, onTap: () => _deleteRoom(r)) else if (member) GradBtn('LEAVE ROOM', icon: Icons.logout, height: 46, onTap: () => _leaveRoom(r)),
        ]),
      );
    });
  }
}
