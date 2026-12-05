import 'package:material_ui/material_ui.dart';
import '../audio_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'branding.dart';

/// Settings → AUDIO: one entry that opens MUSIC and SONG.
class AudioScreen extends StatelessWidget {
  const AudioScreen({super.key});

  Widget _card(BuildContext context, {required IconData icon, required String title, required String sub, required String now, required Widget page}) => GlassCard(
        margin: const EdgeInsets.only(bottom: 12),
        onTap: () => push(context, page),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(gradient: C.heroGrad, borderRadius: BorderRadius.circular(18)),
            child: Icon(icon, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ts(17, w: FontWeight.w900)),
              Text(sub, style: ts(12, c: C.sub, w: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(now, style: ts(12.5, c: C.pinkDark, w: FontWeight.w800)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.cyanDark),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Audio', Icons.headphones_rounded)),
        body: ListenableBuilder(
          listenable: audio,
          builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
            _card(context,
                icon: Icons.music_note_rounded,
                title: 'MUSIC',
                sub: 'Plays in the whole app',
                now: audio.music == null ? 'Off' : 'Music ${audio.music}',
                page: const MusicPickerScreen()),
            _card(context,
                icon: Icons.sports_esports_rounded,
                title: 'SONG',
                sub: 'Plays only while you are in a game',
                now: audio.song == null ? 'Off' : 'Song ${audio.song}',
                page: const SongPickerScreen()),
          ]),
        ),
      );
}

class _PickerBody extends StatelessWidget {
  final String title, hint;
  final int count;
  final int? current;
  final String prefix;
  final void Function(int?) onPick;
  const _PickerBody({required this.title, required this.hint, required this.count, required this.current, required this.prefix, required this.onPick});

  Widget _row(String label, bool sel, VoidCallback tap, IconData icon) => GlassCard(
        margin: const EdgeInsets.only(bottom: 8),
        gradient: sel ? const LinearGradient(colors: [Color(0xFFFFE0F1), Color(0xFFD9F6FF)]) : null,
        onTap: tap,
        child: Row(children: [
          Icon(icon, color: sel ? C.pink : C.cyanDark),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: ts(15, w: FontWeight.w800))),
          if (sel) const Icon(Icons.check_circle_rounded, color: C.pink),
        ]),
      );

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text(hint, style: ts(12.5, c: C.sub, w: FontWeight.w600))),
        _row('None (off)', current == null, () => onPick(null), Icons.volume_off_rounded),
        for (var i = 1; i <= count; i++) _row('$prefix $i', current == i, () => onPick(i), Icons.music_note_rounded),
      ]);
}

class MusicPickerScreen extends StatelessWidget {
  const MusicPickerScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Music', Icons.music_note_rounded)),
        body: ListenableBuilder(
          listenable: audio,
          builder: (context, _) => _PickerBody(
            title: 'Music',
            hint: 'Background music for the whole app.',
            count: kMusicNames.length,
            current: audio.music,
            prefix: 'Music',
            onPick: audio.selectMusic,
          ),
        ),
      );
}

class SongPickerScreen extends StatelessWidget {
  const SongPickerScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const AppTitle('Song', Icons.sports_esports_rounded)),
        body: ListenableBuilder(
          listenable: audio,
          builder: (context, _) => _PickerBody(
            title: 'Song',
            hint: 'Plays only inside games. The music pauses meanwhile.',
            count: kSongNames.length,
            current: audio.song,
            prefix: 'Song',
            onPick: audio.selectSong,
          ),
        ),
      );
}