import 'package:dio/dio.dart';
import 'package:spotube/models/podcast/podcast.dart';

class PodcastCatalogService {
  final Dio _dio;
  final Uri _baseUri;

  PodcastCatalogService({
    required Dio dio,
    Uri? baseUri,
  })  : _dio = dio,
        _baseUri = baseUri ?? Uri.https('api.podcastindex.org', '');

  Future<List<PodcastShow>> searchShows(
    String query, {
    int limit = 20,
  }) async {
    final term = query.trim();
    if (term.isEmpty) return const [];
    if (limit < 1 || limit > 200) {
      throw ArgumentError.value(limit, 'limit', 'Must be between 1 and 200.');
    }

    final response = await _getJson(
      _baseUri.replace(
        path: '/search',
        queryParameters: {
          'term': term,
          'media': 'podcast',
          'entity': 'podcast',
          'limit': '$limit',
        },
      ),
    );
    final results = _results(response);
    return results.map(PodcastShow.fromCatalogJson).toList(growable: false);
  }

  Future<PodcastShow?> lookupShow(String id) async {
    final showId = id.trim();
    if (showId.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be empty.');
    }

    final response = await _getJson(
      _baseUri.replace(
        path: '/lookup',
        queryParameters: {
          'id': showId,
          'entity': 'podcast',
        },
      ),
    );
    final results = _results(response);
    if (results.isEmpty) return null;
    return PodcastShow.fromCatalogJson(results.first);
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    try {
      final response = await _dio.getUri<dynamic>(
        uri,
        options: Options(
          responseType: ResponseType.json,
          followRedirects: true,
          maxRedirects: 5,
          headers: const {'Accept': 'application/json'},
        ),
      );
      if (response.statusCode != null &&
          (response.statusCode! < 200 || response.statusCode! >= 300)) {
        throw PodcastCatalogException(
          PodcastRequestFailure.httpStatus,
          'Podcast catalog request failed with HTTP status '
          '${response.statusCode}.',
        );
      }

      final data = response.data;
      if (data is Map<String, dynamic>) return data;
      if (data is Map) return data.cast<String, dynamic>();
      throw const PodcastCatalogException(
        PodcastRequestFailure.invalidResponse,
        'Podcast catalog returned a non-object JSON response.',
      );
    } on PodcastCatalogException {
      rethrow;
    } on DioException catch (error) {
      if (error.response?.statusCode case final statusCode?) {
        throw PodcastCatalogException(
          PodcastRequestFailure.httpStatus,
          'Podcast catalog request failed with HTTP status $statusCode.',
        );
      }
      throw PodcastCatalogException(
        PodcastRequestFailure.network,
        'Podcast catalog request failed: ${error.message ?? error.type.name}.',
      );
    } on FormatException catch (error) {
      throw PodcastCatalogException(
        PodcastRequestFailure.invalidResponse,
        'Podcast catalog returned invalid JSON: ${error.message}',
      );
    }
  }

  List<Map<String, dynamic>> _results(Map<String, dynamic> response) {
    final rawResults = response['results'];
    if (rawResults is! List) {
      throw const PodcastCatalogFormatException(
        'Podcast catalog response is missing its results list.',
      );
    }

    return rawResults.map((item) {
      if (item is Map<String, dynamic>) return item;
      if (item is Map) return item.cast<String, dynamic>();
      throw const PodcastCatalogFormatException(
        'Podcast catalog result is not a JSON object.',
      );
    }).toList(growable: false);
  }
}
