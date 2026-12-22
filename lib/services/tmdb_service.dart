import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/tmdb_movie.dart';
import '../models/tmdb_tv_show.dart';

class TmdbException implements Exception {
  const TmdbException(this.message);
  final String message;

  @override
  String toString() => message;
}

class TmdbService {
  const TmdbService({
    required this.token,
    this.language = 'de-DE',
    this.region = 'DE',
  });

  final String token;
  final String language;
  final String region;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $token',
        'accept': 'application/json',
      };

  void _ensureConfigured() {
    if (token.trim().isEmpty) {
      throw const TmdbException(
        'Bitte zuerst in den Einstellungen einen TMDB Read Access Token hinterlegen.',
      );
    }
  }

  Future<List<TmdbMovie>> searchMovies(String query) async {
    _ensureConfigured();
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.https(
      'api.themoviedb.org',
      '/3/search/movie',
      {
        'query': trimmed,
        'include_adult': 'false',
        'language': language,
        'region': region,
        'page': '1',
      },
    );

    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw TmdbException(
        'TMDB-Suche fehlgeschlagen (${response.statusCode}). Prüfe deinen Token.',
      );
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return (body['results'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TmdbMovie.fromJson)
        .toList();
  }

  Future<List<TmdbTvShow>> searchTvShows(
    String query,
  ) async {
    _ensureConfigured();
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.https(
      'api.themoviedb.org',
      '/3/search/tv',
      {
        'query': trimmed,
        'include_adult': 'false',
        'language': language,
        'page': '1',
      },
    );

    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw TmdbException(
        'TMDB-Seriensuche fehlgeschlagen (${response.statusCode}).',
      );
    }

    final body =
        jsonDecode(response.body) as Map<String, dynamic>;
    return (body['results'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TmdbTvShow.fromJson)
        .toList();
  }

  Future<TmdbTvShow> getTvDetails(int id) async {
    _ensureConfigured();
    final uri = Uri.https(
      'api.themoviedb.org',
      '/3/tv/$id',
      {
        'language': language,
      },
    );

    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw TmdbException(
        'Seriendetails konnten nicht geladen werden (${response.statusCode}).',
      );
    }

    return TmdbTvShow.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<TmdbTvSeasonDetails> getTvSeasonDetails(
    int seriesId,
    int seasonNumber,
  ) async {
    _ensureConfigured();

    final uri = Uri.https(
      'api.themoviedb.org',
      '/3/tv/$seriesId/season/$seasonNumber',
      {
        'language': language,
      },
    );

    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw TmdbException(
        'Staffeldetails konnten nicht geladen werden (${response.statusCode}).',
      );
    }

    return TmdbTvSeasonDetails.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<TmdbMovie> getMovieDetails(int id) async {
    _ensureConfigured();
    final uri = Uri.https(
      'api.themoviedb.org',
      '/3/movie/$id',
      {
        'language': language,
        'append_to_response': 'external_ids',
      },
    );

    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw TmdbException(
        'Filmdetails konnten nicht geladen werden (${response.statusCode}).',
      );
    }

    return TmdbMovie.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<String?> getMovieImdbId(int id) async {
    _ensureConfigured();
    final uri = Uri.https(
      'api.themoviedb.org',
      '/3/movie/$id/external_ids',
    );

    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw TmdbException(
        'Externe Film-IDs konnten nicht geladen werden (${response.statusCode}).',
      );
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final value = body['imdb_id']?.toString().trim() ?? '';
    return value.isEmpty ? null : value;
  }
}
