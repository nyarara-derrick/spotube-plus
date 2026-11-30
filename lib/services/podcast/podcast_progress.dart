import 'dart:async';

import 'package:drift/drift.dart';
import 'package:spotube/models/database/database.dart';
import 'package:spotube/models/playback/playback_queue_item.dart';
import 'package:spotube/services/logger/logger.dart';

class PodcastPlaybackProgress {
  final String episodeKey;
  final Duration position;
  final Duration? duration;
  final DateTime updatedAt;

  const PodcastPlaybackProgress({
    required this.episodeKey,
    required this.position,
    required this.duration,
    required this.updatedAt,
  });
}

class PodcastProgressRepository {
  final AppDatabase database;

  const PodcastProgressRepository(this.database);

  Future<PodcastPlaybackProgress?> get(PlaybackQueueItem item) async {
    final key = item.identityKey;
    final row = await (database.select(database.podcastProgressTable)
          ..where((table) => table.episodeKey.equals(key)))
        .getSingleOrNull();
    if (row == null || row.positionMs <= 0) return null;

    final position = Duration(milliseconds: row.positionMs);
    final duration =
        row.durationMs == null ? null : Duration(milliseconds: row.durationMs!);
    if (duration != null &&
        (duration <= Duration.zero || position >= duration)) {
      return null;
    }

    return PodcastPlaybackProgress(
      episodeKey: key,
      position: position,
      duration: duration,
      updatedAt: row.updatedAt,
    );
  }

  Future<void> save(
    PlaybackQueueItem item,
    Duration position,
    Duration? duration,
  ) async {
    if (item.podcastEpisode == null ||
        position <= Duration.zero ||
        (duration != null &&
            (duration <= Duration.zero || position > duration))) {
      return;
    }

    await database.into(database.podcastProgressTable).insertOnConflictUpdate(
          PodcastProgressTableCompanion.insert(
            episodeKey: item.identityKey,
            positionMs: position.inMilliseconds,
            durationMs: Value(duration?.inMilliseconds),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  }
}

class PodcastProgressTracker {
  final Future<void> Function(
    PlaybackQueueItem item,
    Duration position,
    Duration? duration,
  ) persist;
  final Duration interval;

  PlaybackQueueItem? _item;
  Duration? _position;
  Duration? _duration;
  DateTime? _lastPersistedAt;
  Future<void> _pendingWrites = Future.value();

  PodcastProgressTracker({
    required this.persist,
    this.interval = const Duration(seconds: 15),
  });

  void update(
    PlaybackQueueItem? item,
    Duration position,
    Duration duration,
  ) {
    if (item?.podcastEpisode == null) return;
    if (_item?.identityKey != item!.identityKey) {
      final previousItem = _item;
      final previousPosition = _position;
      if (previousItem != null &&
          previousPosition != null &&
          previousPosition > Duration.zero &&
          (_duration == null ||
              (_duration! > Duration.zero && previousPosition <= _duration!))) {
        _enqueuePersist(previousItem, previousPosition, _duration);
      }
      _item = item;
      _position = null;
      _duration = null;
      _lastPersistedAt = null;
    }
    if (position < Duration.zero ||
        (duration > Duration.zero && position > duration)) {
      return;
    }

    _position = position;
    _duration = duration > Duration.zero ? duration : item.itemDuration;
    final now = DateTime.now();
    final lastWrite = _lastPersistedAt;
    if (position > Duration.zero &&
        (lastWrite == null || now.difference(lastWrite) >= interval)) {
      _enqueuePersist(item, position, _duration);
    }
  }

  Future<void> flush() async {
    final item = _item;
    final position = _position;
    if (item == null || position == null || position <= Duration.zero) return;
    if (_duration != null &&
        (_duration! <= Duration.zero || position > _duration!)) {
      return;
    }
    _enqueuePersist(item, position, _duration);
    await _pendingWrites;
  }

  void _enqueuePersist(
    PlaybackQueueItem item,
    Duration position,
    Duration? duration,
  ) {
    if (position <= Duration.zero ||
        (duration != null && position > duration)) {
      return;
    }
    _pendingWrites = _pendingWrites.then((_) async {
      await persist(item, position, duration);
      if (_item?.identityKey == item.identityKey) {
        _lastPersistedAt = DateTime.now();
      }
    }).catchError((Object error, StackTrace stack) {
      AppLogger.reportError(error, stack);
    });
  }
}
