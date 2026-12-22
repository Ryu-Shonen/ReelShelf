import 'package:flutter/material.dart';

import '../models/collection_item.dart';
import '../models/series_progress.dart';
import '../models/tmdb_tv_show.dart';
import '../services/tmdb_service.dart';
import '../state/app_state.dart';
import '../widgets/movie_poster.dart';

class SeriesProgressView extends StatelessWidget {
  const SeriesProgressView({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final series = state.ownedSeries;

    if (series.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.playlist_play_rounded,
                size: 54,
              ),
              const SizedBox(height: 14),
              const Text(
                'Noch keine Serien',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Sobald du eine Serie zu deiner Sammlung hinzufügst, kannst du hier speichern, bei welcher Folge du weiterschauen möchtest.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color:
                      Colors.white.withValues(alpha: 0.52),
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final sorted = [...series]
      ..sort((a, b) {
        final pa = state.progressForTmdbId(a.tmdbId);
        final pb = state.progressForTmdbId(b.tmdbId);
        return (pb?.updatedAt ?? b.updatedAt)
            .compareTo(pa?.updatedAt ?? a.updatedAt);
      });

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 110),
      itemCount: sorted.length,
      separatorBuilder: (_, __) =>
          const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = sorted[index];
        final progress =
            state.progressForTmdbId(item.tmdbId);

        return _ProgressCard(
          item: item,
          progress: progress,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  SeriesProgressEditorScreen(item: item),
            ),
          ),
        );
      },
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.item,
    required this.progress,
    required this.onTap,
  });

  final CollectionItem item;
  final SeriesProgress? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = progress?.fraction;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 94,
                child: MoviePoster(
                  url: item.posterUrl,
                  borderRadius: 10,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      progress?.positionLabel ??
                          'Weiter mit S1 · E1',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFE7B95E),
                      ),
                    ),
                    const SizedBox(height: 9),
                    if (value != null)
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 6,
                        ),
                      ),
                    if (progress?.totalEpisodes != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${progress!.watchedEpisodes} von ${progress!.totalEpisodes} Folgen gesehen',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white
                              .withValues(alpha: 0.46),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class SeriesProgressEditorScreen extends StatefulWidget {
  const SeriesProgressEditorScreen({
    super.key,
    required this.item,
  });

  final CollectionItem item;

  @override
  State<SeriesProgressEditorScreen> createState() =>
      _SeriesProgressEditorScreenState();
}

class _SeriesProgressEditorScreenState
    extends State<SeriesProgressEditorScreen> {
  TmdbTvShow? _show;
  TmdbTvSeasonDetails? _seasonDetails;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  int _season = 1;
  int _episode = 1;
  bool _completed = false;
  bool _started = false;

  AppState get _state => AppStateScope.of(context);

  TmdbService get _service => TmdbService(
        token: _state.tmdbToken,
        language: _state.language,
        region: _state.region,
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final tmdbId = widget.item.tmdbId;
    if (tmdbId == null) {
      setState(() {
        _loading = false;
        _error = 'Für diese Serie fehlt die TMDB-ID.';
      });
      return;
    }

    try {
      final show = await _service.getTvDetails(tmdbId);
      final existing = _state.progressForTmdbId(tmdbId);

      final regular = show.regularSeasons;
      final firstSeason =
          regular.isEmpty ? 1 : regular.first.seasonNumber;

      _season = existing?.nextSeason ?? firstSeason;
      _episode = existing?.nextEpisode ?? 1;
      _completed = existing?.completed ?? false;

      TmdbTvSeasonDetails? details;
      if (!_completed) {
        details = await _service.getTvSeasonDetails(
          tmdbId,
          _season,
        );
        if (details.episodes.isNotEmpty) {
          final maxEpisode =
              details.episodes.last.episodeNumber;
          if (_episode > maxEpisode) {
            _episode = maxEpisode;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _show = show;
        _seasonDetails = details;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _changeSeason(int season) async {
    final tmdbId = widget.item.tmdbId;
    if (tmdbId == null) return;

    setState(() {
      _season = season;
      _episode = 1;
      _seasonDetails = null;
      _loading = true;
      _completed = false;
    });

    try {
      final details =
          await _service.getTvSeasonDetails(
        tmdbId,
        season,
      );

      if (!mounted) return;
      setState(() {
        _seasonDetails = details;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  int _watchedCountFor(
    int season,
    int episode,
  ) {
    final show = _show;
    if (show == null) return 0;

    var count = 0;
    for (final value in show.regularSeasons) {
      if (value.seasonNumber < season) {
        count += value.episodeCount;
      }
    }
    return count + (episode - 1).clamp(0, 9999).toInt();
  }

  Future<void> _savePosition({
    bool completed = false,
  }) async {
    final tmdbId = widget.item.tmdbId;
    if (tmdbId == null) return;

    final total = _show?.numberOfEpisodes ??
        widget.item.numberOfEpisodes;

    final progress = SeriesProgress(
      tmdbId: tmdbId,
      title: widget.item.title,
      posterPath: widget.item.posterPath,
      nextSeason: _season,
      nextEpisode: _episode,
      watchedEpisodes: completed
          ? (total ?? _watchedCountFor(
              _season,
              _episode,
            ))
          : _watchedCountFor(
              _season,
              _episode,
            ),
      totalEpisodes: total,
      completed: completed,
      updatedAt: DateTime.now(),
    );

    setState(() => _saving = true);
    try {
      await _state.saveSeriesProgress(progress);
      if (mounted) {
        setState(() => _completed = completed);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _episodeWatched() async {
    final show = _show;
    final details = _seasonDetails;
    if (show == null || details == null) return;

    final episodes = details.episodes;
    if (episodes.isEmpty) return;

    final lastEpisode = episodes.last.episodeNumber;
    if (_episode < lastEpisode) {
      setState(() => _episode += 1);
      await _savePosition();
      return;
    }

    final seasons = show.regularSeasons
        .map((value) => value.seasonNumber)
        .toList();
    final index = seasons.indexOf(_season);

    if (index >= 0 && index + 1 < seasons.length) {
      final nextSeason = seasons[index + 1];
      await _changeSeason(nextSeason);
      await _savePosition();
      return;
    }

    await _savePosition(completed: true);
  }

  @override
  Widget build(BuildContext context) {
    final show = _show;
    final fallbackSeasonCount =
        (widget.item.numberOfSeasons ?? 1)
            .clamp(1, 999)
            .toInt();
    final regularSeasons = show?.regularSeasons ??
        List.generate(
          fallbackSeasonCount,
          (index) => TmdbTvSeasonSummary(
            seasonNumber: index + 1,
            name: 'Staffel ${index + 1}',
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Serienfortschritt'),
      ),
      body: _loading && show == null
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : ListView(
              padding:
                  const EdgeInsets.fromLTRB(16, 12, 16, 36),
              children: [
                Text(
                  widget.item.title,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  _completed
                      ? 'Serie abgeschlossen'
                      : 'Wähle die Folge, mit der du als Nächstes weitermachen möchtest.',
                  style: TextStyle(
                    color:
                        Colors.white.withValues(alpha: 0.55),
                    height: 1.4,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: Colors.redAccent,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                if (!_completed) ...[
                  DropdownButtonFormField<int>(
                    key: ValueKey(
                      'season-$_season-${regularSeasons.length}',
                    ),
                    initialValue: regularSeasons.any(
                      (value) =>
                          value.seasonNumber == _season,
                    )
                        ? _season
                        : regularSeasons.first.seasonNumber,
                    decoration: const InputDecoration(
                      labelText: 'Staffel',
                      prefixIcon:
                          Icon(Icons.video_library_rounded),
                    ),
                    items: regularSeasons
                        .map(
                          (season) => DropdownMenuItem(
                            value: season.seasonNumber,
                            child: Text(
                              season.episodeCount > 0
                                  ? 'Staffel ${season.seasonNumber} · ${season.episodeCount} Folgen'
                                  : 'Staffel ${season.seasonNumber}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _loading
                        ? null
                        : (value) {
                            if (value != null) {
                              _changeSeason(value);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  if (_loading)
                    const LinearProgressIndicator()
                  else
                    DropdownButtonFormField<int>(
                      key: ValueKey(
                        'episode-$_season-$_episode',
                      ),
                      initialValue:
                          _seasonDetails?.episodes.any(
                                (episode) =>
                                    episode.episodeNumber ==
                                    _episode,
                              ) ==
                              true
                          ? _episode
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Nächste Folge',
                        prefixIcon:
                            Icon(Icons.play_arrow_rounded),
                      ),
                      items: (_seasonDetails?.episodes ??
                              const <TmdbTvEpisode>[])
                          .map(
                            (episode) => DropdownMenuItem(
                              value: episode.episodeNumber,
                              child: Text(
                                'E${episode.episodeNumber} · ${episode.name}',
                                overflow:
                                    TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _episode = value);
                        }
                      },
                    ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed:
                        _saving ? null : () => _savePosition(),
                    icon: const Icon(Icons.save_rounded),
                    label:
                        const Text('Position speichern'),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed:
                        _saving ? null : _episodeWatched,
                    icon:
                        const Icon(Icons.skip_next_rounded),
                    label: const Text(
                      'Diese Folge gesehen · weiter',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _savePosition(
                              completed: true,
                            ),
                    icon: const Icon(
                      Icons.task_alt_rounded,
                    ),
                    label:
                        const Text('Serie abgeschlossen'),
                  ),
                ] else ...[
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(22),
                      child: Row(
                        children: [
                          Icon(
                            Icons.task_alt_rounded,
                            size: 36,
                            color: Color(0xFF7AD9A5),
                          ),
                          SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'Diese Serie ist als abgeschlossen markiert.',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      setState(() {
                        _completed = false;
                        _season = regularSeasons.isEmpty
                            ? 1
                            : regularSeasons
                                .last.seasonNumber;
                        _episode = 1;
                      });
                      await _changeSeason(_season);
                    },
                    icon:
                        const Icon(Icons.replay_rounded),
                    label:
                        const Text('Fortschritt wieder öffnen'),
                  ),
                ],
              ],
            ),
    );
  }
}
