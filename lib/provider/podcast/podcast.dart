import 'dart:convert';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:spotube/models/playback/playback_queue_item.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/provider/database/database.dart';
import 'package:spotube/services/kv_store/kv_store.dart';
import 'package:spotube/services/podcast/podcast_progress.dart';
import 'package:spotube/services/podcast/podcast_service.dart';

const _followedPodcastsKey = 'followedPodcasts';

final podcastServiceProvider =
    Provider<PodcastService>((ref) => PodcastService());

final podcastSearchProvider = FutureProvider.autoDispose
    .family<List<PodcastShow>, String>((ref, query) async {
  final term = query.trim();
  if (term.isEmpty) return const [];
  return ref.read(podcastServiceProvider).searchShows(term, limit: 30);
});

final podcastFeedProvider = FutureProvider.autoDispose
    .family<PodcastFeed, PodcastShow>((ref, show) async {
  return ref.read(podcastServiceProvider).fetchFeed(show);
});

final podcastProgressRepositoryProvider =
    Provider<PodcastProgressRepository>((ref) {
  return PodcastProgressRepository(ref.watch(databaseProvider));
});

final podcastEpisodeProgressProvider = FutureProvider.autoDispose
    .family<PodcastPlaybackProgress?, PodcastQueueItem>((ref, item) async {
  return ref.read(podcastProgressRepositoryProvider).get(item);
});

final podcastLibraryProvider =
    NotifierProvider<PodcastLibraryNotifier, List<PodcastShow>>(
  PodcastLibraryNotifier.new,
);

class PodcastLibraryNotifier extends Notifier<List<PodcastShow>> {
  @override
  List<PodcastShow> build() {
    final raw =
        KVStoreService.sharedPreferences.getStringList(_followedPodcastsKey);
    if (raw == null) return const [];

    final shows = <PodcastShow>[];
    for (final value in raw) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is Map) {
          shows.add(PodcastShow.fromJson(decoded.cast<String, dynamic>()));
        }
      } on FormatException {
        // Ignore malformed legacy entries and keep the library usable.
      }
    }
    return List.unmodifiable(shows);
  }

  bool isFollowing(PodcastShow show) => state.any((item) => item.id == show.id);

  Future<void> follow(PodcastShow show) async {
    if (isFollowing(show)) return;
    state = List.unmodifiable([...state, show]);
    await _persist();
  }

  Future<void> unfollow(PodcastShow show) async {
    if (!isFollowing(show)) return;
    state = List.unmodifiable(
      state.where((item) => item.id != show.id).toList(growable: false),
    );
    await _persist();
  }

  Future<void> _persist() async {
    await KVStoreService.sharedPreferences.setStringList(
      _followedPodcastsKey,
      state.map((show) => jsonEncode(show.toJson())).toList(growable: false),
    );
  }
}
