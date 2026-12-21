import 'package:flutter_test/flutter_test.dart';
import 'package:whats_that_mushroom/species/plant_hosts.dart';

void main() {
  test('a Latin host links to the plant species or genus', () {
    final birch = hostPieces(
      'with silver birch (Betula pendula) and downy birch (Betula pubescens)',
      'en',
    );
    expect(
      piece(birch, 'Betula pendula')!.url,
      'https://whatsthatflower.com/plant/Betula%20pendula/',
    );
    expect(
      piece(birch, 'Betula')!.url,
      'https://whatsthatflower.com/genus/Betula/',
    );
    expect(birch.map((item) => item.text).join(), contains(' pubescens'));
    expect(
      birch.any((item) => item.url?.contains('Betula%20pubescens') ?? false),
      isFalse,
    );

    final slovak = hostPieces('Betula pendula a Betula pubescens', 'sk');
    expect(
      piece(slovak, 'Betula pendula')!.url,
      'https://whatsthatflower.com/sk/plant/Betula%20pendula/',
    );
    expect(
      piece(slovak, 'Betula')!.url,
      'https://whatsthatflower.com/sk/genus/Betula/',
    );

    final arabic = hostPieces('Betula pendula', 'ar');
    expect(
      piece(arabic, 'Betula pendula')!.url,
      'https://whatsthatflower.com/ar/plant/Betula%20pendula/',
    );

    final pines = hostPieces('under Pinus sylvestris and Pinus nigra', 'en');
    expect(
      piece(pines, 'Pinus sylvestris')!.url,
      'https://whatsthatflower.com/plant/Pinus%20sylvestris/',
    );
    expect(
      piece(pines, 'Pinus nigra')!.url,
      'https://whatsthatflower.com/plant/Pinus%20nigra/',
    );

    final prunus = hostPieces('other Prunus trees', 'en');
    expect(
      piece(prunus, 'Prunus')!.url,
      'https://whatsthatflower.com/genus/Prunus/',
    );
    expect(prunus.map((item) => item.text).join(), 'other Prunus trees');
    expect(
      prunus.any((item) => item.text.contains('trees') && item.url != null),
      isFalse,
    );

    final plain = hostPieces(
      'including pine, spruce, hemlock, fir, beech, oak, and chestnut',
      'en',
    );
    expect(plain.every((item) => item.url == null), isTrue);
    expect(plain.map((item) => item.text).join(), contains('oak'));
  });
}

HostPiece? piece(List<HostPiece> pieces, String text) {
  for (final item in pieces) {
    if (item.text == text) return item;
  }
  return null;
}
