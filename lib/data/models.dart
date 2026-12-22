import 'package:whats_that_mushroom/data/text.dart';

const underChoices = [
  'gills',
  'tubes',
  'ridges',
  'teeth',
  'pits',
  'smooth',
  'gleba',
];

/// The eighth underside tile. It is not a hymenium code, so it does not filter.
const underSkip = 'unclear';
const whereChoices = ['wood', 'ground', 'grass'];
const colorChoices = [
  'white',
  'yellow',
  'red',
  'brown',
  'green',
  'purple',
  'dark',
];

const rankOrder = [
  'kingdom',
  'subkingdom',
  'phylum',
  'subphylum',
  'class',
  'subclass',
  'order',
  'suborder',
  'family',
  'genus',
];

class Synonym {
  final String name;
  final String author;

  const Synonym({required this.name, required this.author});

  String get line => author.isEmpty ? name : '$name $author';
}

class Translation {
  final String? label;
  final List<String> names;
  final String? description;
  final String? cap;
  final String? hymenium;
  final String? stipe;
  final String? flesh;
  final String? sporePrint;
  final String? habitat;
  final String? uses;
  final String? confusion;
  final String? notes;
  final List<String> sourceUrls;

  const Translation({
    this.label,
    this.names = const [],
    this.description,
    this.cap,
    this.hymenium,
    this.stipe,
    this.flesh,
    this.sporePrint,
    this.habitat,
    this.uses,
    this.confusion,
    this.notes,
    this.sourceUrls = const [],
  });

  factory Translation.fromMap(Map<String, dynamic> data) {
    return Translation(
      label: _blank(data['label']),
      names: stringList(data['names']),
      description: _blank(data['description']),
      cap: _blank(data['cap']),
      hymenium: _blank(data['hymenium']),
      stipe: _blank(data['stipe']),
      flesh: _blank(data['flesh']),
      sporePrint: _blank(data['sporePrint']),
      habitat: _blank(data['habitat']),
      uses: _blank(data['uses']),
      confusion: _blank(data['confusion']),
      notes: _blank(data['notes']),
      sourceUrls: stringList(data['sourceUrls']),
    );
  }
}

class SpeciesText {
  final String? label;
  final List<String> names;
  final String? description;
  final String? cap;
  final String? hymenium;
  final String? stipe;
  final String? flesh;
  final String? sporePrint;
  final String? habitat;
  final String? uses;
  final String? confusion;
  final String? notes;
  final List<String> sourceUrls;

  const SpeciesText({
    this.label,
    this.names = const [],
    this.description,
    this.cap,
    this.hymenium,
    this.stipe,
    this.flesh,
    this.sporePrint,
    this.habitat,
    this.uses,
    this.confusion,
    this.notes,
    this.sourceUrls = const [],
  });
}

class Species {
  final int id;
  final String name;
  final String author;
  final String family;
  final String genus;
  final String order;
  final Map<String, String> taxonomy;
  final String edibility;
  final String hymenium;
  final List<String> where;
  final List<String> colors;
  final int? fruitingFrom;
  final int? fruitingTo;
  final double? capFrom;
  final double? capTo;
  final double? stipeHeightFrom;
  final double? stipeHeightTo;
  final double? stipeThickFrom;
  final double? stipeThickTo;
  final String illustrationUrl;
  final List<String> photoUrls;
  final List<Synonym> synonyms;

  /// Day the species joined the book, `YYYY-MM-DD`. Empty when unknown.
  /// A real `added` field on the species document wins over the key.
  final String added;

  const Species({
    required this.id,
    required this.name,
    required this.author,
    required this.family,
    required this.genus,
    required this.order,
    required this.taxonomy,
    required this.edibility,
    required this.hymenium,
    required this.where,
    required this.colors,
    required this.fruitingFrom,
    required this.fruitingTo,
    required this.capFrom,
    required this.capTo,
    required this.stipeHeightFrom,
    required this.stipeHeightTo,
    required this.stipeThickFrom,
    required this.stipeThickTo,
    required this.illustrationUrl,
    required this.photoUrls,
    required this.synonyms,
    this.added = '',
  });

  List<String> get synonymLines =>
      synonyms.map((synonym) => synonym.line).toList();

  bool fruitsIn(int month) {
    final from = fruitingFrom;
    final to = fruitingTo;
    if (from == null || to == null) return false;
    return fruitingMonths(from, to).contains(month);
  }
}

class Catalog {
  final String language;
  final List<Species> species;
  final Map<String, Translation> local;
  final Map<String, Translation> english;
  final Map<String, String> taxa;

  late final Map<String, Species> _byLowerName = _indexByLowerName();
  late final Map<String, Species?> _bySynonym = _indexBySynonym();
  late final Map<String, List<Species>> _byFamily = _groupBy(
    (item) => item.family,
  );
  late final Map<String, List<Species>> _byGenus = _groupBy(
    (item) => item.genus,
  );
  late final List<String> _families = _sortedNames(_byFamily.keys);
  late final List<String> _genera = _sortedNames(_byGenus.keys);
  late final Map<String, String> _genusFamily = _indexGenusFamily();
  final Map<String, String> _headings = {};

