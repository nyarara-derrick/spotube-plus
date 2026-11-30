import 'package:spotube/models/metadata/metadata.dart';
import 'package:spotube/models/podcast/podcast.dart';

sealed class PlaybackQueueItem {
  const PlaybackQueueItem();

  String get id;
  String get title;
  String get subtitle;
  Uri? get artworkUrl;
  Duration? get itemDuration;
  Uri? get externalUri;

  SpotubeTrackObject? get musicTrack => null;
  PodcastShow? get podcastShow => null;
  PodcastEpisode? get podcastEpisode => null;

  String get identityKey => switch (this) {
        MusicQueueItem(:final track) => track is SpotubeLocalTrackObject
            ? 'local:${track.path}'
            : 'music:${track.id}',
        PodcastQueueItem(:final show, :final episode) =>
          'podcast:${show.id}:${episode.id}',
      };

  Map<String, dynamic> toJson();

  static PlaybackQueueItem fromJson(Map<String, dynamic> json) {
    final type = json['type'];
    if (type != null && type != 'music' && type != 'podcast') {
      throw const FormatException('Unknown playback queue item type.');
    }
    if (type == 'podcast') {
      final showJson = json['show'];
      final episodeJson = json['episode'];
      if (showJson is! Map || episodeJson is! Map) {
        throw const FormatException('Invalid podcast queue item.');
      }
      return PodcastQueueItem(
        show: PodcastShow.fromJson(showJson.cast<String, dynamic>()),
        episode: PodcastEpisode.fromJson(
          episodeJson.cast<String, dynamic>(),
        ),
      );
    }

    final trackJson = type == 'music' ? json['track'] : json;
    if (trackJson is! Map) {
      throw const FormatException('Invalid music queue item.');
    }
    return MusicQueueItem(
      SpotubeTrackObject.fromJson(trackJson.cast<String, dynamic>()),
    );
  }
}

class MusicQueueItem extends PlaybackQueueItem {
  final SpotubeTrackObject track;

  const MusicQueueItem(this.track);

  @override
  String get id => track.id;
  @override
  String get title => track.name;
  @override
  String get subtitle => track.artists.asString();
  @override
  Uri? get artworkUrl => Uri.tryParse(
        track.album.images.asUrlString(placeholder: ImagePlaceholder.albumArt),
      );
  @override
  Duration get itemDuration => Duration(milliseconds: track.durationMs);
  @override
  Uri? get externalUri => Uri.tryParse(track.externalUri);
  @override
  SpotubeTrackObject get musicTrack => track;

  @override
  Map<String, dynamic> toJson() => track.toJson();
}

class PodcastQueueItem extends PlaybackQueueItem {
  final PodcastShow show;
  final PodcastEpisode episode;

  const PodcastQueueItem({
    required this.show,
    required this.episode,
  });

  @override
  String get id => episode.id;
  @override
  String get title => episode.title;
  @override
  String get subtitle => show.title;
  @override
  Uri? get artworkUrl => episode.artworkUrl ?? show.artworkUrl;
  @override
  Duration? get itemDuration => episode.duration;
  @override
  Uri? get externalUri => episode.enclosureUrl;
  @override
  PodcastShow get podcastShow => show;
  @override
  PodcastEpisode get podcastEpisode => episode;

  bool get hasValidEnclosure {
    final uri = episode.enclosureUrl;
    return uri.hasAuthority && (uri.scheme == 'http' || uri.scheme == 'https');
  }

  @override
  Map<String, dynamic> toJson() => {
        'type': 'podcast',
        'show': show.toJson(),
        'episode': episode.toJson(),
      };
}
