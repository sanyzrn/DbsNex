part of 'words_screen.dart';

mixin _WordsHomeLogic on State<WordsScreen>, WidgetsBindingObserver {
  late final WordsRepository _repository;
  List<WordCard> _cards = const [];
  List<WordsDeck> _decks = const [];
  WordsSettings _settings = const WordsSettings(
    newPerDay: WordsSettings.defaultPerDay,
  );
  StreamSubscription<void>? _changes;
  bool _loading = true;
  bool _failed = false;
  bool _showAllTags = false;
  bool _settingsOpen = false;
  int _generation = 0;

  final _search = TextEditingController();
  String _query = '';
  _StatusFilter _filter = _StatusFilter.all;
  String? _tagFilter;

  /// The deck the list is narrowed to; null shows every word, and an empty
  /// string means the words that sit outside every deck.
  String? _deckFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository = WordsRepository(widget.store);
    _changes = _repository.changes.listen((_) => unawaited(_reload()));
    unawaited(_reload());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_changes?.cancel());
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_reload());
  }

  /// Repainting the page from a `part` file: `setState` is protected, so
  /// the one place that may call it lives in the state itself.
  void _paint(VoidCallback change) => setState(change);

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final cards = await _repository.loadCards();
      final settings = await _repository.loadSettings();
      final decks = await _repository.loadDecks();
      if (!mounted || generation != _generation) return;
      setState(() {
        _cards = cards;
        _settings = settings;
        _decks = decks;
        // A deck removed here or on another phone takes its filter with
        // it: a filter naming a deck that no longer exists would leave the
        // list silently empty with no chip lit to explain why.
        final deck = _deckFilter;
        if (deck != null &&
            deck.isNotEmpty &&
            !decks.any((candidate) => candidate.id == deck)) {
          _deckFilter = null;
        }
        _loading = false;
        _failed = false;
      });
      // The reminder follows the cards: a review moves the next due day.
      unawaited(
        wordsArmReminder(
          widget.store,
          AppLocalizations.of(context),
          preserveShown: true,
        ).catchError((_) => false),
      );
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  String get _todayIso => isoDay(DateTime.now());

  /// Copies the list on screen — every word the filters leave — as the text
  /// the paste box takes back: one word per line, a Tab, the meaning.
  Future<void> _copyList() async {
    final cards = _visible;
    if (cards.isEmpty) return;
    await nexModuleCopyText(wordsListText(cards));
    if (!mounted) return;
    nexShowBanner(
      context,
      message: wordsStrings(
        context,
        cards.length == 1 ? 'listCopiedOne' : 'listCopiedMany',
        {'count': cards.length},
      ),
    );
  }

  /// The cards the page is about: the whole collection, or the deck chosen
  /// in the chips. The review starts from the same set, so the number on
  /// the hero and the session that opens agree.
  List<WordCard> get _scopedCards {
    final deck = _deckFilter;
    if (deck == null) return _cards;
    return [
      for (final card in _cards)
        if (wordsCardDeck(_decks, card) == deck) card,
    ];
  }

  List<WordCard> get _visible {
    Iterable<WordCard> cards = _scopedCards;
    if (_filter == _StatusFilter.newWords) {
      cards = cards.where((card) => card.isNew);
    } else if (_filter == _StatusFilter.due) {
      final today = _todayIso;
      cards = cards.where((card) => card.isDueOn(today));
    } else if (_filter == _StatusFilter.paused) {
      cards = cards.where((card) => card.paused);
    }
    if (_filter == _StatusFilter.learned) {
      cards = cards.where(
        (card) => !card.paused && !card.isNew && card.step >= 5,
      );
    }
    if (_tagFilter != null) {
      cards = cards.where((card) => card.tag == _tagFilter);
    }
    // The same forgiving reading a typed answer gets: ی/ك, harakat, the
    // half-space and Persian digits do not decide whether a word is found.
    if (_query.isNotEmpty) {
      cards = cards.where((card) => wordsMatchesQuery(card, _query));
    }
    return cards.toList();
  }

  /// Words the search matches in the whole collection that the current
  /// filters keep out of sight. Empty when nothing in the collection
  /// matches the search at all.
  List<WordCard> get _hiddenMatches {
    final query = _query.trim();
    if (query.isEmpty) return const [];
    final shown = _visible.map((card) => card.id).toSet();
    return [
      for (final card in _cards)
        if (!shown.contains(card.id) && wordsMatchesQuery(card, query)) card,
    ];
  }

  /// Lets go of the status, deck and tag filters but keeps the search text,
  /// so the words it matched are shown without retyping.
  void _revealHiddenMatches() {
    _paint(() {
      _tagFilter = null;
      _deckFilter = null;
      _filter = _StatusFilter.all;
    });
  }

  /// Goes back to the whole list: the search box emptied and every filter
  /// let go, in one move.
  void _clearFilters() {
    _search.clear();
    _paint(() {
      _tagFilter = null;
      _deckFilter = null;
      _filter = _StatusFilter.all;
      _query = '';
    });
  }

  int get _dueCount =>
      _scopedCards.where((card) => card.isDueOn(_todayIso)).length;

  /// The small daily goal in answers, and how many were given today. A
  /// missed day is not counted anywhere — there is no streak.
  int get _goal => _settings.goalPerDay;
  int get _reviewedToday => wordsReviewsOn(_cards, _todayIso);

  void _openProgress() => unawaited(
    showWordsProgressSheet(context, cards: _cards, settings: _settings),
  );

  /// The deck sheet doubles as «new deck» and as the way to narrow the
  /// list: choosing a deck here filters the words to it.
  void _manageDecks() => unawaited(
    showWordsDeckPicker(
      context,
      _repository,
      selectedId: _deckFilter ?? '',
      onPicked: (id) => setState(() => _deckFilter = id.isEmpty ? null : id),
    ),
  );

  /// New cards the day may still introduce, with the cap applied — and, in
  /// a deck, the cap counted across the whole collection so reviewing one
  /// deck cannot double it.
  int get _newToday => buildSession(
    cards: _scopedCards,
    todayIso: _todayIso,
    newPerDay: _settings.newPerDay,
    sessionLimit: 0,
    introducedToday: wordsIntroducedOn(_cards, _todayIso),
  ).fresh.length;

  /// What the review is called in the bar: the deck the chips narrowed to,
  /// or nothing when the session takes every word. The words outside every
  /// deck are a scope of their own, so they are named too.
  String? _deckReviewName(BuildContext context) {
    final deck = _deckFilter;
    if (deck == null) return null;
    if (deck.isEmpty) return wordsStrings(context, 'deckNone');
    return wordsDeckName(_decks, deck);
  }
}

/// [cards] as pasteable lines: `word<TAB>meaning`. A Tab or a line break
/// inside a word or meaning would break the line, so each becomes a space
/// (senses of a meaning are joined with « ; »). A word with no meaning is
/// just the word. The paste box reads this back unchanged.
String wordsListText(Iterable<WordCard> cards) {
  String flat(String text, String between) => text
      .split(RegExp(r'[\r\n]+'))
      .map((part) => part.replaceAll('\t', ' ').trim())
      .where((part) => part.isNotEmpty)
      .join(between);
  return cards
      .map((card) {
        final word = flat(card.headword, ' ');
        final meaning = flat(card.meaning, ' ; ');
        return meaning.isEmpty ? word : '$word\t$meaning';
      })
      .join('\n');
}
