import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../error_reporter.dart';
import '../features.dart';
import '../minor.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile.dart';
import 'report_content.dart';

const List<List<Color>> kStoryBgs = [
  [
    Color(0xFF1AAEF5),
    Color(0xFF3FE3E8)
  ],
  [
    Color(0xFFFF3F9F),
    Color(0xFFFF8AC8)
  ],
  [
    Color(0xFF1AAEF5),
    Color(0xFFFF3F9F)
  ],
  [
    Color(0xFFFF8A00),
    Color(0xFFFF3F9F)
  ],
  [
    Color(0xFF6A5BFF),
    Color(0xFF3FD0F0)
  ],
  [
    Color(0xFF14286B),
    Color(0xFF1AAEF5)
  ],
];
const List<Color> kStoryTextColors = [
  Colors.white,
  Color(0xFF14286B),
  Color(0xFFFFE066)
];

// ---------------------------------------------------------------------------
// One story "page": the photo (or a gradient) with the text on top.
// ---------------------------------------------------------------------------
class StoryCanvas extends StatefulWidget {
  final String image, text;
  final int bg, tc;
  final List<String> mentions; // shown as chips (used by the creator preview)
  const StoryCanvas({super.key, required this.image, required this.text, required this.bg, required this.tc, this.mentions = const []});
  @override
  State<StoryCanvas> createState() => _StoryCanvasState();
}

class _StoryCanvasState extends State<StoryCanvas> {
  Uint8List? _bytes;
  String _for = '';

  Uint8List? _decode() {
    if (widget.image.isEmpty) return null;
    if (_for != widget.image) {
      _for = widget.image;
      try {
        _bytes = base64Decode(widget.image);
      } catch (_) {
        _bytes = null; // a damaged photo shows the plain background instead
      }
    }
    return _bytes;
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _decode();
    final colors = kStoryBgs[widget.bg.clamp(0, kStoryBgs.length - 1)];
    final tcol = kStoryTextColors[widget.tc.clamp(0, kStoryTextColors.length - 1)];
    final gradient = Container(
      decoration: BoxDecoration(gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight)),
    );
    return Stack(fit: StackFit.expand, children: [
      if (bytes != null) Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => gradient) else gradient,
      if (bytes != null)
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              Colors.black.withAlpha(70),
              Colors.transparent,
              Colors.black.withAlpha(110)
            ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          ),
        ),
      if (widget.text.isNotEmpty)
        Align(
          alignment: bytes != null ? const Alignment(0, 0.55) : Alignment.center,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Container(
              padding: bytes != null ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10) : EdgeInsets.zero,
              decoration: bytes != null ? BoxDecoration(color: Colors.black.withAlpha(90), borderRadius: BorderRadius.circular(18)) : null,
              child: Text(
                widget.text,
                textAlign: TextAlign.center,
                style: ts(bytes != null ? 22 : 30, w: FontWeight.w900, c: tcol).copyWith(
                  shadows: [
                    Shadow(color: Colors.black.withAlpha(bytes != null ? 120 : 40), blurRadius: 6)
                  ],
                ),
              ),
            ),
          ),
        ),
      if (widget.mentions.isNotEmpty)
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in widget.mentions)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(14)),
                child: Text('@$m', style: ts(12, w: FontWeight.w800, c: C.pinkDark)),
              ),
          ]),
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// The Stories strip (top of the Messages tab)
// ---------------------------------------------------------------------------
class StoriesBar extends StatelessWidget {
  const StoriesBar({super.key});

  @override
  Widget build(BuildContext context) => Live((c) {
        // Stories live on top of the Messages tab; never show them on Search.
        if (store.tab.value == 2) return const SizedBox.shrink();
        final me = store.me;
        final by = features.byAuthor;
        final friendsWith = store.friends.where((f) => by.containsKey(f.username)).toList()
          ..sort((a, b) {
            final ua = features.hasUnseen(a.username) ? 0 : 1, ub = features.hasUnseen(b.username) ? 0 : 1;
            return ua.compareTo(ub);
          });
        return GlassCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(gradient: C.pinkGrad, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.auto_awesome, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 8),
              Text('Stories', style: ts(18, w: FontWeight.w900)),
              const Spacer(),
              Text('Friends only · 24 h', style: ts(11, c: C.sub, w: FontWeight.w700)),
            ]),
            const SizedBox(height: 10),
            SizedBox(
              height: 92,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                _Ring(
                  user: me,
                  label: 'Your story',
                  hasStory: by.containsKey(me.username),
                  unseen: false,
                  plus: true,
                  onTap: () => by.containsKey(me.username) ? push(context, StoryViewerScreen(author: me.username)) : push(context, const StoryCreateScreen()),
                  onPlus: () => push(context, const StoryCreateScreen()),
                ),
                for (final f in friendsWith)
                  _Ring(
                    user: f,
                    label: f.name,
                    hasStory: true,
                    unseen: features.hasUnseen(f.username),
                    onTap: () => push(context, StoryViewerScreen(author: f.username)),
                  ),
                if (friendsWith.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: SizedBox(
                      width: 190,
                      child: Center(child: Text('Your friends\' stories will appear here.', style: ts(12, c: C.sub))),
                    ),
                  ),
              ]),
            ),
          ]),
        );
      });
}

