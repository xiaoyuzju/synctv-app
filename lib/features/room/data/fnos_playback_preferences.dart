import 'package:shared_preferences/shared_preferences.dart';
import 'package:synctv_app/contracts/synctv_models.dart';
import 'package:synctv_app/features/room/application/playback_mode_preferences_controller.dart';

/// Only the last FNOS selection, never a media URL, headers or a ticket.
class FnosPlaybackPreferences implements FnosSelectionStore {
  final SharedPreferences _prefs;
  final String _key;

  FnosPlaybackPreferences(this._prefs, String server, String user)
    : _key = 'fnos.last.$server.$user';

  static Future<FnosPlaybackPreferences> open(
    String server,
    String user,
  ) async => FnosPlaybackPreferences(
    await SharedPreferences.getInstance(),
    server,
    user,
  );

  String _identity(RoomMediaEntry entry) => [
    entry.roomId,
    entry.id,
    entry.selectedPlaybackModeOption?.fnosFile,
  ].join('|');

  @override
  Future<void> save(
    RoomMediaEntry entry,
    ({String? key, bool disabled})? subtitle,
  ) async {
    final mode = entry.selectedPlaybackModeOption;
    final track = entry.selectedPlaybackUrlOption;
    if (mode == null || mode.fnosFile.isEmpty || track == null) return;
    await _prefs.setStringList(_key, [
      _identity(entry),
      mode.key,
      track.resolution,
      track.bitrate?.toString() ?? '',
      track.fnosAudioGuid ?? '',
      entry.burnedSubtitle?.toString() ?? '',
      subtitle == null ? '' : subtitle.key ?? 'off',
    ]);
  }

  @override
  ({RoomMediaEntry entry, String subtitle})? restore(RoomMediaEntry fresh) {
    final saved = _prefs.getStringList(_key);
    if (saved == null || saved.length != 7 || _identity(fresh) != saved[0]) {
      return null;
    }
    final mode = fresh.playbackModes
        .where((m) => m.key == saved[1])
        .firstOrNull;
    if (mode == null || mode.fnosFile.isEmpty) return null;
    final index = mode.urls.indexWhere(
      (u) =>
          u.resolution == saved[2] &&
          (u.bitrate?.toString() ?? '') == saved[3] &&
          (u.fnosAudioGuid ?? '') == saved[4],
    );
    if (index < 0) return null;
    final entry = fresh.selectPlayback(
      modeKey: mode.key,
      urlIndex: index,
      burnSubtitle: int.tryParse(saved[5]),
    );
    return (entry: entry, subtitle: saved[6]);
  }
}
