class SeriesProgress {
  const SeriesProgress({
    required this.tmdbId,
    required this.title,
    this.posterPath,
    this.nextSeason = 1,
    this.nextEpisode = 1,
    this.watchedEpisodes = 0,
    this.totalEpisodes,
    this.completed = false,
    required this.updatedAt,
  });

  final int tmdbId;
  final String title;
  final String? posterPath;
  final int nextSeason;
  final int nextEpisode;
  final int watchedEpisodes;
  final int? totalEpisodes;
  final bool completed;
  final DateTime updatedAt;

  double? get fraction {
    final total = totalEpisodes;
    if (total == null || total <= 0) return null;
    if (completed) return 1;
    return (watchedEpisodes / total).clamp(0.0, 1.0).toDouble();
  }

  String get positionLabel => completed
      ? 'Abgeschlossen'
      : 'Weiter mit S$nextSeason · E$nextEpisode';

  SeriesProgress copyWith({
    String? title,
    String? posterPath,
    int? nextSeason,
    int? nextEpisode,
    int? watchedEpisodes,
    int? totalEpisodes,
    bool? completed,
    DateTime? updatedAt,
  }) {
    return SeriesProgress(
      tmdbId: tmdbId,
      title: title ?? this.title,
      posterPath: posterPath ?? this.posterPath,
      nextSeason: nextSeason ?? this.nextSeason,
      nextEpisode: nextEpisode ?? this.nextEpisode,
      watchedEpisodes:
          watchedEpisodes ?? this.watchedEpisodes,
      totalEpisodes: totalEpisodes ?? this.totalEpisodes,
      completed: completed ?? this.completed,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toDbMap() {
    return {
      'tmdb_id': tmdbId,
      'title': title,
      'poster_path': posterPath,
      'next_season': nextSeason,
      'next_episode': nextEpisode,
      'watched_episodes': watchedEpisodes,
      'total_episodes': totalEpisodes,
      'completed': completed ? 1 : 0,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory SeriesProgress.fromDbMap(
    Map<String, Object?> map,
  ) {
    return SeriesProgress(
      tmdbId: (map['tmdb_id'] as num).toInt(),
      title: (map['title'] as String?) ?? '',
      posterPath: map['poster_path'] as String?,
      nextSeason:
          (map['next_season'] as num?)?.toInt() ?? 1,
      nextEpisode:
          (map['next_episode'] as num?)?.toInt() ?? 1,
      watchedEpisodes:
          (map['watched_episodes'] as num?)?.toInt() ?? 0,
      totalEpisodes:
          (map['total_episodes'] as num?)?.toInt(),
      completed: (map['completed'] as int? ?? 0) == 1,
      updatedAt: DateTime.tryParse(
            map['updated_at'] as String? ?? '',
          ) ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toJson() => toDbMap();

  factory SeriesProgress.fromJson(
    Map<String, dynamic> map,
  ) {
    final normalized = <String, Object?>{};
    for (final entry in map.entries) {
      normalized[entry.key] = entry.value;
    }
    return SeriesProgress.fromDbMap(normalized);
  }
}
