import 'dart:math';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:spotube/extensions/list.dart';
import 'package:spotube/models/database/database.dart';
import 'package:spotube/models/metadata/metadata.dart';
import 'package:spotube/models/playback/playback_queue_item.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/provider/audio_player/state.dart';
import 'package:spotube/provider/blacklist_provider.dart';
import 'package:spotube/provider/database/database.dart';
import 'package:spotube/provider/discord_provider.dart';
import 'package:spotube/provider/server/sourced_track_provider.dart';
import 'package:spotube/services/audio_player/audio_player.dart';
import 'package:spotube/services/audio_player/playback_state.dart';
import 'package:spotube/services/podcast/podcast_progress.dart';
import 'package:spotube/services/logger/logger.dart';

class AudioPlayerNotifier extends Notifier<AudioPlayerState> {
  late final PodcastProgressRepository _podcastProgressRepository;
  late final PodcastProgressTracker _podcastProgressTracker;
  BlackListNotifier get _blacklist => ref.read(blacklistProvider.notifier);

  void _assertAllowedTracks(Iterable<SpotubeTrackObject> tracks) {
    assert(
      tracks.every(
        (track) =>
            track is SpotubeFullTrackObject || track is SpotubeLocalTrackObject,
      ),
      'All tracks must be either SpotubeFullTrackObject or SpotubeLocalTrackObject',
    );
  }

  void _assertAllowedTrack(SpotubeTrackObject tracks) {
    assert(
      tracks is SpotubeFullTrackObject || tracks is SpotubeLocalTrackObject,
      'Track must be either SpotubeFullTrackObject or SpotubeLocalTrackObject',
    );
  }

  Future<void> _syncSavedState() async {
    final database = ref.read(databaseProvider);

    var playerState =
        await database.select(database.audioPlayerStateTable).getSingleOrNull();

    if (playerState == null) {
      await database.into(database.audioPlayerStateTable).insert(
            AudioPlayerStateTableCompanion.insert(
              playing: audioPlayer.isPlaying,
              loopMode: audioPlayer.loopMode,
              shuffled: audioPlayer.isShuffled,
              collections: <String>[],
              tracks: const Value(<PlaybackQueueItem>[]),
              currentIndex: const Value(0),
              id: const Value(0),
            ),
          );

      playerState =
          await database.select(database.audioPlayerStateTable).getSingle();
    } else {
      await audioPlayer.setLoopMode(playerState.loopMode);
      await audioPlayer.setShuffle(playerState.shuffled);
    }

    final queueItems = playerState.tracks;
    final currentIndex = playerState.currentIndex;

    if (queueItems.isEmpty && state.queueItems.isNotEmpty) {
      await _updatePlayerState(
        AudioPlayerStateTableCompanion(
          tracks: Value(state.queueItems),
          currentIndex: Value(currentIndex),
        ),
      );
    } else if (queueItems.isNotEmpty) {
      state = state.copyWith(
        queueItems: queueItems,
        currentIndex: currentIndex,
      );
      await audioPlayer.openPlaylist(
        queueItems.map(SpotubeMedia.queueItem).toList(),
        initialIndex: currentIndex,
        autoPlay: false,
      );
      final item = queueItems.elementAtOrNull(currentIndex);
      if (item?.podcastEpisode != null) {
        await _restorePodcastProgress(item!);
      }
    }

    if (playerState.collections.isNotEmpty) {
      state = state.copyWith(
        collections: playerState.collections,
      );
    }
  }

  Future<void> _updatePlayerState(
    AudioPlayerStateTableCompanion companion,
  ) async {
    final database = ref.read(databaseProvider);

    await (database.update(database.audioPlayerStateTable)
          ..where((tb) => tb.id.equals(0)))
        .write(companion);
  }

  Future<void> _restorePodcastProgress(PlaybackQueueItem item) async {
    if (item.podcastEpisode == null) return;
    final saved = await _podcastProgressRepository.get(item);
    final duration = item.itemDuration;
    if (saved == null || (duration != null && saved.position >= duration)) {
      return;
    }
    await audioPlayer.seek(saved.position);
  }

