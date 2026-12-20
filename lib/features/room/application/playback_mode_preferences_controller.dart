import 'package:synctv_app/core/async/persisted_value_controller.dart';
import 'package:synctv_app/contracts/synctv_models.dart';
import 'package:synctv_app/features/room/domain/playback_mode_config.dart';

abstract interface class FnosSelectionStore {
  Future<void> save(
    RoomMediaEntry entry,
    ({String? key, bool disabled})? subtitle,
  );
  ({RoomMediaEntry entry, String subtitle})? restore(RoomMediaEntry fresh);
}

abstract interface class PlaybackModePreferencesStore {
  Future<PlaybackModeConfig> load();

  Future<void> save(PlaybackModeConfig config);
}

final class PlaybackModePreferencesController
    extends PersistedValueController<PlaybackModeConfig> {
  final Future<FnosSelectionStore> Function(String server, String user)?
  openFnosStore;

  PlaybackModePreferencesController({
    required PlaybackModePreferencesStore store,
    this.openFnosStore,
  }) : super(
         initialValue: PlaybackModeConfig.defaults,
         read: store.load,
         write: store.save,
         normalize: (value) => value.normalized(),
       );

  Future<void> update(PlaybackModeConfig config) => persist(config);
}
