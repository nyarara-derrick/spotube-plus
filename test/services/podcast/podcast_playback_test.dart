import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:media_kit/media_kit.dart' hide Track;
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/models/database/database.dart';
import 'package:spotube/models/metadata/metadata.dart';
import 'package:spotube/models/playback/playback_queue_item.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/provider/audio_player/state.dart';
import 'package:spotube/services/audio_player/audio_player.dart';
import 'package:spotube/services/podcast/podcast_progress.dart';
import 'package:test/test.dart';

final _artist = SpotubeSimpleArtistObject(
  id: 'artist-1',
  name: 'Artist',
  externalUri: 'https://music.example/artist',
);

final _track = SpotubeFullTrackObject(
  id: 'track-1',
  name: 'Music track',
  externalUri: 'https://music.example/track/1',
  artists: [_artist],
  album: SpotubeSimpleAlbumObject(
    id: 'album-1',
    name: 'Album',
    externalUri: 'https://music.example/album/1',
    artists: [_artist],
    albumType: SpotubeAlbumType.album,
  ),
  durationMs: 180000,
  isrc: 'TEST00000001',
  explicit: false,
);

final _show = PodcastShow(
  id: 'show-1',
  title: 'Podcast show',
  author: 'Podcast author',
  feedUrl: Uri.https('feed.example.test', '/show.xml'),
  artworkUrl: Uri.https('cdn.example.test', '/show.jpg'),
);

PodcastEpisode _episode(String id,
        {String url = 'https://cdn.example.test/a.mp3'}) =>
    PodcastEpisode(
      id: id,
      title: 'Episode $id',
      description: 'Episode description',
      publishedAt: DateTime.utc(2025),
      duration: const Duration(minutes: 30),
      artworkUrl: null,
      enclosureUrl: Uri.parse(url),
    );