  @override
  build() {
    _podcastProgressRepository =
        PodcastProgressRepository(ref.read(databaseProvider));
    _podcastProgressTracker = PodcastProgressTracker(
      persist: _podcastProgressRepository.save,
    );
    final subscriptions = [
      audioPlayer.playingStream.listen((playing) async {
        try {
          state = state.copyWith(playing: playing);

          await _updatePlayerState(
            AudioPlayerStateTableCompanion(
              playing: Value(playing),
            ),
          );
          if (!playing) await _podcastProgressTracker.flush();
        } catch (e, stack) {
          AppLogger.reportError(e, stack);
        }
      }),
      audioPlayer.positionStream.listen((position) {
        _podcastProgressTracker.update(
          state.activeQueueItem,
          position,
          audioPlayer.duration,
        );
      }),
      audioPlayer.loopModeStream.listen((loopMode) async {
        try {
          state = state.copyWith(loopMode: loopMode);

          await _updatePlayerState(
            AudioPlayerStateTableCompanion(
              loopMode: Value(loopMode),
            ),
          );
        } catch (e, stack) {
          AppLogger.reportError(e, stack);
        }
      }),
      audioPlayer.shuffledStream.listen((shuffled) async {
        try {
          state = state.copyWith(shuffled: shuffled);

          await _updatePlayerState(
            AudioPlayerStateTableCompanion(
              shuffled: Value(shuffled),
            ),
          );
        } catch (e, stack) {
          AppLogger.reportError(e, stack);
        }
      }),
      audioPlayer.playlistStream.listen((playlist) async {
        try {
          await _podcastProgressTracker.flush();
          final previousIdentity = state.activeQueueItem?.identityKey;
          final queueItems =
              playlist.medias.map((e) => SpotubeMedia.media(e).item).toList();

          state = state.copyWith(
            queueItems: queueItems,
            currentIndex: playlist.index,
          );
          final activeItem = state.activeQueueItem;
          if (activeItem != null &&
              activeItem.identityKey != previousIdentity &&
              activeItem.podcastEpisode != null) {
            await _restorePodcastProgress(activeItem);
          }

          await _updatePlayerState(
            AudioPlayerStateTableCompanion(
              currentIndex: Value(state.currentIndex),
              tracks: Value(state.queueItems),
            ),
          );
        } catch (e, stack) {
          AppLogger.reportError(e, stack);
        }
      }),
      audioPlayer.playerStateStream.listen((playerState) async {
        if (playerState == AudioPlaybackState.completed) {
          await _podcastProgressTracker.flush();
        }
      }),
    ];

    _syncSavedState();

    ref.onDispose(() {
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
    });

    return AudioPlayerState(
      loopMode: audioPlayer.loopMode,
      playing: audioPlayer.isPlaying,
      shuffled: audioPlayer.isShuffled,
      queueItems: [],
      collections: [],
    );
  }

