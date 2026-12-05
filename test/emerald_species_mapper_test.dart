import 'package:flutter_test/flutter_test.dart';
import 'package:pokemon_easy_randomize/emerald_species_mapper.dart';

void main() {
  test('maps Emerald internal Roselia ID to National Dex #315', () {
    expect(EmeraldSpeciesMapper.nationalDex(363), 315);
  });

  test('maps Emerald internal Solrock ID to National Dex #338', () {
    expect(EmeraldSpeciesMapper.nationalDex(349), 338);
  });

  test('maps the final Emerald species ID to Chimecho', () {
    expect(EmeraldSpeciesMapper.nationalDex(411), 358);
  });

  test('maps Unown forms and rejects eggs or invalid species IDs', () {
    expect(EmeraldSpeciesMapper.nationalDex(252), 201);
    expect(EmeraldSpeciesMapper.nationalDex(276), 201);
    expect(EmeraldSpeciesMapper.nationalDex(0), isNull);
    expect(EmeraldSpeciesMapper.nationalDex(412), isNull);
  });
}
