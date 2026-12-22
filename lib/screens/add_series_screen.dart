import 'dart:io';

import 'package:flutter/material.dart';

import '../models/tmdb_tv_show.dart';
import '../services/cover_scan_service.dart';
import '../services/tmdb_service.dart';
import '../state/app_state.dart';
import '../widgets/movie_poster.dart';
import 'edit_series_screen.dart';
import 'settings_screen.dart';

class AddSeriesScreen extends StatefulWidget {
  const AddSeriesScreen({
    super.key,
    this.autoScanCover = false,
  });

  final bool autoScanCover;

  @override
  State<AddSeriesScreen> createState() =>
      _AddSeriesScreenState();
}

class _AddSeriesScreenState extends State<AddSeriesScreen> {
  final _searchController = TextEditingController();
  final _coverScanner = CoverScanService();

  List<TmdbTvShow> _results = const [];
  bool _loading = false;
  bool _scanning = false;
  String? _error;
  String? _coverPath;
  String? _coverSummary;

  @override
  void initState() {
    super.initState();
    if (widget.autoScanCover) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scanCover();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  TmdbService _service(AppState state) => TmdbService(
        token: state.tmdbToken,
        language: state.language,
        region: state.region,
      );

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    final state = AppStateScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final values =
          await _service(state).searchTvShows(query);
      if (!mounted) return;
      setState(() => _results = values);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _scanCover() async {
    final state = AppStateScope.of(context);
    if (state.tmdbToken.trim().isEmpty) {
      setState(() {
        _error =
            'Bitte zuerst den TMDB Read Access Token einrichten.';
      });
      return;
    }

    setState(() {
      _scanning = true;
      _error = null;
      _results = const [];
    });

    try {
      final scan = await _coverScanner.scanCover();
      if (!mounted) return;

      if (scan == null) {
        setState(() => _scanning = false);
        return;
      }

      setState(() {
        _coverPath = scan.imagePath;
        _coverSummary = scan.summary;
      });

      final service = _service(state);
      final matches = <int, TmdbTvShow>{};

      for (final query in scan.searchQueries.take(4)) {
        try {
          final values = await service.searchTvShows(query);
          for (final show in values.take(8)) {
            matches.putIfAbsent(show.id, () => show);
          }
        } catch (_) {}
      }

      final values = matches.values.toList();
      values.sort(
        (a, b) =>
            _matchScore(b, scan.rawText).compareTo(
          _matchScore(a, scan.rawText),
        ),
      );

      if (!mounted) return;
      setState(() {
        _results = values.take(12).toList();
        _scanning = false;
        if (scan.searchQueries.isNotEmpty) {
          _searchController.text = scan.searchQueries.first;
        }
        if (_results.isEmpty) {
          _error =
              'Covertext erkannt, aber keine passende Serie bei TMDB gefunden.';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _error = 'Cover konnte nicht erkannt werden: $error';
      });
    }
  }

  double _matchScore(
    TmdbTvShow show,
    String rawText,
  ) {
    final haystack = _normalize(rawText);
    final title = _normalize(show.name);
    final original = _normalize(show.originalName ?? '');

    var score = 0.0;
    if (title.isNotEmpty && haystack.contains(title)) {
      score += 120;
    }
    if (original.isNotEmpty && haystack.contains(original)) {
      score += 80;
    }

    final tokens = title
        .split(' ')
        .where((part) => part.length >= 2)
        .toSet();
    if (tokens.isNotEmpty) {
      final matched =
          tokens.where(haystack.contains).length;
      score += matched / tokens.length * 70;
    }

    if (show.year != null &&
        haystack.contains('${show.year}')) {
      score += 15;
    }
    return score;
  }

  String _normalize(String value) => value
      .toLowerCase()
      .replaceAll('ä', 'a')
      .replaceAll('ö', 'o')
      .replaceAll('ü', 'u')
      .replaceAll('ß', 'ss')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Future<void> _select(TmdbTvShow result) async {
    final state = AppStateScope.of(context);
    setState(() => _loading = true);

    try {
      final details =
          await _service(state).getTvDetails(result.id);

      if (!mounted) return;

      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => EditSeriesScreen(
            item: details.toCollectionItem(),
            seasons: details.regularSeasons,
            isNew: true,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final configured = state.tmdbToken.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Serie hinzufügen'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              children: [
                FilledButton.tonalIcon(
                  onPressed: configured &&
                          !_loading &&
                          !_scanning
                      ? _scanCover
                      : null,
                  icon: _scanning
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(
                          Icons.photo_camera_rounded,
                        ),
                  label: Text(
                    _scanning
                        ? 'Cover wird erkannt …'
                        : 'Seriencover scannen',
                  ),
                ),
                if (_coverPath != null) ...[
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius:
                                BorderRadius.circular(8),
                            child: Image.file(
                              File(_coverPath!),
                              width: 48,
                              height: 70,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              _coverSummary ??
                                  'Cover analysiert',
                              maxLines: 3,
                              overflow:
                                  TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white
                                    .withValues(
                                  alpha: 0.62,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  enabled: configured &&
                      !_loading &&
                      !_scanning,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    hintText: configured
                        ? 'Serie suchen, z. B. Game of Thrones'
                        : 'TMDB-Token zuerst einrichten',
                    prefixIcon:
                        const Icon(Icons.tv_rounded),
                    suffixIcon: IconButton(
                      onPressed: configured &&
                              !_loading &&
                              !_scanning
                          ? _search
                          : null,
                      icon: const Icon(
                        Icons.search_rounded,
                      ),
                    ),
                  ),
                ),
                if (!configured) ...[
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const SettingsScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.key_rounded),
                    label:
                        const Text('TMDB einrichten'),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style:
                        const TextStyle(color: Colors.redAccent),
                  ),
                ],
              ],
            ),
          ),
          if (_loading)
            const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _results.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'Suche deine Serie bei TMDB. Danach registrierst du die konkrete physische Box, z. B. 4K UHD und die enthaltenen Staffeln.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white
                              .withValues(alpha: 0.5),
                          height: 1.45,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      28,
                    ),
                    itemCount: _results.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final show = _results[index];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _loading
                              ? null
                              : () => _select(show),
                          child: SizedBox(
                            height: 128,
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 86,
                                  height: 128,
                                  child: MoviePoster(
                                    url: show.posterUrl,
                                    borderRadius: 0,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        show.name,
                                        maxLines: 2,
                                        overflow:
                                            TextOverflow.ellipsis,
                                        style:
                                            const TextStyle(
                                          fontSize: 16,
                                          fontWeight:
                                              FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        [
                                          if (show.year != null)
                                            '${show.year}',
                                          if (show.voteAverage !=
                                              null)
                                            'TMDB ${show.voteAverage!.toStringAsFixed(1)}',
                                        ].join(' · '),
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(
                                            alpha: 0.52,
                                          ),
                                        ),
                                      ),
                                      if (show.overview
                                              ?.trim()
                                              .isNotEmpty ==
                                          true) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          show.overview!,
                                          maxLines: 2,
                                          overflow:
                                              TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            height: 1.3,
                                            color: Colors.white
                                                .withValues(
                                              alpha: 0.55,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