  // Collection related methods
  Future<void> addCollections(List<String> collectionIds) async {
    state = state.copyWith(collections: [
      ...state.collections,
      ...collectionIds,
    ]);

    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        collections: Value(state.collections),
      ),
    );
  }

  Future<void> addCollection(String collectionId) async {
    await addCollections([collectionId]);
  }

  Future<void> removeCollections(List<String> collectionIds) async {
    state = state.copyWith(
      collections: state.collections
          .where((element) => !collectionIds.contains(element))
          .toList(),
    );

    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        collections: Value(state.collections),
      ),
    );
  }

  Future<void> removeCollection(String collectionId) async {
    await removeCollections([collectionId]);
  }

  Future<void> addTracksAtFirst(
    Iterable<SpotubeTrackObject> tracks, {
    bool allowDuplicates = false,
  }) async {
    _assertAllowedTracks(tracks);
    if (state.queueItems.length <= 1) {
      return addTracks(tracks);
    }

    final addableTracks = _blacklist
        .filter(tracks)
        .where(
          (track) =>
              allowDuplicates ||
              !state.queueItems.any((element) =>
                  element.musicTrack != null &&
                  _compareTracks(element.musicTrack!, track)),
        )
        .toList();

    final insertionIndex = max(state.currentIndex, 0) + 1;
    final insertionIndexInQueue = min(insertionIndex, state.queueItems.length);
    final updatedItems = List<PlaybackQueueItem>.of(state.queueItems)
      ..insertAll(
        insertionIndexInQueue,
        addableTracks.map(MusicQueueItem.new),
      );
    state = state.copyWith(queueItems: updatedItems);

    for (int i = 0; i < addableTracks.length; i++) {
      final track = addableTracks.elementAt(i);

      await audioPlayer.addTrackAt(
        SpotubeMedia(track),
        insertionIndexInQueue + i,
      );
    }

    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: Value(max(state.currentIndex, 0)),
      ),
    );
  }

  Future<void> addTrack(SpotubeTrackObject track) async {
    _assertAllowedTrack(track);

    if (_blacklist.contains(track)) {
      return;
    }
    if (state.queueItems.any((element) =>
        element.musicTrack != null &&
        _compareTracks(element.musicTrack!, track))) {
      return;
    }

    state = state.copyWith(
      queueItems: [...state.queueItems, MusicQueueItem(track)],
    );

    await audioPlayer.addTrack(SpotubeMedia(track));

    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: Value(max(state.currentIndex, 0)),
      ),
    );
  }

  Future<void> addTracks(Iterable<SpotubeTrackObject> tracks) async {
    _assertAllowedTracks(tracks);

    tracks = _blacklist.filter(tracks).toList();
    final items = tracks.map(MusicQueueItem.new).toList();
    state = state.copyWith(queueItems: [...state.queueItems, ...items]);

    for (final track in tracks) {
      await audioPlayer.addTrack(SpotubeMedia(track));
    }

    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: Value(max(state.currentIndex, 0)),
      ),
    );
  }

  Future<void> removeTrack(String trackId) async {
    final index = state.queueItems
        .indexWhere((element) => element.musicTrack?.id == trackId);

    if (index == -1) return;

    state = state.copyWith(
      queueItems: List.of(state.queueItems)..removeAt(index),
    );

    await audioPlayer.removeTrack(index);

    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: Value(max(state.currentIndex, 0)),
      ),
    );
  }

  Future<void> removeTracks(Iterable<String> trackIds) async {
    final trackIndexes = state.queueItems
        .mapIndexed((index, item) => (index, item))
        .where((entry) =>
            entry.$2.musicTrack != null &&
            trackIds.contains(entry.$2.musicTrack!.id))
        .map((entry) => entry.$1)
        .toList()
      ..sort((a, b) => b.compareTo(a));

    final tracks = state.queueItems.where(
      (element) =>
          element.musicTrack == null ||
          !trackIds.contains(element.musicTrack!.id),
    );

    state = state.copyWith(
      queueItems: tracks.toList(),
    );

    for (final index in trackIndexes) {
      await audioPlayer.removeTrack(index);
    }

    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: Value(max(state.currentIndex, 0)),
      ),
    );
  }

  bool _compareTracks(SpotubeTrackObject a, SpotubeTrackObject b) {
    if (a.runtimeType != b.runtimeType) {
      return false;
    }

    return a is SpotubeLocalTrackObject && b is SpotubeLocalTrackObject
        ? a.path == b.path
        : a.id == b.id;
  }

  Future<void> load(
    List<SpotubeTrackObject> tracks, {
    int initialIndex = 0,
    bool autoPlay = false,
  }) async {
    _assertAllowedTracks(tracks);
    await loadQueueItems(
      _blacklist.filter(tracks).map(MusicQueueItem.new).toList(),
      initialIndex: initialIndex,
      autoPlay: autoPlay,
    );
  }

  Future<void> loadPodcastEpisodes(
    PodcastShow show,
    List<PodcastEpisode> episodes, {
    int initialIndex = 0,
    bool autoPlay = false,
  }) async {
    await loadQueueItems(
      episodes
          .map((episode) => PodcastQueueItem(show: show, episode: episode))
          .toList(),
      initialIndex: initialIndex,
      autoPlay: autoPlay,
    );
  }

  Future<void> loadQueueItems(
    List<PlaybackQueueItem> items, {
    int initialIndex = 0,
    bool autoPlay = false,
  }) async {
    await _podcastProgressTracker.flush();
    final allowedItems = items.where((item) {
      final track = item.musicTrack;
      return track == null || !_blacklist.contains(track);
    }).toList();
    if (allowedItems.isEmpty) return;

    for (final item in allowedItems) {
      if (item is PodcastQueueItem && !item.hasValidEnclosure) {
        throw ArgumentError(
          'Podcast queue items must have valid HTTP(S) enclosure URLs.',
        );
      }
    }

    final medias =
        allowedItems.map(SpotubeMedia.queueItem).toList().unique((a, b) {
      if (a.item is PodcastQueueItem && b.item is PodcastQueueItem) {
        return a.item.identityKey == b.item.identityKey;
      }
      return a.uri == b.uri;
    });
    if (medias.isEmpty) return;

    final safeInitialIndex = initialIndex.clamp(0, medias.length - 1);
    final currentTrack = medias[safeInitialIndex].item.musicTrack;
    if (currentTrack is SpotubeFullTrackObject) {
      ref.read(sourcedTrackProvider(currentTrack).future);
    }

    state = state.copyWith(
      queueItems: medias.map((media) => media.item).toList(),
      currentIndex: safeInitialIndex,
      collections: [],
    );

    await audioPlayer.openPlaylist(
      medias,
      initialIndex: safeInitialIndex,
      autoPlay: autoPlay,
    );
    final activeItem = state.activeQueueItem;
    if (activeItem != null) await _restorePodcastProgress(activeItem);

    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: Value(max(state.currentIndex, 0)),
      ),
    );
  }

  Future<void> addPodcastEpisodes(
    PodcastShow show,
    List<PodcastEpisode> episodes,
  ) async {
    final items = episodes
        .map((episode) => PodcastQueueItem(show: show, episode: episode))
        .toList();
    if (items.any((item) => !item.hasValidEnclosure)) {
      throw ArgumentError(
        'Podcast episodes must have valid HTTP(S) enclosure URLs.',
      );
    }
    final known = state.queueItems.map((item) => item.identityKey).toSet();
    final additions =
        items.where((item) => known.add(item.identityKey)).toList();
    if (additions.isEmpty) return;

    state = state.copyWith(queueItems: [...state.queueItems, ...additions]);
    for (final item in additions) {
      await audioPlayer.addTrack(SpotubeMedia.queueItem(item));
    }
    await _updatePlayerState(
      AudioPlayerStateTableCompanion(tracks: Value(state.queueItems)),
    );
  }

  Future<void> addPodcastEpisode(
    PodcastShow show,
    PodcastEpisode episode,
  ) =>
      addPodcastEpisodes(show, [episode]);

  Future<void> removeQueueItem(String identityKey) async {
    final index = state.queueItems.indexWhere(
      (item) => item.identityKey == identityKey,
    );
    if (index < 0) return;
    if (index == state.currentIndex) {
      await _podcastProgressTracker.flush();
    }
    state = state.copyWith(
      queueItems: List.of(state.queueItems)..removeAt(index),
    );
    await audioPlayer.removeTrack(index);
    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: Value(max(state.currentIndex, 0)),
      ),
    );
  }

  Future<void> jumpToQueueItem(PlaybackQueueItem item) async {
    final index = state.queueItems.indexWhere(
      (queueItem) => queueItem.identityKey == item.identityKey,
    );
    if (index >= 0) await audioPlayer.jumpTo(index);
  }

  Future<void> swapActiveSource() async {
    if (state.activeTrack is! SpotubeFullTrackObject) {
      return;
    }

    final oldState = state;
    await audioPlayer.stop();

    await loadQueueItems(
      oldState.queueItems,
      initialIndex: oldState.currentIndex,
      autoPlay: true,
    );
    state = state.copyWith(
      collections: oldState.collections,
      loopMode: oldState.loopMode,
      playing: oldState.playing,
      shuffled: false,
    );
    await audioPlayer.setLoopMode(oldState.loopMode);
    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: Value(state.currentIndex),
        collections: Value(state.collections),
        loopMode: Value(state.loopMode),
        playing: Value(state.playing),
        shuffled: Value(state.shuffled),
      ),
    );
  }

  Future<void> jumpToTrack(SpotubeTrackObject track) async {
    final index = state.queueItems.indexWhere((element) =>
        element.musicTrack != null &&
        _compareTracks(element.musicTrack!, track));
    if (index == -1) return;
    await audioPlayer.jumpTo(index);
  }

  Future<void> moveTrack(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex ||
        newIndex < 0 ||
        oldIndex < 0 ||
        newIndex > state.queueItems.length - 1 ||
        oldIndex > state.queueItems.length - 1) {
      return;
    }

    await audioPlayer.moveTrack(oldIndex, newIndex);
  }

  Future<void> stop() async {
    state = state.copyWith(
      queueItems: [],
      currentIndex: 0,
      collections: [],
      loopMode: PlaylistMode.none,
      playing: false,
      shuffled: false,
    );
    await audioPlayer.stop();
    await _updatePlayerState(
      AudioPlayerStateTableCompanion(
        tracks: Value(state.queueItems),
        currentIndex: const Value(0),
        collections: const Value(<String>[]),
        loopMode: const Value(PlaylistMode.none),
        playing: const Value(false),
        shuffled: const Value(false),
      ),
    );
    ref.read(discordProvider.notifier).clear();
  }
}

final audioPlayerProvider =
    NotifierProvider<AudioPlayerNotifier, AudioPlayerState>(
  () => AudioPlayerNotifier(),
);