  Catalog({
    required this.language,
    required this.species,
    required this.local,
    required this.english,
    required this.taxa,
  });

  Map<String, Species> _indexByLowerName() {
    final map = <String, Species>{};
    for (final item in species) {
      map.putIfAbsent(item.name.toLowerCase(), () => item);
    }
    return map;
  }

  Map<String, Species?> _indexBySynonym() {
    final map = <String, Species?>{};
    for (final item in species) {
      for (final synonym in item.synonyms) {
        final key = synonym.name.trim().toLowerCase();
        if (key.isEmpty) continue;
        if (!map.containsKey(key)) {
          map[key] = item;
        } else if (map[key]?.name != item.name) {
          map[key] = null;
        }
      }
    }
    return map;
  }

  Map<String, List<Species>> _groupBy(String Function(Species) pick) {
    final buckets = <String, List<Species>>{};
    for (final item in species) {
      (buckets[pick(item)] ??= <Species>[]).add(item);
    }
    return {
      for (final entry in buckets.entries)
        entry.key: List<Species>.unmodifiable(
          entry.value..sort((a, b) => a.name.compareTo(b.name)),
        ),
    };
  }

  List<String> _sortedNames(Iterable<String> keys) {
    final keyed = <(String, String)>[
      for (final name in keys)
        if (name.isNotEmpty) (name, titleSortKey(taxonTitle(name), language)),
    ];
    keyed.sort((a, b) => a.$2.compareTo(b.$2));
    return List<String>.unmodifiable([for (final entry in keyed) entry.$1]);
  }

  Map<String, String> _indexGenusFamily() {
    final map = <String, String>{};
    for (final item in species) {
      if (item.genus.isNotEmpty && item.family.isNotEmpty) {
        map.putIfAbsent(item.genus, () => item.family);
      }
    }
    return map;
  }

  int compareTitles(String a, String b) => compareTitle(a, b, language);

  Species? byName(String name) => _byLowerName[name.toLowerCase()];

  /// The catalog species for this Latin name.
  ///
  /// An accepted name wins. Otherwise one MycoBank synonym that is not
  /// itself a catalog key. Two species sharing that synonym match nothing.
  Species? speciesFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final exact = byName(trimmed);
    if (exact != null) return exact;
    return _bySynonym[trimmed.toLowerCase()];
  }

  SpeciesText textFor(Species species) {
    final own = local[species.name];
    final en = english[species.name];
    String? body(String? Function(Translation text) pick) {
      final localText = own == null ? null : pick(own);
      if (localText != null && localText.trim().isNotEmpty) return localText;
      final englishText = en == null ? null : pick(en);
      if (englishText != null && englishText.trim().isNotEmpty) {
        return englishText;
      }
      return null;
    }

    final urls = own?.sourceUrls ?? const <String>[];
    final localNotes = own?.notes;
    final notes = own == null
        ? body((text) => text.notes)
        : (localNotes != null && localNotes.trim().isNotEmpty
              ? localNotes
              : null);
    return SpeciesText(
      label: own?.label,
      names: own?.names ?? const [],
      description: body((text) => text.description),
      cap: body((text) => text.cap),
      hymenium: body((text) => text.hymenium),
      stipe: body((text) => text.stipe),
      flesh: body((text) => text.flesh),
      sporePrint: body((text) => text.sporePrint),
      habitat: body((text) => text.habitat),
      uses: body((text) => text.uses),
      confusion: body((text) => text.confusion),
      notes: notes,
      sourceUrls: urls.isNotEmpty ? urls : (en?.sourceUrls ?? const []),
    );
  }

  String taxonVernacular(String scientific) => taxa[scientific]?.trim() ?? '';

  String taxonTitle(String scientific) {
    final spoken = displayName(taxonVernacular(scientific), language);
    return spoken.isEmpty ? scientific : spoken;
  }

  String heading(Species species) {
    return _headings.putIfAbsent(
      species.name,
      () => titleFor(local[species.name]?.label, species.name, language),
    );
  }

  List<String> namesOf(String kind) =>
      kind == 'family' ? _families : _genera;

  /// Canonical catalog spelling for a genus or family name, matched
  /// case-insensitively, or null when the catalog has no species in it.
  String? taxonName(String kind, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final map = kind == 'family' ? _byFamily : _byGenus;
    if (map.containsKey(trimmed)) return trimmed;
    final wanted = trimmed.toLowerCase();
    for (final known in map.keys) {
      if (known.toLowerCase() == wanted) return known;
    }
    return null;
  }

  int countOf(String kind, String name) => speciesIn(kind, name).length;

  List<Species> speciesIn(String kind, String name) {
    final map = kind == 'family' ? _byFamily : _byGenus;
    final exact = map[name];
    if (exact != null) return exact;
    final known = taxonName(kind, name);
    return known == null ? const [] : (map[known] ?? const []);
  }

  /// Family name for [genus], or empty when unknown.
  String familyForGenus(String genus) => _genusFamily[genus] ?? '';
}

class Doc {
  final String id;
  final Map<String, dynamic> data;

