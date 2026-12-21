import 'package:whats_that_mushroom/shell/guide_links.dart';
import 'package:whats_that_mushroom/species/plant_catalog.dart';

const String flowerWebUrl = 'https://whatsthatflower.com/';

final Set<String> plantGenera = {
  for (final name in plantSpecies) name.split(' ').first,
};

/// One slice of a habitat or description paragraph.
///
/// [url] opens the plants guide. A species page is used when that binomial
/// is in the plants book. Otherwise a genus in the book links on its own,
/// and a vernacular tree name stays plain text.
class HostPiece {
  const HostPiece(this.text, {this.url});

  final String text;
  final String? url;
}

final _hostName = RegExp(r'\b([A-Z][A-Za-z-]{2,})(?: ([a-z][a-z-]{2,}))?');

/// Plants-guide URL for one species or genus. Indexed languages use
/// `/sk/plant/…`; English is unprefixed.
String flowerTaxonUrl(String kind, String name, String languageCode) {
  final origin = flowerWebUrl.substring(0, flowerWebUrl.length - 1);
  final prefix = webPathLanguages.contains(languageCode)
      ? '/$languageCode'
      : '';
  return '$origin$prefix/$kind/${Uri.encodeComponent(name)}/';
}

List<HostPiece> hostPieces(String text, String languageCode) {
  final pieces = <HostPiece>[];
  var emitted = 0;
  var from = 0;
  while (from < text.length) {
    final match = _hostName.allMatches(text, from).firstOrNull;
    if (match == null) break;
    final genus = match.group(1)!;
    final epithet = match.group(2);
    final binomial = epithet == null ? '' : '$genus $epithet';
    final speciesHit = binomial.isNotEmpty && plantSpecies.contains(binomial);
    final genusHit = plantGenera.contains(genus);
    if (!speciesHit && !genusHit) {
      from = match.end;
      continue;
    }
    if (match.start > emitted) {
      pieces.add(HostPiece(text.substring(emitted, match.start)));
    }
    if (speciesHit) {
      pieces.add(
        HostPiece(
          binomial,
          url: flowerTaxonUrl('plant', binomial, languageCode),
        ),
      );
      emitted = match.end;
      from = match.end;
    } else {
      pieces.add(
        HostPiece(genus, url: flowerTaxonUrl('genus', genus, languageCode)),
      );
      emitted = match.start + genus.length;
      from = emitted;
    }
  }
  if (emitted < text.length) pieces.add(HostPiece(text.substring(emitted)));
  if (pieces.isEmpty) pieces.add(const HostPiece(''));
  return pieces;
}
