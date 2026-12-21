import 'package:flutter_test/flutter_test.dart';
import 'package:synctv_video_player_media_kit/src/web_playback_engine.dart';
import 'package:synctv_app/contracts/synctv_models.dart';
import 'package:synctv_app/features/room/application/subtitle_selection_controller.dart';
import 'package:synctv_app/features/room/data/fnos_playback_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('only send FNOS playback samples to our own HLS resource', () {
    final origin = Uri.parse('https://watch.test:8443/');
    const path = '/api/playback-providers/r/fnos/v/resources/proxy_direct/5';
    bool allowed(String url) => isFnosWebResource(Uri.parse(url), origin);
    expect(allowed('${origin.origin}$path?burnSubtitle=1'), isTrue);
    expect(allowed('https://other.test$path'), isFalse);
    expect(allowed('https://watch.test$path'), isFalse);
    expect(allowed('${origin.origin}$path/other'), isFalse);
    expect(allowed('https://watch.test:8443/file.m3u8'), isFalse);
  });
  const mode = SyncTvPlaybackModeOption(
    key: 'proxy_direct',
    fnosFile: 'file',
    burnTracks: {0: '简中', 1: '繁中'},
    urls: [
      SyncTvPlaybackUrlOption(name: 'Original', url: 'original'),
      SyncTvPlaybackUrlOption(
        name: 'HD',
        url: '/a?sig=abc',
        resolution: '1080',
        bitrate: 5500000,
        fnosAudioGuid: 'en',
      ),
      SyncTvPlaybackUrlOption(
        name: 'HD',
        url: '/b?sig=def',
        resolution: '1080',
        bitrate: 4000000,
        fnosAudioGuid: 'en',
      ),
      SyncTvPlaybackUrlOption(
        name: 'HD',
        url: '/c',
        resolution: '1080',
        bitrate: 4000000,
        fnosAudioGuid: 'fr',
      ),
    ],
  );
  final entry = RoomMediaEntry(
    id: 'med_1',
    name: 'Demo',
    url: 'original',
    playbackModes: const [mode],
    selectedPlaybackMode: mode.key,
  );

  test('reopen a fresh FNOS URL with only this viewer’s choices', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = FnosPlaybackPreferences(prefs, 'server', 'alice');
    final chosen = entry.selectPlayback(
      modeKey: mode.key,
      urlIndex: 2,
      burnSubtitle: 0,
    );
    await store.save(chosen, (key: null, disabled: true));
    expect(
      prefs.getStringList(prefs.getKeys().single)!.join(),
      isNot(contains('sig=')),
    );
    final fresh = entry.copyWith(
      playbackModes: [
        SyncTvPlaybackModeOption(
          key: mode.key,
          fnosFile: 'file',
          burnTracks: mode.burnTracks,
          urls: const [
            SyncTvPlaybackUrlOption(
              name: 'HD',
              url: '/new?sig=fresh',
              resolution: '1080',
              bitrate: 4000000,
              fnosAudioGuid: 'en',
            ),
          ],
        ),
      ],
    );
    expect(store.restore(fresh)?.entry.url, '/new?sig=fresh&burnSubtitle=0');
    expect(store.restore(entry.copyWith(id: 'med_2')), isNull);
    expect(
      FnosPlaybackPreferences(prefs, 'server', 'bob').restore(entry),
      isNull,
    );
    await store.save(entry.selectPlayback(modeKey: mode.key, urlIndex: 1), (
      key: null,
      disabled: true,
    ));
    expect(store.restore(entry)?.subtitle, 'off');
    expect(store.restore(entry)?.entry.burnedSubtitle, isNull);
  });
  test('FNOS keeps the quality list separate from audio', () {
    expect(mode.qualityIndices(1), [0, 1, 2]);
    expect(mode.audioIndices(2), {'en': 2, 'fr': 3});
    expect(mode.urls[1].qualityLabel, '1080p · 5.5 Mbps');
    expect(mode.urls[2].qualityLabel, '1080p · 4 Mbps');
  });
  test(
    'FNOS burn choices preserve the signed URL and are local to the viewer',
    () {
      final a = entry.selectPlayback(
        modeKey: mode.key,
        urlIndex: 1,
        burnSubtitle: 0,
      );
      final b = entry.selectPlayback(
        modeKey: mode.key,
        urlIndex: 1,
        burnSubtitle: 1,
      );
      expect(a.url, '/a?sig=abc&burnSubtitle=0');
      expect(b.burnedSubtitle, 1);
      expect(a.playbackAttachmentIdentity, isNot(b.playbackAttachmentIdentity));
      expect(entry.withPlaybackSelectionFrom(a).url, a.url);
      expect(entry.burnedSubtitle, isNull);
      expect(
        a.selectPlayback(modeKey: mode.key, urlIndex: 0, burnSubtitle: 1).url,
        'original',
      );
      expect(
        a.selectPlayback(modeKey: mode.key, urlIndex: 1).url,
        '/a?sig=abc',
      );
    },
  );
  test(
    'subtitle off persists across quality changes only for the same title',
    () {
      final state = SubtitleSelectionController();
      state.select(entry.subtitlePreferenceIdentity, null);
      final hd = entry.selectPlayback(modeKey: mode.key, urlIndex: 2);
      expect(
        state.selectionFor(hd.subtitlePreferenceIdentity)?.disabled,
        isTrue,
      );
      expect(
        state.selectionFor(hd.copyWith(id: 'med_2').subtitlePreferenceIdentity),
        isNull,
      );
      state.dispose();
    },
  );
}
