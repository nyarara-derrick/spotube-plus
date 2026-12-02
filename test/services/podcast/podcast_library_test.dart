import 'dart:convert';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/provider/podcast/podcast.dart';
import 'package:spotube/services/kv_store/kv_store.dart';
import 'package:test/test.dart';

final _show = PodcastShow(
  id: 'show-1',
  title: 'Podcast show',
  author: 'Podcast author',
  feedUrl: Uri.https('feed.example.test', '/show.xml'),
  artworkUrl: Uri.https('cdn.example.test', '/show.jpg'),
  description: 'Podcast description',
);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues(const {});
    await KVStoreService.initialize();
  });

  test('follows and unfollows a podcast with persistent state', () async {
    SharedPreferences.setMockInitialValues(const {});
    await KVStoreService.initialize();

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(podcastLibraryProvider.notifier);
    expect(notifier.isFollowing(_show), isFalse);

    await notifier.follow(_show);
    expect(container.read(podcastLibraryProvider), [_show]);

    final raw =
        KVStoreService.sharedPreferences.getStringList('followedPodcasts');
    expect(raw, hasLength(1));
    expect(jsonDecode(raw!.single)['id'], _show.id);

    await notifier.unfollow(_show);
    expect(container.read(podcastLibraryProvider), isEmpty);
    expect(
      KVStoreService.sharedPreferences.getStringList('followedPodcasts'),
      isEmpty,
    );
  });

  test('restores followed podcasts from persisted JSON', () async {
    SharedPreferences.setMockInitialValues({
      'followedPodcasts': [jsonEncode(_show.toJson())],
    });
    await KVStoreService.initialize();

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final shows = container.read(podcastLibraryProvider);
    expect(shows, hasLength(1));
    expect(shows.single.id, _show.id);
    expect(shows.single.title, _show.title);
  });

  test('ignores malformed persisted podcast entries', () async {
    SharedPreferences.setMockInitialValues({
      'followedPodcasts': ['not-json'],
    });
    await KVStoreService.initialize();

    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(podcastLibraryProvider), isEmpty);
  });
}
