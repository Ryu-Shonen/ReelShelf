import 'collection_item.dart';

class TmdbTvSeasonSummary {
  const TmdbTvSeasonSummary({
    required this.seasonNumber,
    required this.name,
    this.episodeCount = 0,
    this.airDate,
    this.posterPath,
  });

  final int seasonNumber;
  final String name;
  final int episodeCount;
  final String? airDate;
  final String? posterPath;

  factory TmdbTvSeasonSummary.fromJson(
    Map<String, dynamic> json,
  ) {
    return TmdbTvSeasonSummary(
      seasonNumber:
          (json['season_number'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? 'Staffel',
      episodeCount:
          (json['episode_count'] as num?)?.toInt() ?? 0,
      airDate: json['air_date']?.toString(),
      posterPath: json['poster_path']?.toString(),
    );
  }
}

class TmdbTvEpisode {
  const TmdbTvEpisode({
    required this.episodeNumber,
    required this.name,
    required this.seasonNumber,
    this.airDate,
    this.runtime,
    this.stillPath,
  });

  final int episodeNumber;
  final String name;
  final int seasonNumber;
  final String? airDate;
  final int? runtime;
  final String? stillPath;

  factory TmdbTvEpisode.fromJson(
    Map<String, dynamic> json,
  ) {
    return TmdbTvEpisode(
      episodeNumber:
          (json['episode_number'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? 'Folge',
      seasonNumber:
          (json['season_number'] as num?)?.toInt() ?? 0,
      airDate: json['air_date']?.toString(),
      runtime: (json['runtime'] as num?)?.toInt(),
      stillPath: json['still_path']?.toString(),
    );
  }
}

class TmdbTvSeasonDetails {
  const TmdbTvSeasonDetails({
    required this.seasonNumber,
    required this.name,
    this.episodes = const [],
  });

  final int seasonNumber;
  final String name;
  final List<TmdbTvEpisode> episodes;

  factory TmdbTvSeasonDetails.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawEpisodes = json['episodes'];
    return TmdbTvSeasonDetails(
      seasonNumber:
          (json['season_number'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? 'Staffel',
      episodes: rawEpisodes is List
          ? rawEpisodes
              .whereType<Map>()
              .map(
                (entry) => TmdbTvEpisode.fromJson(
                  entry.cast<String, dynamic>(),
                ),
              )
              .where((episode) => episode.episodeNumber > 0)
              .toList()
          : const [],
    );
  }
}

class TmdbTvShow {
  const TmdbTvShow({
    required this.id,
    required this.name,
    this.originalName,
    this.firstAirDate,
    this.posterPath,
    this.backdropPath,
    this.overview,
    this.episodeRuntime,
    this.genres = const [],
    this.voteAverage,
    this.originalLanguage,
    this.numberOfSeasons,
    this.numberOfEpisodes,
    this.status,
    this.seasons = const [],
  });

  final int id;
  final String name;
  final String? originalName;
  final String? firstAirDate;
  final String? posterPath;
  final String? backdropPath;
  final String? overview;
  final int? episodeRuntime;
  final List<String> genres;
  final double? voteAverage;
  final String? originalLanguage;
  final int? numberOfSeasons;
  final int? numberOfEpisodes;
  final String? status;
  final List<TmdbTvSeasonSummary> seasons;

  int? get year {
    if (firstAirDate == null || firstAirDate!.length < 4) {
      return null;
    }
    return int.tryParse(firstAirDate!.substring(0, 4));
  }

  List<TmdbTvSeasonSummary> get regularSeasons {
    final values = seasons
        .where((season) => season.seasonNumber > 0)
        .toList();
    values.sort(
      (a, b) => a.seasonNumber.compareTo(b.seasonNumber),
    );
    return values;
  }

  String? get posterUrl =>
      posterPath == null || posterPath!.isEmpty
          ? null
          : 'https://image.tmdb.org/t/p/w342$posterPath';

  factory TmdbTvShow.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawGenres = json['genres'];
    final genres = rawGenres is List
        ? rawGenres
            .whereType<Map>()
            .map((entry) => entry['name']?.toString() ?? '')
            .where((name) => name.isNotEmpty)
            .toList()
        : <String>[];

    final runtimes = json['episode_run_time'];
    final runtime = runtimes is List && runtimes.isNotEmpty
        ? (runtimes.first as num?)?.toInt()
        : null;

    final rawSeasons = json['seasons'];

    return TmdbTvShow(
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? 'Unbekannte Serie').toString(),
      originalName: json['original_name']?.toString(),
      firstAirDate: json['first_air_date']?.toString(),
      posterPath: json['poster_path']?.toString(),
      backdropPath: json['backdrop_path']?.toString(),
      overview: json['overview']?.toString(),
      episodeRuntime: runtime,
      genres: genres,
      voteAverage:
          (json['vote_average'] as num?)?.toDouble(),
      originalLanguage:
          json['original_language']?.toString(),
      numberOfSeasons:
          (json['number_of_seasons'] as num?)?.toInt(),
      numberOfEpisodes:
          (json['number_of_episodes'] as num?)?.toInt(),
      status: json['status']?.toString(),
      seasons: rawSeasons is List
          ? rawSeasons
              .whereType<Map>()
              .map(
                (entry) => TmdbTvSeasonSummary.fromJson(
                  entry.cast<String, dynamic>(),
                ),
              )
              .toList()
          : const [],
    );
  }

  CollectionItem toCollectionItem() {
    final now = DateTime.now();
    return CollectionItem(
      tmdbId: id,
      title: name,
      originalTitle: originalName,
      year: year,
      releaseDate: firstAirDate,
      posterPath: posterPath,
      backdropPath: backdropPath,
      overview: overview,
      runtime: episodeRuntime,
      genres: genres.join(', '),
      voteAverage: voteAverage,
      originalLanguage: originalLanguage,
      contentType: 'series',
      numberOfSeasons: numberOfSeasons,
      numberOfEpisodes: numberOfEpisodes,
      seriesStatus: status ?? '',
      mediaFormat: 'Blu-ray',
      createdAt: now,
      updatedAt: now,
    );
  }
}
