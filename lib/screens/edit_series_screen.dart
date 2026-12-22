import 'package:flutter/material.dart';

import '../models/collection_item.dart';
import '../models/tmdb_tv_show.dart';
import '../state/app_state.dart';

class EditSeriesScreen extends StatefulWidget {
  const EditSeriesScreen({
    super.key,
    required this.item,
    required this.seasons,
    required this.isNew,
  });

  final CollectionItem item;
  final List<TmdbTvSeasonSummary> seasons;
  final bool isNew;

  @override
  State<EditSeriesScreen> createState() =>
      _EditSeriesScreenState();
}

class _EditSeriesScreenState extends State<EditSeriesScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _edition;
  late final TextEditingController _ean;
  late final TextEditingController _location;
  late final TextEditingController _notes;
  late final TextEditingController _purchasePrice;

  late String _format;
  late String _condition;
  late bool _favorite;
  double? _userRating;
  late Set<int> _selectedSeasons;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _edition =
        TextEditingController(text: widget.item.edition);
    _ean = TextEditingController(text: widget.item.ean);
    _location =
        TextEditingController(text: widget.item.location);
    _notes =
        TextEditingController(text: widget.item.notes);
    _purchasePrice = TextEditingController(
      text: widget.item.purchasePrice == null
          ? ''
          : widget.item.purchasePrice!
              .toStringAsFixed(2)
              .replaceAll('.', ','),
    );

    _format = widget.item.mediaFormat;
    _condition = widget.item.condition;
    _favorite = widget.item.favorite;
    _userRating = widget.item.userRating;
    _selectedSeasons =
        widget.item.ownedSeasonNumbers.toSet();

    if (widget.seasons.length == 1 &&
        _selectedSeasons.isEmpty) {
      _selectedSeasons = {
        widget.seasons.first.seasonNumber,
      };
    }
  }

  @override
  void dispose() {
    _edition.dispose();
    _ean.dispose();
    _location.dispose();
    _notes.dispose();
    _purchasePrice.dispose();
    super.dispose();
  }

  double? _parsePrice() {
    final value = _purchasePrice.text
        .trim()
        .replaceAll(',', '.');
    if (value.isEmpty) return null;
    return double.tryParse(value);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedSeasons.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Wähle mindestens eine enthaltene Staffel.',
          ),
        ),
      );
      return;
    }

    final state = AppStateScope.of(context);
    final seasons = _selectedSeasons.toList()..sort();

    final item = CollectionItem(
      id: widget.item.id,
      releaseId: widget.item.releaseId,
      tmdbId: widget.item.tmdbId,
      title: widget.item.title,
      originalTitle: widget.item.originalTitle,
      year: widget.item.year,
      releaseDate: widget.item.releaseDate,
      posterPath: widget.item.posterPath,
      backdropPath: widget.item.backdropPath,
      overview: widget.item.overview,
      runtime: widget.item.runtime,
      genres: widget.item.genres,
      voteAverage: widget.item.voteAverage,
      userRating: _userRating,
      originalLanguage: widget.item.originalLanguage,
      contentType: 'series',
      numberOfSeasons: widget.item.numberOfSeasons,
      numberOfEpisodes: widget.item.numberOfEpisodes,
      ownedSeasons: seasons.join(','),
      seriesStatus: widget.item.seriesStatus,
      mediaFormat: _format,
      edition: _edition.text.trim(),
      ean: _ean.text.trim(),
      purchasePrice: _parsePrice(),
      purchaseDate: widget.item.purchaseDate,
      condition: _condition,
      location: _location.text.trim(),
      notes: _notes.text.trim(),
      favorite: _favorite,
      wishlist: false,
      createdAt: widget.item.createdAt,
      updatedAt: DateTime.now(),
    );

    setState(() => _saving = true);
    try {
      if (widget.isNew) {
        await state.addItem(item);
      } else {
        await state.updateItem(item);
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final regularSeasons = widget.seasons
        .where((season) => season.seasonNumber > 0)
        .toList()
      ..sort(
        (a, b) =>
            a.seasonNumber.compareTo(b.seasonNumber),
      );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isNew
              ? 'Serienbox registrieren'
              : 'Serienbox bearbeiten',
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Speichern'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding:
              const EdgeInsets.fromLTRB(16, 10, 16, 42),
          children: [
            Text(
              widget.item.title,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w900),
            ),
            if (widget.item.numberOfSeasons != null) ...[
              const SizedBox(height: 5),
              Text(
                '${widget.item.numberOfSeasons} Staffeln · ${widget.item.numberOfEpisodes ?? 0} Folgen bei TMDB',
                style: TextStyle(
                  color:
                      Colors.white.withValues(alpha: 0.52),
                ),
              ),
            ],
            const SizedBox(height: 22),
            Text(
              'Deine physische Ausgabe',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue:
                  CollectionItem.mediaFormats.contains(_format)
                      ? _format
                      : 'Blu-ray',
              decoration: const InputDecoration(
                labelText: 'Format',
                prefixIcon: Icon(Icons.album_rounded),
              ),
              items: CollectionItem.mediaFormats
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _format = value);
                }
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _edition,
              decoration: const InputDecoration(
                labelText: 'Ausgabe / Editionsname',
                hintText:
                    'z. B. Die komplette Serie 1–8',
                helperText:
                    'Hier kannst du die konkrete Boxbezeichnung eintragen.',
                prefixIcon:
                    Icon(Icons.inventory_2_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ean,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'EAN / Barcode (optional)',
                helperText:
                    'Nicht nötig für die Serienerkennung.',
                prefixIcon:
                    Icon(Icons.qr_code_2_rounded),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Enthaltene Staffeln',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: regularSeasons.isEmpty
                      ? null
                      : () => setState(() {
                            _selectedSeasons = regularSeasons
                                .map(
                                  (season) =>
                                      season.seasonNumber,
                                )
                                .toSet();
                          }),
                  child:
                      const Text('Komplette Serie'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Damit wird deine tatsächliche Box registriert – egal ob einzelne Staffel, Teilbox oder Komplettbox.',
              style: TextStyle(
                color:
                    Colors.white.withValues(alpha: 0.5),
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            if (regularSeasons.isEmpty)
              const Text(
                'Keine Staffeldaten vorhanden.',
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: regularSeasons.map((season) {
                  final selected = _selectedSeasons
                      .contains(season.seasonNumber);
                  return FilterChip(
                    selected: selected,
                    label: Text(
                      'S${season.seasonNumber}'
                      '${season.episodeCount > 0 ? ' · ${season.episodeCount} Folgen' : ''}',
                    ),
                    onSelected: (value) {
                      setState(() {
                        if (value) {
                          _selectedSeasons
                              .add(season.seasonNumber);
                        } else {
                          _selectedSeasons
                              .remove(season.seasonNumber);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            const SizedBox(height: 22),
            Text(
              'Sammlungsdaten',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _condition,
              decoration: const InputDecoration(
                labelText: 'Zustand',
                prefixIcon:
                    Icon(Icons.verified_outlined),
              ),
              items: CollectionItem.conditions
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _condition = value);
                }
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _purchasePrice,
              keyboardType:
                  const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Kaufpreis',
                prefixIcon:
                    Icon(Icons.euro_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _location,
              decoration: const InputDecoration(
                labelText: 'Standort',
                hintText: 'z. B. Wohnzimmer · Regal 2',
                prefixIcon:
                    Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Favorit'),
              value: _favorite,
              onChanged: (value) =>
                  setState(() => _favorite = value),
            ),
            const SizedBox(height: 8),
            Text(
              'Meine Bewertung',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (_userRating == null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _userRating = 7),
                  icon:
                      const Icon(Icons.star_border_rounded),
                  label: const Text('Serie bewerten'),
                ),
              )
            else ...[
              Row(
                children: [
                  const Icon(
                    Icons.star_rounded,
                    color: Color(0xFFE7B95E),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_userRating!.toStringAsFixed(1)} / 10',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () =>
                        setState(() => _userRating = null),
                    child: const Text('Entfernen'),
                  ),
                ],
              ),
              Slider(
                value: _userRating!,
                min: 0.5,
                max: 10,
                divisions: 19,
                onChanged: (value) =>
                    setState(() => _userRating = value),
              ),
            ],
            const SizedBox(height: 10),
            TextFormField(
              controller: _notes,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Notizen',
                prefixIcon:
                    Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(
                widget.isNew
                    ? 'Serienbox hinzufügen'
                    : 'Änderungen speichern',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
