part of 'home_page_state.dart';

extension HomePageView on HomePageState {
  Widget _buildHomePage(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => _windowCommand('drag'),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xff137b55),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.all(7),
                      child: const PokeBall(size: 34),
                    ),
                    const SizedBox(width: 13),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('POKÉMON  •  RANDOMIZER',
                            style: TextStyle(
                                color: Color(0xff687c70),
                                fontSize: 10,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(
                            _t('Pokémon Easy Randomize',
                                'Pokémon Easy Randomize'),
                            style: const TextStyle(
                                color: Color(0xff173b2d),
                                fontSize: 20,
                                fontWeight: FontWeight.w900)),
                      ],
                    ),
                    const Spacer(),
                    PopupMenuButton<String>(
                      tooltip: _t('Sprache wählen', 'Choose language'),
                      onSelected: _changeLanguage,
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'de', child: Text('Deutsch')),
                        PopupMenuItem(value: 'en', child: Text('English')),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        child: Row(children: [
                          const Icon(Icons.language_rounded, size: 19),
                          const SizedBox(width: 4),
                          Text(_language.toUpperCase(),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                    IconButton(
                      tooltip: _t('Einrichtungsassistent und Hilfe',
                          'Setup wizard and help'),
                      onPressed: _busy ? null : () => _showSetupWizard(),
                      icon: const Icon(Icons.help_outline_rounded),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : _openSettings,
                      icon: const Icon(Icons.tune_rounded),
                      label: Text(_t('Einstellungen', 'Settings')),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _t('Minimieren', 'Minimize'),
                      onPressed: () => _windowCommand('minimize'),
                      icon: const Icon(Icons.remove_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xffe6efe4),
                        foregroundColor: const Color(0xff365343),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _t('Schließen', 'Close'),
                      onPressed: () => _windowCommand('close'),
                      icon: const Icon(Icons.close_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xfff8e6e2),
                        foregroundColor: const Color(0xffa33b2d),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 218,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xff123e32),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(6, 4, 6, 14),
                              child: Text(
                                  _t('SPIELEBIBLIOTHEK', 'GAME LIBRARY'),
                                  style: TextStyle(
                                      color: Color(0xffa4c7b1),
                                      fontSize: 10,
                                      letterSpacing: 1.4,
                                      fontWeight: FontWeight.w800)),
                            ),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xff21664c),
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: const Color(0xff56a77c)),
                              ),
                              child: Row(
                                children: [
                                  PokeBall(size: 33),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Pokémon Emerald',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13)),
                                        SizedBox(height: 3),
                                        Text('GAME BOY ADVANCE',
                                            style: TextStyle(
                                                color: Color(0xffc7e4d1),
                                                fontSize: 9,
                                                letterSpacing: 1)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xff1a4b3b),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.info_outline_rounded,
                                      size: 17, color: Color(0xffa4c7b1)),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _t('Weitere Pokémon-Spiele können später ergänzt werden.',
                                          'More Pokémon games can be added later.'),
                                      style: TextStyle(
                                          color: Color(0xffd5e8dc),
                                          fontSize: 11,
                                          height: 1.35),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [
                          Container(
                            height: 105,
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 22, vertical: 16),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xff16875c), Color(0xff075c48)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                          _t('DEIN ABENTEUER IN HOENN',
                                              'YOUR HOENN ADVENTURE'),
                                          style: TextStyle(
                                              color: Color(0xffccebd8),
                                              fontSize: 10,
                                              letterSpacing: 1.5,
                                              fontWeight: FontWeight.w800)),
                                      SizedBox(height: 5),
                                      Text('Pokémon Emerald',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 25,
                                              fontWeight: FontWeight.w900)),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: .14),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.circle,
                                          size: 9, color: Color(0xffa6f2bb)),
                                      SizedBox(width: 7),
                                      Text('GBA  ·  UPR-ZX  ·  mGBA',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Expanded(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.inventory_2_rounded,
                                            color: Color(0xff16875c)),
                                        const SizedBox(width: 9),
                                        Expanded(
                                            child: Text(
                                                _t('Deine Spielstände',
                                                    'Your save files'),
                                                style: TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w900,
                                                    color: Color(0xff173b2d)))),
                                        IconButton.filledTonal(
                                          tooltip: _t('Historie aktualisieren',
                                              'Refresh history'),
                                          onPressed:
                                              _busy ? null : _refreshHistory,
                                          icon:
                                              const Icon(Icons.refresh_rounded),
                                        ),
                                      ],
                                    ),
                                    if (_history.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      DropdownButtonFormField<String>(
                                        value: _selectedRunId,
                                        isExpanded: true,
                                        itemHeight: null,
                                        menuMaxHeight: 420,
                                        decoration: InputDecoration(
                                          labelText: _t('Abenteuer auswählen',
                                              'Select adventure'),
                                          border: OutlineInputBorder(
                                              borderRadius: BorderRadius.all(
                                                  Radius.circular(14))),
                                          prefixIcon: Icon(Icons.history),
                                          contentPadding: EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 12),
                                        ),
                                        selectedItemBuilder: (context) =>
                                            _history
                                                .map((run) => Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Text(
                                                        '${run.label}  ·  🏅 ${run.badges?.toString() ?? '?'}/8  ·  ${run.trainerName.isEmpty ? _t('Trainer unbekannt', 'Unknown trainer') : run.trainerName}  ·  ${_t('Starter', 'Starter')}: ${run.actualStarter ?? (run.starters.isNotEmpty ? run.starters.join(' / ') : _t('offen', 'not identified'))}',
                                                        maxLines: 1,
                                                        softWrap: false,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ))
                                                .toList(),
                                        items: _history
                                            .map((run) => DropdownMenuItem(
                                                  value: run.id,
                                                  child: SizedBox(
                                                    width: double.infinity,
                                                    child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                            '${run.label}  ·  🏅 ${run.badges?.toString() ?? '?'}/8 ${_t('Orden', 'badges')}',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700)),
                                                        Text(
                                                            '${run.trainerName.isEmpty ? _t('Trainer unbekannt', 'Unknown trainer') : run.trainerName}  ·  ${_t('Starter', 'Starter')}: ${run.actualStarter ?? (run.starters.isNotEmpty ? run.starters.join(' / ') : _t('offen', 'not identified'))}',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: Theme.of(
                                                                    context)
                                                                .textTheme
                                                                .bodySmall),
                                                      ],
                                                    ),
                                                  ),
                                                ))
                                            .toList(),
                                        onChanged: _busy
                                            ? null
                                            : (value) => _updateState(
                                                () => _selectedRunId = value),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Expanded(
                                      child: _history.any(
                                              (run) => run.id == _selectedRunId)
                                          ? _buildSelectedRunSummary(
                                              _history.firstWhere((run) =>
                                                  run.id == _selectedRunId))
                                          : _buildEmptyInventory(),
                                    ),
                                    if (_busy || _error) ...[
                                      const SizedBox(height: 8),
                                      _buildStatusMessage(),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _buildFooterBadges(),
                                        ),
                                        const SizedBox(width: 12),
                                        OutlinedButton.icon(
                                          onPressed:
                                              _busy ? null : _launchCurrent,
                                          icon: const Icon(
                                              Icons.play_arrow_rounded,
                                              size: 19),
                                          label: Text(
                                              _t('Weiterspielen', 'Continue')),
                                          style: OutlinedButton.styleFrom(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 12)),
                                        ),
                                        const SizedBox(width: 8),
                                        FilledButton.icon(
                                          onPressed:
                                              _busy ? null : _rerandomize,
                                          icon: const Icon(
                                              Icons.casino_outlined,
                                              size: 18),
                                          label:
                                              Text(_t('Neuer Run', 'New Run')),
                                          style: FilledButton.styleFrom(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 12)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyInventory() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PokeBall(size: 58),
            const SizedBox(height: 12),
            Text(
                _t('Noch keine Abenteuer gespeichert',
                    'No adventures saved yet'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(
                _t('Starte einen neuen Run, um dein Inventar zu füllen.',
                    'Start a new run to fill your inventory.'),
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );

  Widget _buildSelectedRunSummary(RunRecord run) {
    final theme = Theme.of(context);
    final team = List<EmeraldPartyMember?>.generate(
        6, (index) => index < run.team.length ? run.team[index] : null);
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => _showPlayerDetails(run),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 240,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: const Color(0xffeaf4e9),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xffd5e6d5))),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                          child: FittedBox(
                              fit: BoxFit.contain,
                              child: EmeraldTrainerSprite(
                                  isFemale: run.isFemale))),
                      const SizedBox(height: 3),
                      Text(
                          run.trainerName.isEmpty
                              ? _t('Trainer', 'Trainer')
                              : run.trainerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Color(0xff173b2d))),
                      Text(
                          run.isFemale
                              ? _t('Trainerin', 'Trainer')
                              : _t('Trainer', 'Trainer'),
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: const Color(0xff668070))),
                      Text('Sprite: kyledove / Showdown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                              color: const Color(0xff8a9a8f), fontSize: 8)),
                      const SizedBox(height: 3),
                      Text(run.label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: const Color(0xff718477))),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.catching_pokemon_rounded,
                          size: 18, color: Color(0xff16875c)),
                      const SizedBox(width: 6),
                      Text('${_t('TEAM', 'TEAM')}  ·  ${run.team.length}/6',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                              color: Color(0xff456553)))
                    ]),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Column(
                        children: [
                          for (var row = 0; row < 2; row++) ...[
                            if (row > 0) const SizedBox(height: 8),
                            Expanded(
                              child: Row(
                                children: [
                                  for (var col = 0; col < 3; col++) ...[
                                    if (col > 0) const SizedBox(width: 8),
                                    Expanded(
                                        child: PokemonInventorySlot(
                                            member: team[row * 3 + col],
                                            english: _language == 'en',
                                            onTap: team[row * 3 + col] == null
                                                ? null
                                                : () => _showPokemonDetails(run,
                                                    team[row * 3 + col]!))),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFooterBadges() {
    final selected = _history.where((run) => run.id == _selectedRunId);
    final run = selected.isEmpty ? null : selected.first;
    return Row(children: [
      Text(_t('ORDEN', 'BADGES'),
          style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
              color: Color(0xff456553))),
      const SizedBox(width: 8),
      for (var i = 0; i < 8; i++) ...[
        if (i > 0) const SizedBox(width: 3),
        GymBadge(
            index: i,
            earned: run?.badges != null && i < run!.badges!,
            english: _language == 'en'),
      ],
      const SizedBox(width: 6),
      Text(run?.badges == null ? '?/8' : '${run!.badges}/8',
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xff456553))),
    ]);
  }

  Widget _buildStatusMessage() {
    final color = _error
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          if (_busy)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else
            Icon(Icons.error_outline, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _status,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  void _showPlayerDetails(RunRecord run) {
    final categories = <String>[
      'Items',
      'Key items',
      'Poké Balls',
      'TMs & HMs',
      'Berries'
    ];
    final labels = _language == 'en'
        ? categories
        : const ['Items', 'Basis-Items', 'Pokébälle', 'TMs & VMs', 'Beeren'];
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xfff3f8ed),
        title: Row(children: [
          const Icon(Icons.backpack_outlined, color: Color(0xff16875c)),
          const SizedBox(width: 9),
          Text(_t('Spieler-Inventar', 'Player inventory')),
        ]),
        content: SizedBox(
          width: 540,
          height: 500,
          child: Column(children: [
            Row(children: [
              const Icon(Icons.account_balance_wallet_outlined, size: 19),
              const SizedBox(width: 8),
              Text(_t('₽ ${run.money}', '₽ ${run.money}'),
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w900)),
              const Spacer(),
              Text('${run.inventory.length} ${_t('Gegenstände', 'items')}'),
            ]),
            const Divider(height: 20),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < categories.length; i++)
                    _inventorySection(run, categories[i], labels[i]),
                ],
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_t('Schließen', 'Close')))
        ],
      ),
    );
  }

  Widget _inventorySection(RunRecord run, String category, String label) {
    final items =
        run.inventory.where((item) => item.pocket == category).toList();
    return ExpansionTile(
      initiallyExpanded: items.isNotEmpty,
      leading: const Icon(Icons.inventory_2_outlined, color: Color(0xff4b8061)),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text('${items.length} ${_t('Sorten', 'stacks')}'),
      children: items.isEmpty
          ? [ListTile(dense: true, title: Text(_t('Leer', 'Empty')))]
          : [
              for (final item in items)
                FutureBuilder<Map<String, dynamic>>(
                  future: _pokemonLookup(),
                  builder: (context, snapshot) {
                    final data = snapshot.data;
                    final names = data?['items']?[item.id.toString()];
                    final name = names is Map
                        ? (names[_language] ?? names['en'] ?? '#${item.id}')
                        : '#${item.id}';
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.circle,
                          size: 9, color: Color(0xffd69a32)),
                      title: Text('$name'),
                      trailing: Text('×${item.quantity}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    );
                  },
                ),
            ],
    );
  }

  Future<Map<String, dynamic>> _pokemonLookup() async {
    return _pokemonLookupCache ??= rootBundle
        .loadString('assets/pokemon_lookup.json')
        .then((raw) => jsonDecode(raw) as Map<String, dynamic>);
  }

  void _showPokemonDetails(RunRecord run, EmeraldPartyMember member) {
    final starter = run.actualStarter != null &&
        member.nickname.toLowerCase() == run.actualStarter!.toLowerCase();
    final dex = member.species >= 252 && member.species <= 276
        ? 201
        : (member.species > 276 ? member.species - 25 : member.species);
    showDialog<void>(
      context: context,
      builder: (context) => FutureBuilder<Map<String, dynamic>>(
        future: _pokemonLookup(),
        builder: (context, snapshot) {
          final lookup = snapshot.data;
          final speciesData = lookup?['species']?[dex.toString()];
          final name = speciesData is Map
              ? (speciesData['names']?[_language] ??
                  speciesData['names']?['en'] ??
                  'Pokémon #$dex')
              : 'Pokémon #$dex';
          final types = speciesData is Map
              ? (speciesData['types'] as List? ?? const [])
              : const [];
          final abilities = speciesData is Map
              ? (speciesData['abilities'] as List? ?? const [])
              : const [];
          final abilityIndex = abilities.length < 2 ? 0 : member.abilitySlot;
          final abilityId = abilities.isEmpty
              ? null
              : abilities[abilityIndex.clamp(0, abilities.length - 1)];
          final abilityNames = abilityId == null
              ? null
              : lookup?['abilities']?[abilityId.toString()];
          final itemNames = lookup?['items']?[member.heldItem.toString()];
          return AlertDialog(
            backgroundColor: const Color(0xfff3f8ed),
            title: Text(member.nickname.isEmpty
                ? '$name · Lv. ${member.level}'
                : '${member.nickname} · $name'),
            content: SizedBox(
              width: 390,
              child: snapshot.connectionState != ConnectionState.done
                  ? const SizedBox(
                      height: 170,
                      child: Center(child: CircularProgressIndicator()))
                  : SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                          width: 132,
                          height: 112,
                          child: Image.network(
                              'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/$dex.png',
                              filterQuality: FilterQuality.none,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.catching_pokemon,
                                  size: 70,
                                  color: Color(0xff508467)))),
                      Wrap(spacing: 6, children: [
                        for (final typeId in types)
                          _infoChip(
                              _localizedLookup(
                                  lookup?['types']?[typeId.toString()]),
                              const Color(0xffdceee0))
                      ]),
                      if (starter)
                        _infoChip(
                            _t('Starter', 'Starter'), const Color(0xffffedbf)),
                      _detailLine(_t('Art', 'Species'),
                          '$name (#${dex.toString().padLeft(3, '0')})'),
                      _detailLine(_t('Level', 'Level'), '${member.level}'),
                      _detailLine(_t('Fähigkeit', 'Ability'),
                          _localizedLookup(abilityNames)),
                      _detailLine(
                          _t('Getragenes Item', 'Held item'),
                          member.heldItem == 0
                              ? _t('Keines', 'None')
                              : _localizedLookup(itemNames)),
                      const SizedBox(height: 8),
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Text(_t('ATTACKEN · AP', 'MOVES · PP'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1,
                                  color: Color(0xff456553)))),
                      if (member.moves.isEmpty)
                        Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(_t('Keine Attacken gespeichert',
                                'No moves stored'))),
                      for (final move in member.moves) _moveLine(lookup, move),
                    ])),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(_t('Schließen', 'Close')))
            ],
          );
        },
      ),
    );
  }

  String _localizedLookup(dynamic value) {
    if (value is Map)
      return (value[_language] ?? value['en'] ?? '—').toString();
    return '—';
  }

  Widget _infoChip(String label, Color color) => Chip(
        visualDensity: VisualDensity.compact,
        backgroundColor: color,
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      );

  Widget _moveLine(Map<String, dynamic>? lookup, EmeraldMoveSlot move) {
    final moveData = lookup?['moves']?[move.id.toString()];
    final name = _localizedLookup(moveData?['names']);
    final basePp = moveData?['pp'] as int? ?? 0;
    final maxPp = basePp == 0 ? 0 : (basePp * (5 + move.ppUps) / 5).floor();
    final typeId = moveData?['type'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(
            child: Text(name,
                style: const TextStyle(fontWeight: FontWeight.w700))),
        if (typeId != null)
          Text(_localizedLookup(lookup?['types']?[typeId.toString()]),
              style: const TextStyle(fontSize: 11, color: Color(0xff668070))),
        const SizedBox(width: 9),
        Text('${move.pp}/$maxPp ${_t('AP', 'PP')}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _detailLine(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: Color(0xff668070)))),
          Flexible(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );
}
