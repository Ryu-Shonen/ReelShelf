import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../models/collection_item.dart';
import '../models/imdb_rating.dart';
import '../models/tmdb_movie.dart';
import '../models/physical_release.dart';
import '../models/release_component.dart';
import '../models/series_progress.dart';
import '../services/database_service.dart';
import '../services/imdb_ratings_service.dart';
import '../services/settings_service.dart';
import '../services/tmdb_service.dart';

class AppState extends ChangeNotifier {
  AppState({
    DatabaseService? databaseService,
    SettingsService? settingsService,
    ImdbRatingsService? imdbRatingsService,
  })  : _database = databaseService ?? DatabaseService(),
        _settings = settingsService ?? SettingsService(),
        _imdbRatingsService =
            imdbRatingsService ?? ImdbRatingsService();

  final DatabaseService _database;
  final SettingsService _settings;
  final ImdbRatingsService _imdbRatingsService;

  List<CollectionItem> _items = const [];
  List<PhysicalRelease> _physicalReleases = const [];
  Map<int, List<ReleaseComponent>> _componentsByRelease = const {};
  Map<int, ImdbRating> _imdbRatingsByTmdbId = const {};
  Map<int, SeriesProgress> _seriesProgressByTmdbId = const {};
  bool _imdbBusy = false;
  String? _imdbMessage;
  String _tmdbToken = '';
  String _language = 'de-DE';
  String _region = 'DE';
  bool _initialized = false;
  bool _busy = false;

  List<CollectionItem> get items => List.unmodifiable(_items);
  List<PhysicalRelease> get physicalReleases =>
      List.unmodifiable(_physicalReleases);
  int get physicalReleaseCount => _physicalReleases.length;
  String get tmdbToken => _tmdbToken;
  String get language => _language;
  String get region => _region;
  bool get initialized => _initialized;
  bool get busy => _busy;
  bool get imdbBusy => _imdbBusy;
  String? get imdbMessage => _imdbMessage;
  int get imdbRatingCount => _imdbRatingsByTmdbId.values
      .where((entry) => entry.hasRating)
      .length;

  List<CollectionItem> get ownedItems =>
      _items.where((item) => !item.wishlist).toList(growable: false);

  List<CollectionItem> get wishlistItems =>
      _items.where((item) => item.wishlist).toList(growable: false);

  List<CollectionItem> get ownedSeries => _items
      .where((item) => !item.wishlist && item.isSeries)
      .toList(growable: false);

  SeriesProgress? progressForTmdbId(int? tmdbId) {
    if (tmdbId == null) return null;
    return _seriesProgressByTmdbId[tmdbId];
  }

  Future<void> initialize() async {
    _busy = true;
    notifyListeners();

    _tmdbToken = await _settings.getTmdbToken();
    _language = await _settings.getLanguage();
    _region = await _settings.getRegion();
    await _reloadLocalData();

    _busy = false;
    _initialized = true;
    notifyListeners();

    if (_tmdbToken.trim().isNotEmpty) {
      unawaited(refreshImdbForCollection());
    }
  }

  Future<void> _reloadLocalData() async {
    _items = await _database.getAll();
    _physicalReleases = await _database.getPhysicalReleases();

    final allComponents =
        await _database.getAllReleaseComponents();
    final grouped = <int, List<ReleaseComponent>>{};

    for (final component in allComponents) {
      grouped
          .putIfAbsent(component.releaseId, () => [])
          .add(component);
    }

    _componentsByRelease = grouped;
    _imdbRatingsByTmdbId =
        await _database.getAllImdbRatings();
    _seriesProgressByTmdbId =
        await _database.getAllSeriesProgress();
  }

  Future<void> refresh() async {
    await _reloadLocalData();
    notifyListeners();
  }

  ImdbRating? imdbRatingForTmdbId(int? tmdbId) {
    if (tmdbId == null) return null;
    return _imdbRatingsByTmdbId[tmdbId];
  }

