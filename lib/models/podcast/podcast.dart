class PodcastShow {
  final String id;
  final String title;
  final String author;
  final Uri feedUrl;
  final Uri? artworkUrl;
  final String? description;
  final int? episodeCount;

  const PodcastShow({
    required this.id,
    required this.title,
    required this.author,
    required this.feedUrl,
    this.artworkUrl,
    this.description,
    this.episodeCount,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'feedUrl': feedUrl.toString(),
        'artworkUrl': artworkUrl?.toString(),
        'description': description,
        'episodeCount': episodeCount,
      };

  factory PodcastShow.fromJson(Map<String, dynamic> json) {
    final feedUrl = _validHttpUri(json['feedUrl'] as String?);
    final id = json['id'] as String?;
    final title = json['title'] as String?;
    final author = json['author'] as String?;
    if (feedUrl == null || id == null || title == null || author == null) {
      throw const FormatException('Invalid podcast show data.');
    }
    return PodcastShow(
      id: id,
      title: title,
      author: author,
      feedUrl: feedUrl,
      artworkUrl: _validHttpUri(json['artworkUrl'] as String?),
      description: json['description'] as String?,
      episodeCount: _asInt(json['episodeCount']),
    );
  }

  factory PodcastShow.fromCatalogJson(Map<String, dynamic> json) {
    final title = _firstString(json, const ['collectionName', 'title', 'name']);
    final author =
        _firstString(json, const ['artistName', 'author', 'ownerName']);
    final feedUrl = _validHttpUri(
      _firstString(json, const ['feedUrl', 'url']),
    );
    final id = _firstString(
      json,
      const ['collectionId', 'id', 'feedId'],
      fallback: feedUrl?.toString(),
    );

    if (title == null || feedUrl == null || id == null) {
      throw const PodcastCatalogFormatException(
        'Podcast catalog result is missing a title, id, or valid feed URL.',
      );
    }

    return PodcastShow(
      id: id,
      title: title,
      author: author?.trim().isNotEmpty == true ? author! : 'Unknown author',
      feedUrl: feedUrl,
      artworkUrl: _validHttpUri(
        _firstString(
          json,
          const ['artworkUrl600', 'artworkUrl100', 'artworkUrl'],
        ),
      ),
      description: _firstString(json, const ['description', 'summary']),
      episodeCount: _asInt(json['trackCount'] ?? json['episodeCount']),
    );
  }

  PodcastShow copyWithFeedMetadata({
    String? title,
    String? author,
    Uri? artworkUrl,
    String? description,
    int? episodeCount,
  }) {
    return PodcastShow(
      id: id,
      title: title ?? this.title,
      author: author ?? this.author,
      feedUrl: feedUrl,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      description: description ?? this.description,
      episodeCount: episodeCount ?? this.episodeCount,
    );
  }
}

class PodcastEpisode {
  final String id;
  final String title;
  final String description;
  final DateTime? publishedAt;
  final Duration? duration;
  final Uri? artworkUrl;
  final Uri enclosureUrl;

  const PodcastEpisode({
    required this.id,
    required this.title,
    required this.description,
    required this.publishedAt,
    required this.duration,
    required this.artworkUrl,
    required this.enclosureUrl,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'publishedAt': publishedAt?.toIso8601String(),
        'durationMs': duration?.inMilliseconds,
        'artworkUrl': artworkUrl?.toString(),
        'enclosureUrl': enclosureUrl.toString(),
      };

  factory PodcastEpisode.fromJson(Map<String, dynamic> json) {
    final enclosureUrl = _validHttpUri(json['enclosureUrl'] as String?);
    final id = json['id'] as String?;
    final title = json['title'] as String?;
    if (enclosureUrl == null || id == null || title == null) {
      throw const FormatException('Invalid podcast episode data.');
    }
    final publishedAt = json['publishedAt'] as String?;
    final durationMs = _asInt(json['durationMs']);
    return PodcastEpisode(
      id: id,
      title: title,
      description: json['description'] as String? ?? '',
      publishedAt:
          publishedAt == null ? null : DateTime.tryParse(publishedAt)?.toUtc(),
      duration: durationMs == null ? null : Duration(milliseconds: durationMs),
      artworkUrl: _validHttpUri(json['artworkUrl'] as String?),
      enclosureUrl: enclosureUrl,
    );
  }
}

class PodcastFeedIssue {
  final String episodeTitle;
  final String reason;

  const PodcastFeedIssue({
    required this.episodeTitle,
    required this.reason,
  });
}

class PodcastFeed {
  final PodcastShow show;
  final List<PodcastEpisode> episodes;
  final List<PodcastFeedIssue> issues;

  const PodcastFeed({
    required this.show,
    required this.episodes,
    this.issues = const [],
  });
}

enum PodcastRequestFailure {
  network,
  httpStatus,
  invalidResponse,
}

class PodcastCatalogException implements Exception {
  final PodcastRequestFailure failure;
  final String message;

  const PodcastCatalogException(this.failure, this.message);

  @override
  String toString() => 'PodcastCatalogException($failure): $message';
}

class PodcastCatalogFormatException extends PodcastCatalogException {
  const PodcastCatalogFormatException(String message)
      : super(PodcastRequestFailure.invalidResponse, message);
}

class PodcastFeedException implements Exception {
  final String message;

  const PodcastFeedException(this.message);

  @override
  String toString() => 'PodcastFeedException: $message';
}

class PodcastFeedNetworkException extends PodcastFeedException {
  const PodcastFeedNetworkException(super.message);
}

class PodcastFeedHttpException extends PodcastFeedException {
  final int statusCode;

  const PodcastFeedHttpException(this.statusCode)
      : super('Podcast feed request failed with HTTP status $statusCode.');
}

class PodcastFeedFormatException extends PodcastFeedException {
  const PodcastFeedFormatException(super.message);
}

String? _firstString(
  Map<String, dynamic> json,
  List<String> keys, {
  String? fallback,
}) {
  for (final key in keys) {
    final value = json[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is num) return value.toString();
  }
  return fallback;
}

Uri? _validHttpUri(String? value) {
  if (value == null) return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !uri.hasAuthority ||
      !(uri.scheme == 'http' || uri.scheme == 'https')) {
    return null;
  }
  return uri;
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
