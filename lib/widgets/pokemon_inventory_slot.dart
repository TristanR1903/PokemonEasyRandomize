import 'package:flutter/material.dart';
import '../emerald_save_parser.dart';

class PokemonInventorySlot extends StatelessWidget {
  const PokemonInventorySlot(
      {required this.member, required this.english, this.onTap, super.key});
  final EmeraldPartyMember? member;
  final bool english;
  final VoidCallback? onTap;

  int? get _nationalDex {
    final species = member?.species;
    if (species == null || species < 1 || species > 411) return null;
    if (species >= 252 && species <= 276) return 201;
    return species > 276 ? species - 25 : species;
  }

  @override
  Widget build(BuildContext context) {
    final pokemon = member;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: pokemon == null ? const Color(0xfff5f8f3) : Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
                color: pokemon == null
                    ? const Color(0xffe4ebe1)
                    : const Color(0xffd7e5d5))),
        child: pokemon == null
            ? Row(children: [
                Icon(Icons.add_rounded, color: Colors.grey.shade400),
                const SizedBox(width: 8),
                Text(english ? 'Empty slot' : 'Freier Platz',
                    style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 12,
                        fontWeight: FontWeight.w600))
              ])
            : Row(
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: _nationalDex == null
                        ? const Icon(Icons.catching_pokemon_rounded,
                            size: 38, color: Color(0xff80a38d))
                        : Image.network(
                            'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${_nationalDex!}.png',
                            filterQuality: FilterQuality.none,
                            errorBuilder: (_, __, ___) => const Icon(
                                Icons.catching_pokemon_rounded,
                                size: 38,
                                color: Color(0xff80a38d))),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            pokemon.nickname.isEmpty
                                ? 'Pokémon #${pokemon.species}'
                                : pokemon.nickname,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xff173b2d))),
                        const SizedBox(height: 3),
                        Text('Lv. ${pokemon.level}',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xff728477))),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
