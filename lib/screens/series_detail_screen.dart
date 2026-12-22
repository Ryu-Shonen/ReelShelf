import 'package:flutter/material.dart';

import '../models/collection_item.dart';
import '../models/tmdb_tv_show.dart';
import '../services/tmdb_service.dart';
import '../state/app_state.dart';
import '../widgets/movie_poster.dart';
import 'edit_series_screen.dart';
import 'series_progress_screen.dart';

class SeriesDetailScreen extends StatelessWidget {
  const SeriesDetailScreen({
    super.key,
    required this.itemId,
  });

  final int itemId;

  CollectionItem? _findItem(AppState state) {
    for (final item in state.items) {
      if (item.id == itemId) return item;
    }
    return null;
  }

  Future<void> _edit(
    BuildContext context,
    CollectionItem item,
  ) async {
    final state = AppStateScope.of(context);
    List<TmdbTvSeasonSummary> seasons = List.generate(
      item.numberOfSeasons ?? 0,
      (index) => TmdbTvSeasonSummary(
        seasonNumber: index + 1,
        name: 'Staffel ${index + 1}',
      ),
    );

    if (item.tmdbId != null &&
        state.tmdbToken.trim().isNotEmpty) {
      try {
        final details = await TmdbService(
          token: state.tmdbToken,
          language: state.language,
          region: state.region,
        ).getTvDetails(item.tmdbId!);
        seasons = details.regularSeasons;
      } catch (_) {}
    }

    if (!context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditSeriesScreen(
          item: item,
          seasons: seasons,
          isNew: false,
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    CollectionItem item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Serie entfernen?'),
        content: Text(
          '„${item.title}“ und der gespeicherte Serienfortschritt werden aus Unstreamed gelöscht.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await AppStateScope.of(context).deleteItem(item);

    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final item = _findItem(state);

    if (item == null) {
      return const Scaffold(
        body: Center(
          child: Text('Diese Serie existiert nicht mehr.'),
        ),
      );
    }

    final progress =
        state.progressForTmdbId(item.tmdbId);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            actions: [
              IconButton(
                tooltip: item.favorite
                    ? 'Favorit entfernen'
                    : 'Als Favorit markieren',
                onPressed: () => state.updateItem(
                  item.copyWith(
                    favorite: !item.favorite,
                  ),
                ),
                icon: Icon(
                  item.favorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _edit(context, item);
                  } else if (value == 'delete') {
                    _delete(context, item);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined),
                        SizedBox(width: 10),
                        Text('Bearbeiten'),
                      ],
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded),
                        SizedBox(width: 10),
                        Text('Löschen'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  MoviePoster(
                    url: item.backdropUrl ?? item.posterUrl,
                    borderRadius: 0,
                    fit: BoxFit.cover,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.2),
                          Colors.black.withValues(alpha: 0.92),
                        ],
                      ),
                    ),
                  ),
                  Align(
                    alignment:
                        const Alignment(0, 0.35),
                    child: SizedBox(
                      width: 118,
                      height: 176,
                      child: MoviePoster(
                        url: item.posterUrl,
                        borderRadius: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding:
                  const EdgeInsets.fromLTRB(18, 22, 18, 44),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Pill(
                        text: 'Serie',
                        icon: Icons.tv_rounded,
                      ),
                      _Pill(
                        text: item.mediaFormat,
                        icon: Icons.album_rounded,
                      ),
                      if (item.numberOfSeasons != null)
                        _Pill(
                          text:
                              '${item.numberOfSeasons} Staffeln',
                          icon:
                              Icons.video_library_rounded,
                        ),
                      if (item.numberOfEpisodes != null)
                        _Pill(
                          text:
                              '${item.numberOfEpisodes} Folgen',
                          icon:
                              Icons.playlist_play_rounded,
                        ),
                      if (item.voteAverage != null)
                        _Pill(
                          text:
                              'TMDB ${item.voteAverage!.toStringAsFixed(1)}',
                          icon:
                              Icons.star_outline_rounded,
                        ),
                      if (item.userRating != null)
                        _Pill(
                          text:
                              'Meine ${item.userRating!.toStringAsFixed(1)}',
                          icon: Icons.person_rounded,
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Meine physische Box',
                            style: TextStyle(
                              fontWeight:
                                  FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _Row(
                            label: 'Format',
                            value: item.mediaFormat,
                          ),
                          if (item.edition.isNotEmpty)
                            _Row(
                              label: 'Ausgabe',
                              value: item.edition,
                            ),
                          if (item.ownedSeasonsLabel
                              .isNotEmpty)
                            _Row(
                              label: 'Enthält',
                              value:
                                  item.ownedSeasonsLabel,
                            ),
                          if (item.ean.isNotEmpty)
                            _Row(
                              label: 'EAN',
                              value: item.ean,
                            ),
                          if (item.location.isNotEmpty)
                            _Row(
                              label: 'Standort',
                              value: item.location,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: item.tmdbId == null
                        ? null
                        : () =>
                            Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                SeriesProgressEditorScreen(
                              item: item,
                            ),
                          ),
                        ),
                    icon: Icon(
                      progress?.completed == true
                          ? Icons.task_alt_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      progress?.positionLabel ??
                          'Fortschritt setzen · S1 E1',
                    ),
                  ),
                  if (item.overview
                          ?.trim()
                          .isNotEmpty ==
                      true) ...[
                    const SizedBox(height: 26),
                    Text(
                      'Inhalt',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      item.overview!,
                      style: TextStyle(
                        color: Colors.white
                            .withValues(alpha: 0.72),
                        height: 1.55,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.icon,
  });

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15),
          const SizedBox(width: 6),
          Text(
            text,
            style:
                const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(
                color:
                    Colors.white.withValues(alpha: 0.48),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