  Future<List<TmdbMovie>> enrichMoviesWithImdbRatings(
    List<TmdbMovie> movies, {
    bool forceDatasetRefresh = false,
  }) async {
    if (movies.isEmpty) return const [];

    final service = TmdbService(
      token: _tmdbToken,
      language: _language,
      region: _region,
    );

    final enriched = await _imdbRatingsService.enrichMovies(
      movies: movies,
      tmdbService: service,
      database: _database,
      forceDatasetRefresh: forceDatasetRefresh,
    );

    final refreshed =
        await _database.getImdbRatingsForTmdbIds(
      movies.map((movie) => movie.id),
    );

    _imdbRatingsByTmdbId = {
      ..._imdbRatingsByTmdbId,
      ...refreshed,
    };
    notifyListeners();

    return enriched;
  }

  Future<void> refreshImdbForCollection({
    bool forceDatasetRefresh = false,
  }) async {
    if (_imdbBusy || _tmdbToken.trim().isEmpty) return;

    final targets = <int, TmdbMovie>{};

    for (final item in _items) {
      if (item.isSeries) continue;
      final tmdbId = item.tmdbId;
      if (tmdbId == null) continue;

      targets[tmdbId] = TmdbMovie(
        id: tmdbId,
        title: item.title,
      );
    }

    for (final components in _componentsByRelease.values) {
      for (final component in components) {
        final tmdbId = component.tmdbId;
        if (tmdbId == null) continue;

        targets.putIfAbsent(
          tmdbId,
          () => TmdbMovie(
            id: tmdbId,
            title: component.title,
          ),
        );
      }
    }

    if (targets.isEmpty) return;

    _imdbBusy = true;
    _imdbMessage = forceDatasetRefresh
        ? 'IMDb-Bewertungen werden aktualisiert …'
        : 'IMDb-Bewertungen werden geladen …';
    notifyListeners();

    try {
      await enrichMoviesWithImdbRatings(
        targets.values.toList(),
        forceDatasetRefresh: forceDatasetRefresh,
      );

      _imdbMessage =
          'IMDb-Bewertungen sind aktuell.';
    } catch (error) {
      _imdbMessage =
          'IMDb-Bewertungen konnten nicht aktualisiert werden: $error';
    } finally {
      _imdbBusy = false;
      notifyListeners();
    }
  }

  PhysicalRelease? findReleaseByEan(String barcode) {
    final normalized = PhysicalRelease.normalizeBarcode(barcode);
    if (normalized.isEmpty) return null;

    for (final release in _physicalReleases) {
      if (!release.hasScannableEan) continue;
      if (PhysicalRelease.normalizeBarcode(release.ean) == normalized) {
        return release;
      }
    }
    return null;
  }

  List<ReleaseComponent> componentsForRelease(int releaseId) {
    return List.unmodifiable(
      _componentsByRelease[releaseId] ?? const [],
    );
  }

  Future<CollectionItem> _attachRememberedRelease(
    CollectionItem item,
  ) async {
    final normalized = PhysicalRelease.normalizeBarcode(item.ean);
    final isBoxSet =
        item.mediaFormat == 'Boxset' || item.isSeries;

    if (normalized.isEmpty && !isBoxSet && item.releaseId == null) {
      return item;
    }

    String storageEan = normalized;

    if (storageEan.isEmpty && isBoxSet) {
      if (item.releaseId != null) {
        final existing = _physicalReleases.where(
          (release) => release.id == item.releaseId,
        );
        if (existing.isNotEmpty) {
          storageEan = existing.first.ean;
        }
      }

      if (storageEan.isEmpty) {
        storageEan =
            'LOCALBOX-${DateTime.now().microsecondsSinceEpoch}';
      }
    } else if (storageEan.isEmpty && item.releaseId != null) {
      final existing = _physicalReleases.where(
        (release) => release.id == item.releaseId,
      );
      if (existing.isNotEmpty) {
        storageEan = existing.first.ean;
      }
    }

    final release = await _database.savePhysicalRelease(
      PhysicalRelease.fromCollectionItem(
        item.copyWith(ean: normalized),
        region: _region,
        storageEan: storageEan,
      ),
    );

    return item.copyWith(
      releaseId: release.id,
      ean: normalized,
    );
  }