void main() {
  group('PlaybackQueueItem', () {
    test('reads untagged persisted music queue items', () {
      final item = PlaybackQueueItem.fromJson(_track.toJson());

      expect(item, isA<MusicQueueItem>());
      expect(item.musicTrack?.id, _track.id);
    });

    test('round-trips tagged mixed queue items and legacy player state', () {
      final podcastItem = PodcastQueueItem(
        show: _show,
        episode: _episode('episode-1'),
      );
      final restoredPodcast = PlaybackQueueItem.fromJson(podcastItem.toJson());
      final restoredMusic = PlaybackQueueItem.fromJson(
        MusicQueueItem(_track).toJson(),
      );

      expect(restoredPodcast.podcastShow?.id, _show.id);
      expect(restoredPodcast.podcastEpisode?.id, 'episode-1');
      expect(restoredMusic.musicTrack?.id, _track.id);

      final restoredState = AudioPlayerState.fromJson({
        'playing': false,
        'loopMode': 'none',
        'shuffled': false,
        'collections': <String>[],
        'currentIndex': 0,
        'tracks': [_track.toJson()],
      });
      expect(restoredState.activeTrack?.id, _track.id);
    });

    test('constructs podcast media from its validated direct enclosure URL',
        () {
      final item = PodcastQueueItem(show: _show, episode: _episode('direct'));
      final media = SpotubeMedia.queueItem(item);

      expect(media.uri, item.episode.enclosureUrl.toString());
      expect(media.extras?['type'], 'podcast');
      expect(SpotubeMedia.media(media).item.podcastEpisode?.id, 'direct');
    });

    test('keeps music media on the existing stream endpoint', () {
      SpotubeMedia.serverPort = 4578;
      final media = SpotubeMedia.queueItem(MusicQueueItem(_track));

      expect(media.uri, contains('/stream/${_track.id}'));
      expect(media.uri, startsWith('http://'));
      expect(SpotubeMedia.media(media).item.musicTrack?.id, _track.id);
    });

    test('switches active queue identity between music and podcasts', () {
      final podcastItem = PodcastQueueItem(
        show: _show,
        episode: _episode('switch'),
      );
      final queue = [
        MusicQueueItem(_track),
        podcastItem,
      ];
      final state = AudioPlayerState(
        playing: false,
        loopMode: PlaylistMode.none,
        shuffled: false,
        collections: const [],
        queueItems: queue,
      );

      expect(state.activeTrack?.id, _track.id);
      final podcastState = state.copyWith(currentIndex: 1);
      expect(podcastState.activeTrack, isNull);
      expect(podcastState.activePodcastEpisode?.id, 'switch');
      expect(podcastState.copyWith(currentIndex: 0).activeTrack?.id, _track.id);
    });

    test('rejects invalid podcast enclosure URLs', () {
      final item = PodcastQueueItem(
        show: _show,
        episode: _episode('invalid', url: 'file:///tmp/episode.mp3'),
      );

      expect(item.hasValidEnclosure, isFalse);
      expect(
        () => SpotubeMedia.queueItem(item),
        throwsArgumentError,
      );
    });
  });

  group('PodcastProgressRepository', () {
    late AppDatabase database;
    late PodcastProgressRepository repository;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = PodcastProgressRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    test('persists and restores progress by episode identity', () async {
      final item = PodcastQueueItem(show: _show, episode: _episode('resume'));
      const position = Duration(minutes: 12, seconds: 15);

      await repository.save(item, position, item.itemDuration);
      final restored = await repository.get(item);

      expect(restored?.episodeKey, item.identityKey);
      expect(restored?.position, position);
      expect(restored?.duration, item.itemDuration);
    });

    test('does not save nonpositive or beyond-duration positions', () async {
      final item = PodcastQueueItem(show: _show, episode: _episode('invalid'));

      await repository.save(item, Duration.zero, item.itemDuration);
      await repository.save(
        item,
        const Duration(minutes: 31),
        item.itemDuration,
      );

      expect(await repository.get(item), isNull);
    });
  });

  test('v11 to v12 migration preserves preferences and the music queue',
      () async {
    final directory = await Directory.systemTemp.createTemp('spotube-db-');
    final file = File('${directory.path}/db.sqlite');
    var database = AppDatabase.forTesting(NativeDatabase(file));

    await database.into(database.preferencesTable).insert(
          PreferencesTableCompanion.insert(
            interfaceDensity: const Value(InterfaceDensity.compact),
            endlessPlayback: const Value(true),
          ),
        );
    await database.into(database.audioPlayerStateTable).insert(
          AudioPlayerStateTableCompanion.insert(
            id: const Value(0),
            playing: false,
            loopMode: PlaylistMode.none,
            shuffled: false,
            collections: const [],
            tracks: Value([MusicQueueItem(_track)]),
            currentIndex: const Value(0),
          ),
        );

    await database.customStatement('DROP TABLE podcast_progress_table');
    await database.customStatement('PRAGMA user_version = 11');
    await database.close();

    database = AppDatabase.forTesting(NativeDatabase(file));
    final preferences =
        await database.select(database.preferencesTable).getSingle();
    final playerState =
        await database.select(database.audioPlayerStateTable).getSingle();

    expect(preferences.interfaceDensity, InterfaceDensity.compact);
    expect(preferences.endlessPlayback, isTrue);
    expect(playerState.tracks.single.musicTrack?.id, _track.id);
    expect(await database.select(database.podcastProgressTable).get(), isEmpty);

    await database.close();
    await directory.delete(recursive: true);
  });

  group('PodcastProgressTracker', () {
    test('flushes the prior episode when playback switches items', () async {
      final saved = <String, Duration>{};
      final tracker = PodcastProgressTracker(
        interval: const Duration(hours: 1),
        persist: (item, position, _) async {
          saved[item.identityKey] = position;
        },
      );
      final first = PodcastQueueItem(show: _show, episode: _episode('first'));
      final second = PodcastQueueItem(show: _show, episode: _episode('second'));

      tracker.update(
          first, const Duration(minutes: 4), const Duration(minutes: 30));
      tracker.update(
          second, const Duration(minutes: 1), const Duration(minutes: 30));
      await tracker.flush();

      expect(saved[first.identityKey], const Duration(minutes: 4));
      expect(saved[second.identityKey], const Duration(minutes: 1));
    });
  });
}
