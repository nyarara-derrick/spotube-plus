import 'dart:io';

import 'package:dio/dio.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/services/podcast/podcast_catalog_service.dart';
import 'package:spotube/services/podcast/podcast_rss_parser.dart';
import 'package:spotube/services/podcast/podcast_service.dart';
import 'package:test/test.dart';

final _show = PodcastShow(
  id: '12345',
  title: 'Catalog Show',
  author: 'Catalog Author',
  feedUrl: Uri.https('feed.example.test', '/show.xml'),
  artworkUrl: Uri.https('cdn.example.test', '/catalog.jpg'),
);

void main() {
  group('PodcastCatalogService', () {
    test('searches and looks up shows using keyless Apple-compatible routes',
        () async {
      final requests = <RequestOptions>[];
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              requests.add(options);
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  data: {
                    'resultCount': 1,
                    'results': [
                      {
                        'collectionId': 12345,
                        'collectionName': 'Catalog Show',
                        'artistName': 'Catalog Author',
                        'feedUrl': 'https://feed.example.test/show.xml',
                        'artworkUrl600': 'https://cdn.example.test/show.jpg',
                        'trackCount': 42,
                      }
                    ],
                  },
                ),
              );
            },
          ),
        );
      final service = PodcastCatalogService(dio: dio);

      final results = await service.searchShows('  example show  ');
      final lookedUp = await service.lookupShow('12345');

      expect(results, hasLength(1));
      expect(results.single.id, '12345');
      expect(results.single.title, 'Catalog Show');
      expect(results.single.author, 'Catalog Author');
      expect(results.single.episodeCount, 42);
      expect(lookedUp?.feedUrl, _show.feedUrl);
      expect(
          requests.map((request) => request.uri.path), ['/search', '/lookup']);
      expect(requests.first.uri.queryParameters['term'], 'example show');
      expect(requests.first.uri.queryParameters['media'], 'podcast');
      expect(requests.first.uri.queryParameters['entity'], 'podcast');
      expect(requests.last.uri.queryParameters['id'], '12345');
      expect(
          requests.every(
            (request) => !request.headers.keys
                .any((key) => key.toLowerCase().contains('auth')),
          ),
          isTrue);
    });

    test('returns an empty result for blank search terms', () async {
      final service = PodcastCatalogService(dio: Dio());
      expect(await service.searchShows('  '), isEmpty);
    });

    test('reports catalog HTTP failures clearly', () async {
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) => handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 503,
                data: const {'message': 'unavailable'},
              ),
            ),
          ),
        );

      expect(
        () => PodcastCatalogService(dio: dio).searchShows('test'),
        throwsA(
          isA<PodcastCatalogException>().having(
            (error) => error.failure,
            'failure',
            PodcastRequestFailure.httpStatus,
          ),
        ),
      );
    });

    test('reports catalog network failures clearly', () async {
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) => handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
                message: 'offline',
              ),
            ),
          ),
        );

      expect(
        () => PodcastCatalogService(dio: dio).searchShows('test'),
        throwsA(
          isA<PodcastCatalogException>().having(
            (error) => error.failure,
            'failure',
            PodcastRequestFailure.network,
          ),
        ),
      );
    });
  });

  group('PodcastRssParser', () {
    late String fixture;
    late PodcastRssParser parser;

    setUpAll(() {
      fixture = File('test/fixtures/podcast/sample_rss.xml').readAsStringSync();
      parser = const PodcastRssParser();
    });

    test('parses show metadata and common RSS podcast episode fields', () {
      final feed = parser.parse(fixture, _show);

      expect(feed.show.title, 'Feed Show');
      expect(feed.show.author, 'Feed Author');
      expect(feed.show.description, 'A sample show.');
      expect(feed.show.artworkUrl, Uri.https('cdn.example.test', '/show.jpg'));
      expect(feed.show.episodeCount, 1);
      expect(feed.episodes, hasLength(1));
      expect(feed.issues, hasLength(2));

      final episode = feed.episodes.single;
      expect(episode.id, 'episode-one-guid');
      expect(episode.title, 'Episode One');
      expect(episode.description, 'Episode description.');
      expect(episode.publishedAt, DateTime.utc(2002, 10, 2, 13));
      expect(
          episode.duration, const Duration(hours: 1, minutes: 2, seconds: 3));
      expect(episode.artworkUrl,
          Uri.https('cdn.example.test', '/episode-one.jpg'));
      expect(episode.enclosureUrl,
          Uri.https('cdn.example.test', '/episode-one.mp3'));
    });

    test('reports malformed XML and unsupported feed formats', () {
      expect(
        () => parser.parse('<rss><channel>', _show),
        throwsA(isA<PodcastFeedFormatException>()),
      );
      expect(
        () => parser.parse('<feed><entry/></feed>', _show),
        throwsA(isA<PodcastFeedFormatException>()),
      );
    });

    test('accepts minimal RSS and falls back to catalog show metadata', () {
      final feed = parser.parse(
        '<rss version="2.0"><channel><item>'
        '<title>Minimal Episode</title>'
        '<enclosure url="https://cdn.example.test/minimal.mp3"/>'
        '</item></channel></rss>',
        _show,
      );

      expect(feed.show.title, _show.title);
      expect(feed.show.author, _show.author);
      expect(feed.episodes.single.title, 'Minimal Episode');
      expect(feed.episodes.single.duration, isNull);
      expect(feed.episodes.single.publishedAt, isNull);
    });

    test('normalizes RFC 822 publication dates with numeric timezones', () {
      final feed = parser.parse(
        '<rss version="2.0"><channel><item>'
        '<title>Offset Episode</title>'
        '<pubDate>Wed, 02 Oct 2002 15:00:00 +0200</pubDate>'
        '<enclosure url="https://cdn.example.test/offset.mp3" '
        'type="audio/mpeg"/>'
        '</item></channel></rss>',
        _show,
      );

      expect(feed.episodes.single.publishedAt, DateTime.utc(2002, 10, 2, 13));
    });
  });

  group('PodcastService', () {
    test('fetches a feed with an injectable mocked HTTP client', () async {
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) => handler.resolve(
              Response<String>(
                requestOptions: options,
                data: File('test/fixtures/podcast/sample_rss.xml')
                    .readAsStringSync(),
              ),
            ),
          ),
        );

      final feed = await PodcastService(dio: dio).fetchFeed(_show);
      expect(feed.episodes, hasLength(1));
      expect(feed.episodes.single.enclosureUrl.scheme, 'https');
    });

    test('reports feed HTTP errors clearly', () async {
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) => handler.resolve(
              Response<String>(
                requestOptions: options,
                statusCode: 404,
                data: 'not found',
              ),
            ),
          ),
        );

      expect(
        () => PodcastService(dio: dio).fetchFeed(_show),
        throwsA(
          isA<PodcastFeedHttpException>().having(
            (error) => error.statusCode,
            'statusCode',
            404,
          ),
        ),
      );
    });
  });
}
