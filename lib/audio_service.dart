import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'store.dart';

/// Add more names here (and the files in assets/music/ or assets/songs/).
const List<String> kMusicNames = [
  'music_1',
  'music_2'
];
const List<String> kSongNames = [
  'song_1',
  'song_2',
  'song_3',
  'song_4',
  'song_5'
];

final AudioService audio = AudioService();

/// MUSIC plays in the whole app while the player is logged in.
/// SONG plays only while a game is open — the music pauses meanwhile.
/// Nothing is selected after sign-up.
class AudioService extends ChangeNotifier with WidgetsBindingObserver {
  AudioService() {
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_onStore);
    _onStore();
  }

  final AudioPlayer _music = AudioPlayer(), _song = AudioPlayer();
  String? _uid;
  int? music, song; // selected 1..N, or null = none
  int _games = 0;

  bool get _inGame => _games > 0;

  void ensureStarted() {}

  Future<void> _onStore() async {
    final uid = store.user?.authUid;
    if (uid == _uid) return;
    _uid = uid;
    if (uid == null) {
      music = null;
      song = null;
      _games = 0;
      await _stop(_music);
      await _stop(_song);
      notifyListeners();
      return;
    }
    try {
      final p = await SharedPreferences.getInstance();
      final m = p.getInt('music_$uid'), s = p.getInt('song_$uid');
      music = (m != null && m >= 1 && m <= kMusicNames.length) ? m : null;
      song = (s != null && s >= 1 && s <= kSongNames.length) ? s : null;
    } catch (_) {}
    notifyListeners();
    if (music != null) await _playMusic();
  }

  Future<void> selectMusic(int? n) async {
    music = n;
    notifyListeners();
    await _save('music_$_uid', n);
    if (n == null || _inGame) {
      await _stop(_music);
    } else {
      await _playMusic();
    }
  }

  Future<void> selectSong(int? n) async {
    song = n;
    notifyListeners();
    await _save('song_$_uid', n);
    if (_inGame) {
      if (n == null) {
        await _stop(_song);
      } else {
        await _playSong();
      }
    }
  }

  /// A game screen opened: pause the music, start the song.
  Future<void> enterGame() async {
    _games++;
    if (_games == 1) {
      try {
        await _music.pause();
      } catch (_) {}
      if (song != null) await _playSong();
    }
  }

  /// A game screen closed: stop the song, continue the music.
  Future<void> leaveGame() async {
    if (_games > 0) _games--;
    if (_games == 0) {
      await _stop(_song);
      if (music != null) await _playMusic();
    }
  }

  Future<void> _save(String key, int? n) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (n == null) {
        await p.remove(key);
      } else {
        await p.setInt(key, n);
      }
    } catch (_) {}
  }

  Future<void> _playMusic() async {
    final n = music;
    if (n == null || _inGame) return;
    try {
      await _music.stop();
      await _music.setReleaseMode(ReleaseMode.loop);
      await _music.setVolume(0.55);
      await _music.play(AssetSource('music/music_$n.mp3'));
    } catch (e) {
      debugPrint('music failed: $e'); // missing file or the browser blocked autoplay
    }
  }

  Future<void> _playSong() async {
    final n = song;
    if (n == null) return;
    try {
      await _song.stop();
      await _song.setReleaseMode(ReleaseMode.loop);
      await _song.setVolume(0.7);
      await _song.play(AssetSource('songs/song_$n.mp3'));
    } catch (e) {
      debugPrint('song failed: $e');
    }
  }

  Future<void> _stop(AudioPlayer p) async {
    try {
      await p.stop();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _music.pause().catchError((_) {});
      _song.pause().catchError((_) {});
    } else if (state == AppLifecycleState.resumed) {
      if (_inGame) {
        if (song != null) _song.resume().catchError((_) {});
      } else if (music != null) {
        _music.resume().catchError((_) {});
      }
    }
  }
}