  const Doc(this.id, this.data);
}

Species speciesFromMap(String id, Map<String, dynamic> data) {
  final rawTaxonomy = data['taxonomy'];
  final taxonomy = <String, String>{};
  if (rawTaxonomy is Map) {
    rawTaxonomy.forEach((rank, name) {
      final value = name?.toString().trim() ?? '';
      if (value.isNotEmpty) taxonomy[rank.toString()] = value;
    });
  }
  return Species(
    id: asInt(data['id']) ?? 0,
    name: _blank(data['name']) ?? id,
    author: _blank(data['author']) ?? '',
    family: taxonomy['family'] ?? '',
    genus: taxonomy['genus'] ?? '',
    order: taxonomy['order'] ?? '',
    taxonomy: taxonomy,
    edibility: _blank(data['edibility']) ?? '',
    hymenium: catalogHymenium(data['hymenium']) ?? '',
    where: catalogKeyList(data['where'], whereChoices) ?? const [],
    colors: catalogKeyList(data['color'], colorChoices) ?? const [],
    fruitingFrom: asInt(data['fruitingFrom']),
    fruitingTo: asInt(data['fruitingTo']),
    capFrom: asDouble(data['capWidthFromCm']),
    capTo: asDouble(data['capWidthToCm']),
    stipeHeightFrom: asDouble(data['stipeHeightFromCm']),
    stipeHeightTo: asDouble(data['stipeHeightToCm']),
    stipeThickFrom: asDouble(data['stipeThicknessFromCm']),
    stipeThickTo: asDouble(data['stipeThicknessToCm']),
    illustrationUrl: _blank(data['illustrationUrl']) ?? '',
    photoUrls: stringList(data['photoUrls']),
    synonyms: const [],
    added: catalogAdded(data['added']) ?? '',
  );
}

/// `YYYY-MM-DD` as a UTC calendar day. A time zone must not move the day.
DateTime? addedDate(String value) {
  final parts = value.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

/// An allowed underside code on the species document, or null.
String? catalogHymenium(Object? value) {
  final text = value?.toString().trim() ?? '';
  return underChoices.contains(text) ? text : null;
}

/// Allowed place or cap-colour codes, in stored order. Null when the
/// field is missing or contains none of [allowed].
List<String>? catalogKeyList(Object? value, List<String> allowed) {
  if (value is! List) return null;
  final out = <String>[];
  for (final item in value) {
    final text = item?.toString().trim() ?? '';
    if (!allowed.contains(text) || out.contains(text)) continue;
    out.add(text);
  }
  return out.isEmpty ? null : out;
}

/// The catalog day stored on a species document, or null when it is absent
/// or not a real day.
String? catalogAdded(Object? value) {
  final text = value?.toString().trim() ?? '';
  return addedDate(text) == null ? null : text;
}

List<Synonym> synonymsFromMap(Map<String, dynamic>? data) {
  if (data == null) return const [];
  final out = <Synonym>[];
  for (final group in ['homotypic', 'heterotypic']) {
    final list = data[group];
    if (list is! List) continue;
    for (final item in list) {
      if (item is! Map) continue;
      final name = item['name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      out.add(
        Synonym(name: name, author: item['author']?.toString().trim() ?? ''),
      );
    }
  }
  return out;
}

Catalog buildCatalog({
  required String language,
  required List<Doc> speciesDocs,
  required Map<String, Map<String, dynamic>> local,
  required Map<String, Map<String, dynamic>> english,
  required Map<String, Map<String, dynamic>> synonyms,
  required Map<String, String> taxa,
}) {
  final rows = <Species>[];
  for (final doc in speciesDocs) {
    final parsed = speciesFromMap(doc.id, doc.data);
    if (parsed.name.trim().isEmpty) continue;
    rows.add(
      Species(
        id: parsed.id,
        name: parsed.name,
        author: parsed.author,
        family: parsed.family,
        genus: parsed.genus,
        order: parsed.order,
        taxonomy: parsed.taxonomy,
        edibility: parsed.edibility,
        hymenium: parsed.hymenium,
        where: parsed.where,
        colors: parsed.colors,
        fruitingFrom: parsed.fruitingFrom,
        fruitingTo: parsed.fruitingTo,
        capFrom: parsed.capFrom,
        capTo: parsed.capTo,
        stipeHeightFrom: parsed.stipeHeightFrom,
        stipeHeightTo: parsed.stipeHeightTo,
        stipeThickFrom: parsed.stipeThickFrom,
        stipeThickTo: parsed.stipeThickTo,
        illustrationUrl: parsed.illustrationUrl,
        photoUrls: parsed.photoUrls,
        synonyms: synonymsFromMap(synonyms[parsed.name]),
        added: parsed.added,
      ),
    );
  }
  rows.sort((a, b) => a.name.compareTo(b.name));
  return Catalog(
    language: language,
    species: rows,
    local: local.map((name, data) => MapEntry(name, Translation.fromMap(data))),
    english: english.map(
      (name, data) => MapEntry(name, Translation.fromMap(data)),
    ),
    taxa: taxa,
  );
}

String? _blank(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