class _Ring extends StatelessWidget {
  final AppUser user;
  final String label;
  final bool hasStory, unseen, plus;
  final VoidCallback onTap;
  final VoidCallback? onPlus;
  const _Ring({required this.user, required this.label, required this.hasStory, required this.unseen, required this.onTap, this.plus = false, this.onPlus});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 12),
        child: SizedBox(
          width: 66,
          child: Column(children: [
            GestureDetector(
              onTap: onTap,
              child: Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: hasStory && unseen ? C.heroGrad : null,
                    color: hasStory && !unseen ? C.sub.withAlpha(90) : (hasStory ? null : Colors.transparent),
                    border: hasStory ? null : Border.all(color: C.cyan.withAlpha(90), width: 2),
                  ),
                  child: Container(
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    padding: const EdgeInsets.all(2),
                    child: ClipOval(child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: 56, height: 56, child: Avatar(user, size: 56)))),
                  ),
                ),
                if (plus)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: GestureDetector(
                      onTap: onPlus,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(gradient: C.pinkGrad, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                        child: const Icon(Icons.add, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, w: FontWeight.w700)),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Story viewer (tap right/left, hold to pause, react with an emoji, report)
// ---------------------------------------------------------------------------
class StoryViewerScreen extends StatefulWidget {
  final String author;
  final String? startId;
  const StoryViewerScreen({super.key, required this.author, this.startId});
  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  int _i = 0;
  bool _started = false;
  String? _flying; // emoji floating up after a reaction

  static const _reactions = [
    '❤️',
    '😂',
    '😮',
    '😢',
    '👏',
    '🔥'
  ];

  /// Sends the reaction to the author's chat (a message linked to the story).
  Future<void> _react(StoryItem s, String emoji) async {
    _ctl.stop();
    setState(() => _flying = emoji);
    final e = await store.sendMessage(s.author, '$emoji reacted to your story', kind: 'reaction', refId: s.id);
    if (!mounted) return;
    if (e != null) toast(context, e);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() => _flying = null);
    _ctl.forward();
  }

  /// The story pauses while the report box is open.
  Future<void> _report(StoryItem s) async {
    _ctl.stop();
    await reportContent(context, kind: 'story', against: s.author, refId: s.id, preview: s.text);
    if (mounted) _ctl.forward();
  }

  List<StoryItem> get _list => features.byAuthor[widget.author] ?? const [];

  @override
  void initState() {
    super.initState();
    _ctl.addStatusListener((s) {
      if (s == AnimationStatus.completed) _next();
    });
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _show(int i) {
    if (!mounted) return;
    final l = _list;
    if (l.isEmpty) return;
    _i = i.clamp(0, l.length - 1);
    features.markSeen(l[_i].id);
    _ctl
      ..reset()
      ..forward();
    setState(() {});
  }

  void _next() {
    if (!mounted) return;
    if (_i + 1 >= _list.length) {
      Navigator.of(context).pop();
    } else {
      _show(_i + 1);
    }
  }

  void _prev() => _show(_i > 0 ? _i - 1 : 0);

  Future<void> _delete(StoryItem s) async {
    _ctl.stop();
    final ok = await confirmDialog(context, title: 'Delete this story?', message: 'It disappears for everyone straight away.', confirmLabel: 'Delete', danger: true);
    if (!mounted) return;
    if (ok) {
      await features.deleteStory(s.id);
      if (mounted && _list.length <= 1) Navigator.of(context).pop();
    } else {
      _ctl.forward();
    }
  }

  @override
  Widget build(BuildContext context) => Live((c) {
        final l = _list;
        if (l.isEmpty) {
          return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
            body: const Center(child: Text('This story is no longer available.', style: TextStyle(color: Colors.white))),
          );
        }
        if (!_started) {
          _started = true;
          final at = widget.startId == null ? -1 : l.indexWhere((s) => s.id == widget.startId);
          WidgetsBinding.instance.addPostFrameCallback((_) => _show(at >= 0 ? at : 0));
        }
        final idx = _i.clamp(0, l.length - 1);
        final s = l[idx];
        final author = store.users[s.author];
        final mine = s.author == store.me.username;
        // accounts under 18 post text and colour stories only: a photo is never shown for them
        final authorMinor = mine ? store.iAmMinor : (author != null && isMinorUser(author));
        return Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Stack(fit: StackFit.expand, children: [
              ClipRRect(borderRadius: BorderRadius.circular(18), child: StoryCanvas(image: authorMinor ? '' : s.image, text: s.text, bg: s.bg, tc: s.tc)),
              // tap zones + hold to pause
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTapUp: (d) => d.localPosition.dx < MediaQuery.of(context).size.width / 3 ? _prev() : _next(),
                  onLongPressStart: (_) => _ctl.stop(),
                  onLongPressEnd: (_) => _ctl.forward(),
                ),
              ),
              // progress bars
              Positioned(
                top: 8,
                left: 10,
                right: 10,
                child: AnimatedBuilder(
                  animation: _ctl,
                  builder: (_, __) => Row(children: [
                    for (var k = 0; k < l.length; k++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: k < idx ? 1 : (k == idx ? _ctl.value : 0),
                              minHeight: 3.5,
                              color: Colors.white,
                              backgroundColor: Colors.white.withAlpha(70),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
              // header
              Positioned(
                top: 18,
                left: 10,
                right: 6,
                child: Row(children: [
                  if (author != null) Avatar(author, size: 40),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(mine ? 'Your story' : (author?.name ?? s.author),
                          style: ts(15, w: FontWeight.w900, c: Colors.white).copyWith(shadows: const [
                            Shadow(blurRadius: 6, color: Colors.black54)
                          ])),
                      Text(timeAgo(s.created),
                          style: ts(11, c: Colors.white, w: FontWeight.w600).copyWith(shadows: const [
                            Shadow(blurRadius: 6, color: Colors.black54)
                          ])),
                    ]),
                  ),
                  if (mine) IconButton(icon: const Icon(Icons.delete_outline, color: Colors.white), onPressed: () => _delete(s)),
                  if (!mine) IconButton(tooltip: 'Report story', icon: const Icon(Icons.flag_outlined, color: Colors.white), onPressed: () => _report(s)),
                  IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.of(context).pop()),
                ]),
              ),
              // bottom area: mentions (tap to open the profile) + reaction bar
              Positioned(
                left: 12,
                right: 12,
                bottom: 14,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (s.mentions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final m in s.mentions)
                          GestureDetector(
                            onTap: () {
                              _ctl.stop();
                              push(context, UserProfileScreen(m)).then((_) {
                                if (mounted) _ctl.forward(); // the screen may have been closed meanwhile
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(16)),
                              child: Text('@$m', style: ts(13, w: FontWeight.w900, c: C.pinkDark)),
                            ),
                          ),
                      ]),
                    ),
                  if (!mine)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(228),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 12)
                        ],
                      ),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        for (final r in _reactions)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _flying == null ? () => _react(s, r) : null,
                            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), child: Text(r, style: const TextStyle(fontSize: 29))),
                          ),
                      ]),
                    ),
                ]),
              ),
              if (_flying != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_flying),
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 800),
                        builder: (_, t, __) => Opacity(
                          opacity: (1 - t * 0.7).clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, -150 * t),
                            child: Transform.scale(scale: 0.6 + t * 1.7, child: Text(_flying!, style: const TextStyle(fontSize: 64))),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        );
      });
}