  Future<void> _ensureSeriesProgress(
    CollectionItem item,
  ) async {
    if (!item.isSeries || item.tmdbId == null) return;

    final tmdbId = item.tmdbId!;
    final existing = _seriesProgressByTmdbId[tmdbId];

    final progress = existing ??
        SeriesProgress(
          tmdbId: tmdbId,
          title: item.title,
          posterPath: item.posterPath,
          totalEpisodes: item.numberOfEpisodes,
          updatedAt: DateTime.now(),
        );

    await _database.upsertSeriesProgress(
      progress.copyWith(
        title: item.title,
        posterPath: item.posterPath,
        totalEpisodes: item.numberOfEpisodes,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<CollectionItem> addItem(CollectionItem item) async {
    final now = DateTime.now();
    final prepared = await _attachRememberedRelease(
      item.copyWith(createdAt: now, updatedAt: now),
    );
    final saved = await _database.insert(prepared);
    await _ensureSeriesProgress(saved);
    await refresh();
    return saved;
  }

  Future<CollectionItem> updateItem(CollectionItem item) async {
    final prepared = await _attachRememberedRelease(
      item.copyWith(updatedAt: DateTime.now()),
    );
    await _database.update(prepared);
    await _ensureSeriesProgress(prepared);
    await refresh();

    for (final current in _items) {
      if (current.id == prepared.id) return current;
    }
    return prepared;
  }

  Future<void> replaceReleaseComponents(
    int releaseId,
    List<ReleaseComponent> components,
  ) async {
    await _database.replaceReleaseComponents(
      releaseId,
      components,
    );
    await refresh();
  }

  Future<CollectionItem> moveWishlistItemToCollection(
    CollectionItem item,
  ) async {
    if (!item.wishlist) return item;
    return updateItem(item.asOwnedFromWishlist());
  }

  Future<void> deleteItem(CollectionItem item) async {
    if (item.id == null) return;
    await _database.delete(item.id!);
    if (item.isSeries && item.tmdbId != null) {
      await _database.deleteSeriesProgress(item.tmdbId!);
    }
    await refresh();
  }

  Future<void> saveSeriesProgress(
    SeriesProgress progress,
  ) async {
    await _database.upsertSeriesProgress(
      progress.copyWith(updatedAt: DateTime.now()),
    );
    await refresh();
  }

  Future<void> saveTmdbSettings({
    required String token,
    required String language,
    required String region,
  }) async {
    _tmdbToken = token.trim();
    _language =
        language.trim().isEmpty ? 'de-DE' : language.trim();
    _region = region.trim().isEmpty
        ? 'DE'
        : region.trim().toUpperCase();

    await _settings.setTmdbToken(_tmdbToken);
    await _settings.setLanguage(_language);
    await _settings.setRegion(_region);
    notifyListeners();
  }

  String createBackupJson() {
    final components = _componentsByRelease.values
        .expand((entries) => entries)
        .map((component) => component.toDbMap())
        .toList();

    return const JsonEncoder.withIndent('  ').convert({
      'app': 'Unstreamed',
      'version': 4,
      'exportedAt': DateTime.now().toIso8601String(),
      'items': _items.map((item) => item.toJson()).toList(),
      'physicalReleases':
          _physicalReleases.map((release) => release.toJson()).toList(),
      'releaseComponents': components,
      'seriesProgress': _seriesProgressByTmdbId.values
          .map((progress) => progress.toJson())
          .toList(),
    });
  }

  Future<int> restoreBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    final List<dynamic> rawItems;
    final List<dynamic> rawReleases;
    final List<dynamic> rawComponents;
    final List<dynamic> rawSeriesProgress;

    if (decoded is Map<String, dynamic> && decoded['items'] is List) {
      rawItems = decoded['items'] as List<dynamic>;
      rawReleases = decoded['physicalReleases'] is List
          ? decoded['physicalReleases'] as List<dynamic>
          : const [];
      rawComponents = decoded['releaseComponents'] is List
          ? decoded['releaseComponents'] as List<dynamic>
          : const [];
      rawSeriesProgress = decoded['seriesProgress'] is List
          ? decoded['seriesProgress'] as List<dynamic>
          : const [];
    } else if (decoded is List) {
      rawItems = decoded;
      rawReleases = const [];
      rawComponents = const [];
      rawSeriesProgress = const [];
    } else {
      throw const FormatException(
        'Das Backup enthält keine Filmliste.',
      );
    }

    final parsedItems = rawItems
        .whereType<Map>()
        .map((entry) {
          final normalized = <String, dynamic>{};
          for (final mapEntry in entry.entries) {
            normalized[mapEntry.key.toString()] = mapEntry.value;
          }
          return CollectionItem.fromJson(normalized).withoutId();
        })
        .toList();

    final parsedReleases = rawReleases
        .whereType<Map>()
        .map((entry) {
          final normalized = <String, dynamic>{};
          for (final mapEntry in entry.entries) {
            normalized[mapEntry.key.toString()] = mapEntry.value;
          }
          return PhysicalRelease.fromJson(normalized);
        })
        .where((release) => release.ean.trim().isNotEmpty)
        .toList();

    await _database.clear();
    await _database.clearPhysicalReleases();
    await _database.clearSeriesProgress();

    final oldToNewReleaseId = <int, int>{};

    for (final release in parsedReleases) {
      final saved = await _database.savePhysicalRelease(
        release.copyWith(id: null),
      );
      if (release.id != null && saved.id != null) {
        oldToNewReleaseId[release.id!] = saved.id!;
      }
    }

    if (rawComponents.isNotEmpty) {
      final grouped = <int, List<ReleaseComponent>>{};

      for (final entry in rawComponents.whereType<Map>()) {
        final normalized = <String, Object?>{};
        for (final mapEntry in entry.entries) {
          normalized[mapEntry.key.toString()] = mapEntry.value;
        }

        final oldReleaseId =
            (normalized['release_id'] as num?)?.toInt();
        if (oldReleaseId == null) continue;

        final newReleaseId =
            oldToNewReleaseId[oldReleaseId];
        if (newReleaseId == null) continue;

        final component =
            ReleaseComponent.fromDbMap(normalized).copyWith(
          id: null,
          releaseId: newReleaseId,
        );

        grouped
            .putIfAbsent(newReleaseId, () => [])
            .add(component);
      }

      for (final entry in grouped.entries) {
        await _database.replaceReleaseComponents(
          entry.key,
          entry.value,
        );
      }
    }

    for (final item in parsedItems) {
      final rememberedReleaseId = item.releaseId == null
          ? null
          : oldToNewReleaseId[item.releaseId!];

      final restored = item.copyWith(
        releaseId: rememberedReleaseId,
      );

      final prepared = rememberedReleaseId != null
          ? restored
          : await _attachRememberedRelease(restored);

      await _database.insert(prepared);
    }

    for (final entry in rawSeriesProgress.whereType<Map>()) {
      final normalized = <String, dynamic>{};
      for (final mapEntry in entry.entries) {
        normalized[mapEntry.key.toString()] = mapEntry.value;
      }

      try {
        await _database.upsertSeriesProgress(
          SeriesProgress.fromJson(normalized),
        );
      } catch (_) {
        // Older or malformed progress entries must not block a backup restore.
      }
    }

    await refresh();
    return parsedItems.length;
  }

  Future<void> clearCollection() async {
    await _database.clear();
    await _database.clearSeriesProgress();
    await refresh();
  }

  Future<void> clearLocalReleaseCache() async {
    await _database.clearPhysicalReleases();
    await refresh();
  }

  Future<void> seedDemoData() async {
    if (_items.isNotEmpty) return;

    final now = DateTime.now();
    final demos = [
      CollectionItem(
        title: 'Chihiros Reise ins Zauberland',
        originalTitle: '千と千尋の神隠し',
        year: 2001,
        runtime: 125,
        genres: 'Animation, Familie, Fantasy',
        mediaFormat: 'Blu-ray',
        edition: 'Studio Ghibli White Edition',
        condition: 'Sehr gut',
        favorite: true,
        createdAt: now,
        updatedAt: now,
      ),
      CollectionItem(
        title: 'Der Herr der Ringe: Die Gefährten',
        year: 2001,
        runtime: 179,
        genres: 'Abenteuer, Fantasy',
        mediaFormat: '4K UHD',
        edition: 'Extended Edition',
        condition: 'Wie neu',
        location: 'Wohnzimmer · Regal 1',
        createdAt: now,
        updatedAt: now,
      ),
      CollectionItem(
        title: 'Blade Runner 2049',
        year: 2017,
        runtime: 164,
        genres: 'Science Fiction, Drama',
        mediaFormat: 'Steelbook',
        edition: '4K Steelbook',
        condition: 'Sehr gut',
        purchasePrice: 24.99,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    for (final item in demos) {
      final prepared = await _attachRememberedRelease(item);
      await _database.insert(prepared);
    }
    await refresh();
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'AppStateScope not found in widget tree.');
    return scope!.notifier!;
  }
}
