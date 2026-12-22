import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:whats_that_mushroom/shell/guide_links.dart';

void main() {
  const name = 'Boletus edulis';

  test('a shared species url round-trips to the Latin name', () {
    final languages = <String>['en', ...webPathLanguages];
    for (final lang in languages) {
      final uri = Uri.parse(webMushroomUrl(name, lang));
      expect(mushroomNameFromSharedUrl(uri), name, reason: lang);
      expect(genusNameFromSharedUrl(uri), isNull, reason: lang);
      expect(familyNameFromSharedUrl(uri), isNull, reason: lang);
    }
  });

  test('a shared genus url round-trips to the genus', () {
    const genus = 'Boletus';
    final languages = <String>['en', ...webPathLanguages];
    for (final lang in languages) {
      final uri = Uri.parse(webGenusUrl(genus, lang));
      expect(genusNameFromSharedUrl(uri), genus, reason: lang);
      expect(mushroomNameFromSharedUrl(uri), isNull, reason: lang);
      expect(familyNameFromSharedUrl(uri), isNull, reason: lang);
    }
    expect(
      genusNameFromSharedUrl(
        Uri.parse('https://abshrooms-a9d4c.web.app/genus/Boletus/?lang=de'),
      ),
      genus,
    );
    expect(
      genusNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/en/genus/Boletus/'),
      ),
      genus,
    );
    expect(
      genusNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/zh_CN/genus/Boletus/'),
      ),
      genus,
    );
  });

  test('a shared family url round-trips to the family', () {
    const family = 'Boletaceae';
    final languages = <String>['en', ...webPathLanguages];
    for (final lang in languages) {
      final uri = Uri.parse(webFamilyUrl(family, lang));
      expect(familyNameFromSharedUrl(uri), family, reason: lang);
      expect(mushroomNameFromSharedUrl(uri), isNull, reason: lang);
      expect(genusNameFromSharedUrl(uri), isNull, reason: lang);
    }
    expect(
      familyNameFromSharedUrl(
        Uri.parse('https://abshrooms-a9d4c.web.app/family/Boletaceae/?lang=de'),
      ),
      family,
    );
    expect(
      familyNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/en/family/Boletaceae/'),
      ),
      family,
    );
    expect(
      familyNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/zh_CN/family/Boletaceae/'),
      ),
      family,
    );
  });

  test('a hybrid name keeps its multiplication sign', () {
    const hybrid = 'Amanita × regalis';
    expect(
      mushroomNameFromSharedUrl(Uri.parse(webMushroomUrl(hybrid, 'en'))),
      hybrid,
    );
  });

  test('the firebase host and a query language still open the species', () {
    expect(
      mushroomNameFromSharedUrl(
        Uri.parse(
          'https://abshrooms-a9d4c.web.app/mushroom/Boletus%20edulis/?lang=de',
        ),
      ),
      name,
    );
    expect(
      mushroomNameFromSharedUrl(
        Uri.parse(
          'https://whatsthatmushroom.app/en/mushroom/Boletus%20edulis/',
        ),
      ),
      name,
    );
    expect(
      mushroomNameFromSharedUrl(
        Uri.parse(
          'https://whatsthatmushroom.app/zh_CN/mushroom/Boletus%20edulis/',
        ),
      ),
      name,
    );
  });

  test('other pages and hosts stay in the browser', () {
    expect(
      mushroomNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/family/Boletaceae/'),
      ),
      isNull,
    );
    expect(
      genusNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/mushroom/Boletus%20edulis/'),
      ),
      isNull,
    );
    expect(
      familyNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/genus/Boletus/'),
      ),
      isNull,
    );
    expect(
      mushroomNameFromSharedUrl(Uri.parse('https://whatsthatmushroom.app/sk/')),
      isNull,
    );
    expect(
      mushroomNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/mushroom/'),
      ),
      isNull,
    );
    expect(
      genusNameFromSharedUrl(Uri.parse('https://whatsthatmushroom.app/genus/')),
      isNull,
    );
    expect(
      genusNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/sk/genus/'),
      ),
      isNull,
    );
    expect(
      genusNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/genera/'),
      ),
      isNull,
    );
    expect(
      familyNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/family/'),
      ),
      isNull,
    );
    expect(
      familyNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/sk/family/'),
      ),
      isNull,
    );
    expect(
      familyNameFromSharedUrl(
        Uri.parse('https://whatsthatmushroom.app/families/'),
      ),
      isNull,
    );
    expect(
      mushroomNameFromSharedUrl(
        Uri.parse(
          'https://www.whatsthatmushroom.app/mushroom/Boletus%20edulis/',
        ),
      ),
      isNull,
    );
    expect(
      mushroomNameFromSharedUrl(
        Uri.parse('https://example.com/mushroom/Boletus%20edulis/'),
      ),
      isNull,
    );
    expect(
      mushroomNameFromSharedUrl(
        Uri.parse('http://whatsthatmushroom.app/mushroom/Boletus%20edulis/'),
      ),
      isNull,
    );
  });

  test('android claims every indexed species, genus, and family path', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest.contains('android:pathPrefix='), isFalse);
    expect(manifest.contains('android:pathPattern="/mushroom/..*"'), isTrue);
    expect(manifest.contains('android:pathPattern="/en/mushroom/..*"'), isTrue);
    expect(
      manifest.contains('android:pathPattern="/zh_CN/mushroom/..*"'),
      isTrue,
    );
    expect(manifest.contains('android:pathPattern="/genus/..*"'), isTrue);
    expect(manifest.contains('android:pathPattern="/en/genus/..*"'), isTrue);
    expect(manifest.contains('android:pathPattern="/zh_CN/genus/..*"'), isTrue);
    expect(manifest.contains('android:pathPattern="/family/..*"'), isTrue);
    expect(manifest.contains('android:pathPattern="/en/family/..*"'), isTrue);
    expect(
      manifest.contains('android:pathPattern="/zh_CN/family/..*"'),
      isTrue,
    );
    expect(
      RegExp(
        'android:name="flutter_deeplinking_enabled"'
        '\\s+android:value="false"',
      ).hasMatch(manifest),
      isTrue,
    );
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist.contains('<key>FlutterDeepLinkingEnabled</key>'), isTrue);
    expect(
      plist.contains('<key>FlutterDeepLinkingEnabled</key>\n\t<false/>'),
      isTrue,
    );
    for (final lang in webPathLanguages) {
      expect(
        manifest.contains('android:pathPattern="/$lang/mushroom/..*"'),
        isTrue,
        reason: lang,
      );
      expect(
        manifest.contains('android:pathPattern="/$lang/genus/..*"'),
        isTrue,
        reason: lang,
      );
      expect(
        manifest.contains('android:pathPattern="/$lang/family/..*"'),
        isTrue,
        reason: lang,
      );
    }
    for (final entitlements in [
      'ios/Runner/Runner.entitlements',
      'ios/Runner/RunnerRelease.entitlements',
    ]) {
      final text = File(entitlements).readAsStringSync();
      expect(text.contains('applinks:whatsthatmushroom.app'), isTrue);
      expect(text.contains('applinks:abshrooms-a9d4c.web.app'), isTrue);
    }
  });
}
