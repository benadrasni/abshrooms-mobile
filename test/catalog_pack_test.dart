import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:whats_that_mushroom/data/catalog_pack.dart';
import 'package:whats_that_mushroom/data/curated_lists.dart';
import 'package:whats_that_mushroom/data/models.dart';
import 'package:whats_that_mushroom/data/repository.dart';
import 'package:whats_that_mushroom/offline/offline_book.dart';

void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('mushroom-catalog');
    OfflineBook.resetForTest();
    OfflineBook.rootOverride = directory.path;
  });

  tearDown(() {
    debugCatalogRead = null;
    debugCuratedListsRead = null;
    OfflineBook.resetForTest();
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  test('a bad manifest path is refused', () {
    expect(
      () => parseCatalogManifest({
        'revision': 'abc',
        'speciesCount': 1,
        'bytes': 1,
        'languages': ['en'],
        'files': [
          'catalog/manifest.json',
          'catalog/species.json',
          'catalog/synonyms.json',
          'catalog/lists.json',
          'catalog/translations/en.json',
          'catalog/taxonomy/en.json',
          'catalog/../../secret',
        ],
      }),
      throwsFormatException,
    );
  });

  test('a stored pack is the book, in every language', () async {
    await _install(directory, description: 'A bolete.', slovak: 'Hríb.');
    OfflineBook.stored = true;

    debugCatalogRead = (language, {required bool server}) async {
      throw StateError('offline');
    };
    debugCuratedListsRead = () async {
      throw StateError('offline');
    };
    final repo = CatalogRepository();
    await repo.load('en');
    expect(repo.error, isNull);
    expect(repo.data!.species.single.name, 'Boletus edulis');
    expect(repo.data!.species.single.hymenium, 'tubes');
    expect(repo.data!.species.single.synonymLines, ['Boletus solidus Sacc.']);
    expect(repo.data!.local['Boletus edulis']!.description, 'A bolete.');
    expect(repo.data!.taxonVernacular('Boletaceae'), 'boletes');
    final shown = repo.data;
    expect(await repo.refresh(), isFalse);
    expect(identical(repo.data, shown), isTrue);
    expect(repo.data!.local['Boletus edulis']!.description, 'A bolete.');

    await repo.load('sk');
    expect(repo.data!.local['Boletus edulis']!.description, 'Hríb.');
    expect(repo.data!.english['Boletus edulis']!.description, 'A bolete.');

    await repo.load('de');
    expect(
      repo.data!.textFor(repo.data!.species.single).description,
      'A bolete.',
    );

    await repo.loadCuratedLists();
    expect(repo.curatedLists.documents.single.id, 'year');
    expect(repo.curatedLists.failed, isFalse);
  });

  test(
    'the download writes the snapshot and a later revision replaces it',
    () async {
      var finished = false;
      await startOfflineDownload(
        request: const OfflineRequest(
          title: 'Everything',
          species: 1,
          pending: ['photos/a.webp'],
          alreadyDone: 0,
          totalFiles: 1,
          markStored: true,
          update: false,
          includeCatalog: true,
        ),
        wifi: () async => true,
        fetch: _fetch(description: 'A bolete.'),
        onProgress: (_, _) {},
        onFinished: () => finished = true,
        onFailed: () => fail('download failed'),
      );
      await OfflineBook.idle;

      expect(finished, isTrue);
      expect(OfflineBook.stored, isTrue);
      expect(OfflineBook.catalogRevision, 'rev-a');
      expect(OfflineBook.saved, {'photos/a.webp'});
      final catalog = readPackedCatalog(
        directory.path,
        'en',
        revision: 'rev-a',
      );
      expect(catalog!.local['Boletus edulis']!.description, 'A bolete.');
      expect(
        readPackedCatalog(
          directory.path,
          'en_US',
          revision: 'rev-a',
        )!.local['Boletus edulis']!.description,
        'A bolete.',
      );
      expect(
        readPackedCatalog(directory.path, 'en_GB', revision: 'rev-a')!.language,
        'en',
      );

      await startOfflineDownload(
        request: const OfflineRequest(
          title: 'Update',
          species: 1,
          pending: [],
          alreadyDone: 1,
          totalFiles: 1,
          markStored: true,
          update: true,
          includeCatalog: true,
          catalogBytes: 20,
        ),
        wifi: () async => true,
        fetch: _fetch(description: 'A newer bolete.', revision: 'rev-b'),
        onProgress: (_, _) {},
        onFinished: () {},
        onFailed: () => fail('update failed'),
      );
      await OfflineBook.idle;
      expect(OfflineBook.catalogRevision, 'rev-b');
      expect(
        readPackedCatalog(
          directory.path,
          'en',
          revision: 'rev-b',
        )!.local['Boletus edulis']!.description,
        'A newer bolete.',
      );
      expect(
        readPackedCatalog(directory.path, 'en', revision: 'rev-a'),
        isNull,
      );
    },
  );

  test('a missing manifest is not a successful download', () async {
    var finished = false;
    var failed = false;
    await startOfflineDownload(
      request: const OfflineRequest(
        title: 'Everything',
        species: 1,
        pending: ['photos/a.webp'],
        alreadyDone: 0,
        totalFiles: 1,
        markStored: true,
        update: false,
        includeCatalog: true,
      ),
      wifi: () async => true,
      fetch: (path) async => path == catalogManifestPath ? null : [1],
      onProgress: (_, _) {},
      onFinished: () => finished = true,
      onFailed: () => failed = true,
    );
    await OfflineBook.idle;
    expect(finished, isFalse);
    expect(failed, isTrue);
    expect(OfflineBook.stored, isFalse);
    expect(OfflineBook.catalogRevision, isEmpty);
    expect(OfflineBook.saved, isEmpty);
  });

  test('a file that does not parse does not replace the book', () async {
    await _install(directory, description: 'A bolete.');
    OfflineBook.stored = true;
    var failed = false;
    await startOfflineDownload(
      request: const OfflineRequest(
        title: 'Update',
        species: 0,
        pending: [],
        alreadyDone: 1,
        totalFiles: 1,
        markStored: true,
        update: true,
        includeCatalog: true,
      ),
      wifi: () async => true,
      fetch: (path) async {
        if (path == 'catalog/translations/en.json') {
          return utf8.encode('[]');
        }
        return _fetch(description: 'Broken.', revision: 'rev-b')(path);
      },
      onProgress: (_, _) {},
      onFinished: () => fail('finished'),
      onFailed: () => failed = true,
    );
    await OfflineBook.idle;
    expect(failed, isTrue);
    expect(OfflineBook.catalogRevision, 'rev-a');
    expect(
      readPackedCatalog(
        directory.path,
        'en',
        revision: 'rev-a',
      )!.local['Boletus edulis']!.description,
      'A bolete.',
    );
    expect(
      () => parsePackedFile('catalog/translations/en.json', utf8.encode('[]')),
      throwsFormatException,
    );
    expect(
      () => parsePackedFile('catalog/lists.json', utf8.encode('{}')),
      throwsFormatException,
    );
  });

  test('a broken snapshot does not replace the book already stored', () async {
    await _install(directory, description: 'A bolete.');
    OfflineBook.stored = true;
    var failed = false;
    await startOfflineDownload(
      request: const OfflineRequest(
        title: 'Update',
        species: 0,
        pending: [],
        alreadyDone: 1,
        totalFiles: 1,
        markStored: true,
        update: true,
        includeCatalog: true,
      ),
      wifi: () async => true,
      fetch: (path) async {
        if (path == 'catalog/species.json') return utf8.encode('{}');
        return _fetch(description: 'Broken.', revision: 'rev-b')(path);
      },
      onProgress: (_, _) {},
      onFinished: () => fail('finished'),
      onFailed: () => failed = true,
    );
    await OfflineBook.idle;
    expect(failed, isTrue);
    expect(OfflineBook.catalogRevision, 'rev-a');
    expect(
      readPackedCatalog(
        directory.path,
        'en',
        revision: 'rev-a',
      )!.local['Boletus edulis']!.description,
      'A bolete.',
    );
  });

  test('an ordinary load asks the server before the stored pack', () async {
    await _install(directory, description: 'A bolete.');
    OfflineBook.stored = true;
    debugCatalogRead = (language, {required bool server}) async {
      expect(server, isTrue);
      return buildCatalog(
        language: 'en',
        speciesDocs: [
          Doc('Agaricus augustus', {
            'id': 9,
            'name': 'Agaricus augustus',
            'added': '2026-10-31',
          }),
        ],
        local: const {},
        english: const {},
        synonyms: const {},
        taxa: const {},
      );
    };
    final repo = CatalogRepository();
    await repo.load('en');
    expect(repo.data!.species.single.name, 'Agaricus augustus');
    expect(repo.error, isNull);
  });

  test('an empty cache uses the stored pack', () async {
    await _install(directory, description: 'A bolete.', added: '2026-10-22');
    OfflineBook.stored = true;
    debugCatalogRead = (language, {required bool server}) async {
      if (server) throw StateError('offline');
      return buildCatalog(
        language: 'en',
        speciesDocs: const [],
        local: const {},
        english: const {},
        synonyms: const {},
        taxa: const {},
      );
    };
    final repo = CatalogRepository();
    await repo.load('en');
    expect(repo.error, isNull);
    expect(repo.data!.species.single.name, 'Boletus edulis');
    expect(repo.data!.species.single.added, '2026-10-22');
  });

  test('a server refresh replaces the stored pack', () async {
    await _install(directory, description: 'A bolete.');
    OfflineBook.stored = true;
    final repo = CatalogRepository()..language = 'en';
    debugCatalogRead = (language, {required bool server}) async {
      expect(language, 'en');
      expect(server, isTrue);
      return buildCatalog(
        language: 'en',
        speciesDocs: [
          Doc('Agaricus augustus', {
            'id': 9,
            'name': 'Agaricus augustus',
            'added': '2026-10-29',
          }),
        ],
        local: const {},
        english: const {},
        synonyms: const {},
        taxa: const {},
      );
    };

    expect(await repo.refresh(), isTrue);
    expect(repo.data!.species.single.name, 'Agaricus augustus');
    expect(repo.data!.species.single.added, '2026-10-29');
  });

  test('an offline refresh keeps a newer cached book', () async {
    await _install(directory, description: 'A bolete.', added: '2026-10-01');
    OfflineBook.stored = true;
    final kept = buildCatalog(
      language: 'en',
      speciesDocs: [
        Doc('Agaricus augustus', {
          'id': 9,
          'name': 'Agaricus augustus',
          'added': '2026-10-31',
        }),
      ],
      local: const {},
      english: const {},
      synonyms: const {},
      taxa: const {},
    );
    debugCatalogRead = (language, {required bool server}) async {
      if (server) throw StateError('offline');
      return kept;
    };
    final repo = CatalogRepository()
      ..language = 'en'
      ..data = kept;

    expect(await repo.refresh(), isFalse);
    expect(repo.data, same(kept));
    expect(repo.error, isNull);
  });

  test('an offline refresh uses a pack newer than the cached book', () async {
    await _install(directory, description: 'A bolete.', added: '2026-10-31');
    OfflineBook.stored = true;
    debugCatalogRead = (language, {required bool server}) async {
      throw StateError('offline');
    };
    final repo = CatalogRepository()
      ..language = 'en'
      ..data = buildCatalog(
        language: 'en',
        speciesDocs: [
          Doc('Agaricus augustus', {
            'id': 9,
            'name': 'Agaricus augustus',
            'added': '2026-10-01',
          }),
        ],
        local: const {},
        english: const {},
        synonyms: const {},
        taxa: const {},
      );

    expect(await repo.refresh(), isTrue);
    expect(repo.data!.species.single.name, 'Boletus edulis');
    expect(repo.data!.species.single.added, '2026-10-31');
    expect(repo.error, isNull);
  });

  test('a same-day words pack replaces the cached sentences', () async {
    await _install(
      directory,
      description: 'Packed words.',
      added: '2026-10-22',
    );
    OfflineBook.stored = true;
    final cached = buildCatalog(
      language: 'en',
      speciesDocs: [
        Doc('Boletus edulis', {
          'id': 1,
          'name': 'Boletus edulis',
          'added': '2026-10-22',
          'hymenium': 'tubes',
        }),
      ],
      local: const {
        'Boletus edulis': {'description': 'Cached words.'},
      },
      english: const {},
      synonyms: const {},
      taxa: const {},
    );
    debugCatalogRead = (language, {required bool server}) async {
      if (server) throw StateError('offline');
      return cached;
    };
    final repo = CatalogRepository()
      ..language = 'en'
      ..data = cached;

    expect(await repo.refresh(), isTrue);
    expect(repo.data!.local['Boletus edulis']!.description, 'Packed words.');
    final shown = repo.data;
    expect(await repo.refresh(), isFalse);
    expect(identical(repo.data, shown), isTrue);
  });

  test('an empty screen uses the pack when the cache day is later', () async {
    await _install(
      directory,
      description: 'Packed words.',
      added: '2026-10-01',
    );
    OfflineBook.stored = true;
    debugCatalogRead = (language, {required bool server}) async {
      if (server) throw StateError('offline');
      return buildCatalog(
        language: 'en',
        speciesDocs: [
          Doc('Agaricus augustus', {
            'id': 9,
            'name': 'Agaricus augustus',
            'added': '2026-10-31',
          }),
        ],
        local: const {},
        english: const {},
        synonyms: const {},
        taxa: const {},
      );
    };
    final repo = CatalogRepository();
    await repo.load('en');
    expect(repo.data!.species.single.name, 'Boletus edulis');
    expect(repo.data!.local['Boletus edulis']!.description, 'Packed words.');
  });

  test('an offline refresh with no book uses the pack', () async {
    await _install(directory, description: 'A bolete.');
    OfflineBook.stored = true;
    debugCatalogRead = (language, {required bool server}) async {
      throw StateError('offline');
    };
    final repo = CatalogRepository()..language = 'en';
    expect(await repo.refresh(), isTrue);
    expect(repo.data!.species.single.name, 'Boletus edulis');
  });

  test('a newer remote revision marks the stored book stale', () async {
    await _install(directory, description: 'A bolete.');
    OfflineBook.stored = true;
    OfflineBook.readManifest = () async => parseCatalogManifest({
      'revision': 'rev-b',
      'speciesCount': 1,
      'bytes': 40,
      'languages': ['en'],
      'files': _files,
    });
    expect(OfflineBook.catalogStale, isFalse);
    await OfflineBook.watchRemoteCatalog();
    expect(OfflineBook.catalogStale, isTrue);
    expect(OfflineBook.remoteBytes, 40);
    await OfflineBook.watchRemoteCatalog();
    expect(OfflineBook.remoteRevision, 'rev-b');
  });

  test('an old offline pack with zh_CN files still serves zh-hans text', () async {
    final files = {
      catalogManifestPath: utf8.encode(
        jsonEncode({
          'revision': 'rev-old',
          'speciesCount': 1,
          'bytes': 20,
          'languages': ['en', 'zh_CN'],
          'files': [
            'catalog/manifest.json',
            'catalog/species.json',
            'catalog/synonyms.json',
            'catalog/lists.json',
            'catalog/translations/en.json',
            'catalog/translations/zh_CN.json',
            'catalog/taxonomy/en.json',
            'catalog/taxonomy/zh_CN.json',
          ],
        }),
      ),
      'catalog/species.json': utf8.encode(
        jsonEncode({
          'Boletus edulis': {
            'id': 1,
            'name': 'Boletus edulis',
            'hymenium': 'tubes',
            'taxonomy': {
              'family': 'Boletaceae',
              'genus': 'Boletus',
              'order': 'Boletales',
            },
          },
        }),
      ),
      'catalog/synonyms.json': utf8.encode(jsonEncode({})),
      'catalog/lists.json': utf8.encode(
        jsonEncode([
          {
            'id': 'choice',
            'type': 'species',
            'locales': ['zh_CN'],
            'titles': {'en': 'Choice', 'zh_CN': '极佳食用菌'},
            'descriptions': {'en': 'Edible.', 'zh_CN': '食用菌。'},
          },
        ]),
      ),
      'catalog/translations/en.json': utf8.encode(
        jsonEncode({
          'Boletus edulis': {'description': 'English bolete.'},
        }),
      ),
      'catalog/translations/zh_CN.json': utf8.encode(
        jsonEncode({
          'Boletus edulis': {
            'label': '美味牛肝菌',
            'description': '大型外生菌根菌。',
          },
        }),
      ),
      'catalog/taxonomy/en.json': utf8.encode(
        jsonEncode({
          'Boletaceae': {'vernacular': 'boletes'},
        }),
      ),
      'catalog/taxonomy/zh_CN.json': utf8.encode(
        jsonEncode({
          'Boletaceae': {'vernacular': '牛肝菌科'},
        }),
      ),
    };
    for (final entry in files.entries) {
      final file = File('${directory.path}/offline/${entry.key}');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(entry.value);
    }

    final catalog = readPackedCatalog(
      directory.path,
      'zh-hans',
      revision: 'rev-old',
    )!;
    expect(catalog.local['Boletus edulis']?.label, '美味牛肝菌');
    expect(catalog.local['Boletus edulis']?.description, '大型外生菌根菌。');
    expect(catalog.taxa['Boletaceae'], '牛肝菌科');

    final lists = readPackedLists(directory.path, revision: 'rev-old')!;
    final selected = selectCuratedLists(lists.documents, 'zh-hans');
    expect(selected, hasLength(1));
    expect(localizedListText(selected.first.titles, 'zh-hans'), '极佳食用菌');
  });
}

const _files = [
  'catalog/manifest.json',
  'catalog/species.json',
  'catalog/synonyms.json',
  'catalog/lists.json',
  'catalog/translations/en.json',
  'catalog/translations/sk.json',
  'catalog/taxonomy/en.json',
];

Future<List<int>?> Function(String path) _fetch({
  required String description,
  String revision = 'rev-a',
  String slovak = '',
  String added = '',
}) {
  final files = _bodies(
    description: description,
    revision: revision,
    slovak: slovak,
    added: added,
  );
  return (path) async => files[path] ?? [1];
}

Map<String, List<int>> _bodies({
  required String description,
  required String revision,
  required String slovak,
  String added = '',
}) {
  final species = {
    'Boletus edulis': {
      'id': 1,
      'name': 'Boletus edulis',
      'hymenium': 'tubes',
      if (added.isNotEmpty) 'added': added,
      'taxonomy': {
        'family': 'Boletaceae',
        'genus': 'Boletus',
        'order': 'Boletales',
      },
    },
  };
  return {
    catalogManifestPath: utf8.encode(
      jsonEncode({
        'revision': revision,
        'speciesCount': 1,
        'bytes': 20,
        'languages': ['en', 'sk'],
        'files': _files,
      }),
    ),
    'catalog/species.json': utf8.encode(jsonEncode(species)),
    'catalog/synonyms.json': utf8.encode(
      jsonEncode({
        'Boletus edulis': {
          'homotypic': [
            {'name': 'Boletus solidus', 'author': 'Sacc.'},
          ],
        },
      }),
    ),
    'catalog/lists.json': utf8.encode(
      jsonEncode([
        {
          'id': 'year',
          'type': 'year',
          'titles': {'en': 'Year'},
        },
      ]),
    ),
    'catalog/translations/en.json': utf8.encode(
      jsonEncode({
        'Boletus edulis': {'description': description},
      }),
    ),
    'catalog/translations/sk.json': utf8.encode(
      jsonEncode({
        'Boletus edulis': {'description': slovak},
      }),
    ),
    'catalog/taxonomy/en.json': utf8.encode(
      jsonEncode({
        'Boletaceae': {'vernacular': 'boletes'},
      }),
    ),
  };
}

Future<void> _install(
  Directory directory, {
  required String description,
  String slovak = '',
  String added = '',
}) async {
  final files = _bodies(
    description: description,
    revision: 'rev-a',
    slovak: slovak,
    added: added,
  );
  for (final entry in files.entries) {
    final file = File('${directory.path}/offline/${entry.key}');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(entry.value);
  }
  await OfflineBook.rememberCatalog('rev-a', 20);
}
