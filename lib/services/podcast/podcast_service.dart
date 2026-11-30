import 'package:dio/dio.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/services/dio/dio.dart';
import 'package:spotube/services/podcast/podcast_catalog_service.dart';
import 'package:spotube/services/podcast/podcast_rss_parser.dart';

class PodcastService {
  final Dio _dio;
  final PodcastCatalogService _catalog;
  final PodcastRssParser _rssParser;

  PodcastService({
    Dio? dio,
    PodcastRssParser rssParser = const PodcastRssParser(),
  })  : _dio = dio ?? globalDio,
        _catalog = PodcastCatalogService(dio: dio ?? globalDio),
        _rssParser = rssParser;

  Future<List<PodcastShow>> searchShows(String query, {int limit = 20}) =>
      _catalog.searchShows(query, limit: limit);

  Future<PodcastShow?> lookupShow(String id) => _catalog.lookupShow(id);

  Future<PodcastFeed> fetchFeed(PodcastShow show) async {
    final feedUri = show.feedUrl;
    if (!_isHttpUri(feedUri)) {
      throw const PodcastFeedFormatException(
        'Podcast feed URL must use HTTP or HTTPS.',
      );
    }

    try {
      final response = await _dio.getUri<String>(
        feedUri,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: true,
          maxRedirects: 5,
          headers: const {
            'Accept':
                'application/rss+xml, application/xml, text/xml;q=0.9, */*;q=0.8',
          },
        ),
      );
      if (response.statusCode != null &&
          (response.statusCode! < 200 || response.statusCode! >= 300)) {
        throw PodcastFeedHttpException(response.statusCode!);
      }

      final finalUri = response.realUri;
      if (!_isHttpUri(finalUri)) {
        throw const PodcastFeedFormatException(
          'Podcast feed redirected to an unsupported URL scheme.',
        );
      }
      final body = response.data;
      if (body == null || body.trim().isEmpty) {
        throw const PodcastFeedFormatException(
          'Podcast feed response was empty.',
        );
      }
      return _rssParser.parse(body, show);
    } on PodcastFeedException {
      rethrow;
    } on DioException catch (error) {
      if (error.response?.statusCode case final statusCode?) {
        throw PodcastFeedHttpException(statusCode);
      }
      throw PodcastFeedNetworkException(
        'Podcast feed request failed: ${error.message ?? error.type.name}.',
      );
    }
  }

  bool _isHttpUri(Uri uri) =>
      uri.hasAuthority && (uri.scheme == 'http' || uri.scheme == 'https');
}
