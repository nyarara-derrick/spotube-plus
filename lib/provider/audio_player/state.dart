import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:media_kit/media_kit.dart' hide Track;
import 'package:spotube/models/metadata/metadata.dart';
import 'package:spotube/models/playback/playback_queue_item.dart';
import 'package:spotube/models/podcast/podcast.dart';

part 'state.freezed.dart';
part 'state.g.dart';

List<PlaybackQueueItem> _queueItemsFromJson(Object? value) {
  if (value is! List) return const [];
  return value
      .map((item) => PlaybackQueueItem.fromJson(
            Map<String, dynamic>.from(item as Map),
          ))
      .toList();
}

List<Map<String, dynamic>> _queueItemsToJson(
  List<PlaybackQueueItem> value,
) =>
    value.map((item) => item.toJson()).toList();

@freezed
class AudioPlayerState with _$AudioPlayerState {
  const AudioPlayerState._();

  factory AudioPlayerState._inner({
    required bool playing,
    required PlaylistMode loopMode,
    required bool shuffled,
    required List<String> collections,
    @Default(0) int currentIndex,
    @JsonKey(
      name: 'tracks',
      fromJson: _queueItemsFromJson,
      toJson: _queueItemsToJson,
    )
    @Default([])
    List<PlaybackQueueItem> queueItems,
  }) = _AudioPlayerState;

  factory AudioPlayerState({
    required bool playing,
    required PlaylistMode loopMode,
    required bool shuffled,
    required List<String> collections,
    int currentIndex = 0,
    List<PlaybackQueueItem> queueItems = const [],
  }) {
    assert(
      queueItems.every((item) =>
          item is MusicQueueItem ||
          (item is PodcastQueueItem && item.hasValidEnclosure)),
      'Queue items must have valid music data or a valid podcast enclosure',
    );

    return AudioPlayerState._inner(
      playing: playing,
      loopMode: loopMode,
      shuffled: shuffled,
      currentIndex: currentIndex,
      queueItems: queueItems,
      collections: collections,
    );
  }

  factory AudioPlayerState.fromJson(Map<String, dynamic> json) =>
      _$AudioPlayerStateFromJson(json);

  SpotubeTrackObject? get activeTrack {
    return activeQueueItem?.musicTrack;
  }

  PlaybackQueueItem? get activeQueueItem {
    if (currentIndex < 0 || currentIndex >= queueItems.length) return null;
    return queueItems[currentIndex];
  }

  PodcastEpisode? get activePodcastEpisode => activeQueueItem?.podcastEpisode;

  List<SpotubeTrackObject> get tracks => queueItems
      .whereType<MusicQueueItem>()
      .map((item) => item.track)
      .toList(growable: false);

  bool containsTrack(SpotubeTrackObject track) {
    return queueItems.any((item) =>
        item.musicTrack != null && _sameTrack(item.musicTrack!, track));
  }

  bool containsTracks(List<SpotubeTrackObject> tracks) {
    return queueItems.isNotEmpty && tracks.every(containsTrack);
  }

  static bool _sameTrack(SpotubeTrackObject a, SpotubeTrackObject b) =>
      a is SpotubeLocalTrackObject && b is SpotubeLocalTrackObject
          ? a.path == b.path
          : a is SpotubeFullTrackObject &&
              b is SpotubeFullTrackObject &&
              a.id == b.id;

  bool containsCollection(String collectionId) {
    return collections.contains(collectionId);
  }
}