// ---------------------------------------------------------------------------
// Create a story: photo + text + colours + mentions, with a live preview.
// Accounts under 18: text and colour only (no photo from the phone).
// ---------------------------------------------------------------------------
class StoryCreateScreen extends StatefulWidget {
  const StoryCreateScreen({super.key});
  @override
  State<StoryCreateScreen> createState() => _StoryCreateScreenState();
}

class _StoryCreateScreenState extends State<StoryCreateScreen> {
  final text = TextEditingController();
  String image = '';
  int bg = 2, tc = 0;
  final Set<String> mentions = {};
  bool busy = false;
  String? error;

  bool get minor => store.iAmMinor;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    if (minor) {
      toast(context, kMinorPhotoMessage);
      return;
    }
    try {
      final p = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1080, maxHeight: 1920, imageQuality: 70);
      if (p == null) return;
      final data = base64Encode(await p.readAsBytes());
      if (data.length > 650000) {
        if (mounted) toast(context, 'That photo is too large — pick a smaller one.');
        return;
      }
      if (mounted) setState(() => image = data);
    } catch (e, s) {
      reportError(e, s, where: 'story photo');
      if (mounted) toast(context, 'Could not open the photo picker.');
    }
  }

  void pickMentions() {
    final friends = store.friends;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => StatefulBuilder(builder: (sheet, setSheet) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Mention friends', style: ts(20, w: FontWeight.w900)),
            Text('They get a notification and a message linking to your story (max 5).', style: ts(12, c: C.sub)),
            const SizedBox(height: 8),
            Flexible(
              child: friends.isEmpty
                  ? const EmptyNote('Add friends first — only friends can see your stories.')
                  : ListView(shrinkWrap: true, children: [
                      for (final f in friends)
                        CheckboxListTile(
                          value: mentions.contains(f.username),
                          activeColor: C.pink,
                          secondary: Avatar(f, size: 40),
                          title: Text(f.name, style: ts(15, w: FontWeight.w800)),
                          subtitle: Text('@${f.username}'),
                          onChanged: (v) {
                            if (v == true && mentions.length >= 5 && !mentions.contains(f.username)) return;
                            setSheet(() => v == true ? mentions.add(f.username) : mentions.remove(f.username));
                            if (mounted) setState(() {});
                          },
                        ),
                    ]),
            ),
            const SizedBox(height: 6),
            GradBtn('DONE', height: 46, fontSize: 15, onTap: () => Navigator.pop(sheet)),
          ]),
        );
      }),
    );
  }

  Future<void> publish() async {
    setState(() {
      busy = true;
      error = null;
    });
    final e = await features.publishStory(image: minor ? '' : image, text: text.text, bg: bg, tc: tc, mentions: mentions.toList());
    if (!mounted) return;
    if (e != null) {
      setState(() {
        busy = false;
        error = e;
      });
    } else {
      toast(context, 'Your story is live for 24 hours ✨');
      Navigator.pop(context);
    }
  }

  Widget _dot(Color a, Color b, bool sel, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: [
              a,
              b
            ], begin: Alignment.topLeft, end: Alignment.bottomRight),
            border: Border.all(color: sel ? C.ink : Colors.white, width: sel ? 3 : 2),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('New Story')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          // live preview — exactly what friends will see
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: AspectRatio(
                aspectRatio: 9 / 14,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: StoryCanvas(image: minor ? '' : image, text: text.text, bg: bg, tc: tc, mentions: mentions.toList()),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (minor)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFFD27A))),
              child: Row(children: [
                const Icon(Icons.lock_rounded, size: 18, color: Color(0xFFB26A00)),
                const SizedBox(width: 8),
                Expanded(child: Text('Stories are text and colour only until you turn $kAdultAge. Photos from your phone unlock then.', style: ts(12.5, c: const Color(0xFF7A4A00), w: FontWeight.w700))),
              ]),
            )
          else
            Row(children: [
              Expanded(child: GradBtn(image.isEmpty ? 'ADD PHOTO' : 'CHANGE PHOTO', icon: Icons.photo_library_rounded, height: 44, fontSize: 13, onTap: pick)),
              if (image.isNotEmpty) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: GradBtn('REMOVE PHOTO', icon: Icons.delete_outline, height: 44, fontSize: 13, gradient: C.cyanGrad, onTap: () => setState(() => image = '')),
                ),
              ],
            ]),
          const SizedBox(height: 12),
          TextField(
            controller: text,
            maxLength: 200,
            maxLines: 3,
            minLines: 1,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Write something…', prefixIcon: Icon(Icons.text_fields_rounded)),
          ),
          Text(minor ? 'Background' : 'Background (when there is no photo)', style: ts(12, c: C.sub, w: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < kStoryBgs.length; i++) _dot(kStoryBgs[i][0], kStoryBgs[i][1], bg == i, () => setState(() => bg = i)),
          ]),
          const SizedBox(height: 12),
          Text('Text colour', style: ts(12, c: C.sub, w: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < kStoryTextColors.length; i++) _dot(kStoryTextColors[i], kStoryTextColors[i], tc == i, () => setState(() => tc = i)),
          ]),
          const SizedBox(height: 14),
          GlassCard(
            onTap: pickMentions,
            child: Row(children: [
              const Icon(Icons.alternate_email_rounded, color: C.pink),
              const SizedBox(width: 10),
              Expanded(
                child: Text(mentions.isEmpty ? 'Mention friends' : mentions.map((m) => '@$m').join('  '), style: ts(14, w: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
            ]),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(error!, style: ts(13, c: Colors.red.shade800, w: FontWeight.w800)),
            ),
          const SizedBox(height: 16),
          GradBtn(busy ? 'PUBLISHING…' : 'PUBLISH STORY', icon: Icons.auto_awesome, height: 52, fontSize: 16, onTap: busy ? null : publish),
          const SizedBox(height: 6),
          Text('Only your friends can see it. It disappears after 24 hours.', textAlign: TextAlign.center, style: ts(11, c: C.sub)),
        ]),
      );
}
