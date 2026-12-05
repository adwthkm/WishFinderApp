import 'package:material_ui/material_ui.dart';
import '../safe_dispose.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

const List<String> _roomEmojis = [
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

/// "Create Wish Room": a bottom sheet with a picture, name, short
/// description and two big PUBLIC / PRIVATE cards.
Future<void> showCreateRoomSheet(BuildContext context) {
  final name = TextEditingController(), bio = TextEditingController();
  var emoji = _roomEmojis.first;
  var isPrivate = false;
  var busy = false;
  String? error;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (sheet) => StatefulBuilder(builder: (sheet, setSheet) {
      Widget kind(bool priv, IconData icon, String title, String sub) {
        final sel = isPrivate == priv;
        return Expanded(
          child: GestureDetector(
            onTap: () => setSheet(() => isPrivate = priv),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: sel
                    ? const LinearGradient(colors: [
                        Color(0xFFFF3F9F),
                        Color(0xFFFF6BBA)
                      ])
                    : null,
                color: sel ? null : C.cyan.withAlpha(18),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: sel ? Colors.transparent : C.cyan.withAlpha(110), width: 1.3),
                boxShadow: sel
                    ? [
                        BoxShadow(color: C.pink.withAlpha(80), blurRadius: 12, offset: const Offset(0, 5))
                      ]
                    : null,
              ),
              child: Column(children: [
                Icon(icon, color: sel ? Colors.white : C.cyanDark, size: 26),
                const SizedBox(height: 4),
                Text(title, style: ts(14, w: FontWeight.w900, c: sel ? Colors.white : C.ink)),
                const SizedBox(height: 2),
                Text(sub, textAlign: TextAlign.center, style: ts(11, w: FontWeight.w600, c: sel ? Colors.white : C.sub)),
              ]),
            ),
          ),
        );
      }

      return Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.of(sheet).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5)))),
            const SizedBox(height: 14),
            Row(children: [
              Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(20)),
                child: Text(emoji, style: const TextStyle(fontSize: 30)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Create a Wish Room', style: ts(21, w: FontWeight.w900)),
                  Text('A place to chat and celebrate together', style: ts(12, c: C.sub, w: FontWeight.w600)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Text('Room picture', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in _roomEmojis)
                GestureDetector(
                  onTap: () => setSheet(() => emoji = e),
                  child: CircleAvatar(radius: 21, backgroundColor: emoji == e ? C.pink.withAlpha(70) : Colors.grey.withAlpha(30), child: Text(e, style: const TextStyle(fontSize: 21))),
                ),
            ]),
            const SizedBox(height: 14),
            TextField(controller: name, maxLength: 40, decoration: const InputDecoration(hintText: 'Room name (at least 3 characters)', prefixIcon: Icon(Icons.edit_rounded), counterText: '')),
            const SizedBox(height: 10),
            TextField(controller: bio, maxLength: 120, maxLines: 2, decoration: const InputDecoration(hintText: 'What is this room about? (optional)', prefixIcon: Icon(Icons.notes_rounded), counterText: '')),
            const SizedBox(height: 14),
            Text('Who can join?', style: ts(13, w: FontWeight.w800, c: C.pinkDark)),
            const SizedBox(height: 8),
            Row(children: [
              kind(false, Icons.public_rounded, 'PUBLIC', 'Anyone can find\nand join'),
              const SizedBox(width: 10),
              kind(true, Icons.lock_rounded, 'PRIVATE', 'You accept or reject\nevery request'),
            ]),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800))),
            const SizedBox(height: 16),
            GradBtn(busy ? 'CREATING…' : 'CREATE ROOM',
                icon: Icons.add_circle_outline_rounded,
                height: 52,
                fontSize: 16,
                onTap: busy
                    ? null
                    : () async {
                        setSheet(() {
                          busy = true;
                          error = null;
                        });
                        final e = await store.createRoom(name.text, bio: bio.text, emoji: emoji, isPrivate: isPrivate);
                        if (e != null) {
                          setSheet(() {
                            busy = false;
                            error = e;
                          });
                          return;
                        }
                        if (sheet.mounted) Navigator.pop(sheet);
                        if (context.mounted) toast(context, 'Wish Room created. You are the Room Admin 👑');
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
