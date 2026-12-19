part of 'words_card_page.dart';

/// The choice when a searched word meets an unfinished draft for a
/// different word: keep the draft, or start the searched word.
enum _NewDraftChoice { resume, startSearched }

mixin _WordsCardLogic on State<WordsCardPage> {
  void _repairPaint(VoidCallback change) => setState(change);
  late final WordsRepository _repository;

  /// The card as it stands — the words come from the controllers; the
  /// scheduling fields are carried over untouched when saving.
  late WordCard _card;

  final _headword = TextEditingController();
  final _scroll = ScrollController();
  final _wordFocus = FocusNode();
  final _meaningFocus = FocusNode();
  final _language = TextEditingController();
  final _meaning = TextEditingController();
  final _example = TextEditingController();
  final _note = TextEditingController();
  final _tag = TextEditingController();

  bool _saving = false;
  bool _restoring = true;
  bool _choosingDraft = false;
  bool _draftLoadFailed = false;
  late FormDraft _draft;

  /// The deck this word is being put in, by id; empty is «no deck». It is
  /// saved with the rest of the form, and carried in the draft.
  String _deckId = '';

  @override
  void initState() {
    super.initState();
    _repository = WordsRepository(widget.store);
    final card = widget.card;
    _card =
        card ??
        WordCard(
          id: widget.store.newId(),
          headword: '',
          language: '',
          createdAtIso: DateTime.now().toIso8601String(),
          step: 0,
          due: isoDay(DateTime.now()),
        );
    _headword.text = widget.initialWord ?? _card.headword;
    _language.text = _card.language;
    _meaning.text = _card.meaning;
    _example.text = _card.example;
    _note.text = _card.note;
    _tag.text = _card.tag;
    _deckId = _card.deckId;
    _draft = _makeDraft();
    unawaited(_restore(initial: true));
  }

  @override
  void dispose() {
    _draft.close();
    _scroll.dispose();
    _wordFocus.dispose();
    _meaningFocus.dispose();
    _headword.dispose();
    _language.dispose();
    _meaning.dispose();
    _example.dispose();
    _note.dispose();
    _tag.dispose();
    super.dispose();
  }

  void _error() {
    if (mounted) {
      NexBannerHost.of(context)?.show(
        kind: NexBannerKind.failed,
        message: wordsStrings(context, 'saveFailed'),
      );
    }
  }

  Future<void> _save() async {
    if (_saving || _restoring || _draftLoadFailed) return;
    final headword = foldWhitespace(_headword.text);
    if (headword.isEmpty) {
      NexBannerHost.of(context)
          ?.show(message: wordsStrings(context, 'wordRequired'));
      if (_scroll.hasClients) {
        await _scroll.animateTo(
          0,
          duration: NexMotion.of(context, NexMotion.standard),
          curve: NexMotion.curve,
        );
      }
      if (mounted) _wordFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      final language = foldWhitespace(_language.text);
      final candidate = _card.copyWith(headword: headword, language: language);
      final others = await _repository.loadCards();
      if (!mounted) return;
      final duplicate = others
          .where((other) => other.sameWordAs(candidate))
          .firstOrNull;
      if (duplicate != null) {
        final accepted = await nexShowDialog<bool>(
          context: context,
          builder: (ctx) => NexAlertDialog(
            title: Text(wordsStrings(ctx, 'duplicateTitle')),
            content: NexDialogBody(
              child: Text(
                wordsStrings(ctx, 'duplicateBody', {
                  'word': headword,
                  'language': duplicate.language,
                }),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(ctx).cancel),
              ),
              TextButton(
                key: const ValueKey('words-duplicate-add'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(wordsStrings(ctx, 'duplicateAdd')),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (accepted != true) {
          if (_scroll.hasClients) {
            await _scroll.animateTo(
              0,
              duration: NexMotion.of(context, NexMotion.standard),
              curve: NexMotion.curve,
            );
          }
          if (mounted) _wordFocus.requestFocus();
          return;
        }
      }
      final saved = await _repository.saveCard(
        candidate.copyWith(
          meaning: _meaning.text.trim(),
          example: _example.text.trim(),
          note: _note.text.trim(),
          tag: foldWhitespace(_tag.text),
          deckId: _deckId,
        ),
        preserveProgress: true,
        requireExisting: widget.card != null,
      );
      if (!mounted) return;
      if (!saved) {
        _error();
        return;
      }
      await _draft.clear();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      _error();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Shares the word as plain text — its meaning, example, note and where
  /// it belongs. What is on screen is what is shared, so a sentence just
  /// written reaches the person who needs it without saving first.
  Future<void> _share() async {
    if (_saving || _restoring) return;
    final headword = foldWhitespace(_headword.text);
    if (headword.isEmpty) return;
    try {
      final decks = await _repository.loadDecks();
      if (!mounted) return;
      await nexModuleShareText(
        wordsShareText(
          _card.copyWith(
            headword: headword,
            language: foldWhitespace(_language.text),
            meaning: _meaning.text.trim(),
            example: _example.text.trim(),
            note: _note.text.trim(),
            tag: foldWhitespace(_tag.text),
          ),
          deckName: wordsDeckName(decks, _deckId) ?? '',
        ),
      );
    } catch (_) {
      _error();
    }
  }

  Future<void> _delete() async {
    if (widget.card == null || _saving || _restoring || _draftLoadFailed) {
      return;
    }
    setState(() => _saving = true);
    try {
      final confirmed = await nexShowDialog<bool>(
        context: context,
        builder: (ctx) => NexAlertDialog(
          title: Text(wordsStrings(ctx, 'deleteTitle')),
          content: NexDialogBody(child: Text(wordsStrings(ctx, 'deleteBody'))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(ctx).cancel),
            ),
            TextButton(
              key: const ValueKey('words-delete-confirm'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(AppLocalizations.of(ctx).delete),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      if (!await _draft.finish()) {
        _draft.resume();
        _error();
        return;
      }
      final bundle = await _repository.deleteCard(_card);
      if (!mounted) return;
      if (bundle == null) {
        _draft.resume();
        _error();
        return;
      }
      final messenger = NexBannerHost.of(context);
      final removed = wordsStrings(context, 'wordDeleted');
      final restored = wordsStrings(context, 'wordRestored');
      final failed = wordsStrings(context, 'saveFailed');
      final undo = AppLocalizations.of(context).undo;
      Navigator.pop(context);
      messenger?.show(
        message: removed,
        duration: const Duration(seconds: 6),
        actionLabel: undo,
        onAction: () => unawaited(
          _repository
              .restoreBundle(bundle)
              .then(
                (ok) => messenger.show(
                  kind: ok ? NexBannerKind.done : NexBannerKind.failed,
                  message: ok ? restored : failed,
                ),
              ),
        ),
      );
    } catch (_) {
      _draft.resume();
      _error();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _togglePaused() async {
    if (_saving || _restoring || widget.card == null) return;
    setState(() => _saving = true);
    try {
      final next = await _repository.setPaused(_card.id, !_card.paused);
      if (!mounted) return;
      if (next == null) {
        _error();
        return;
      }
      setState(() => _card = next);
    } catch (_) {
      _error();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Map<String, TextEditingController> get _controllers => {
    'headword': _headword,
    'language': _language,
    'meaning': _meaning,
    'example': _example,
    'note': _note,
    'tag': _tag,
  };
  FormDraft _makeDraft({String? id}) => FormDraft(
    widget.store,
    id ?? 'card:${widget.card?.id ?? 'new'}',
    widget.card == null
        ? const {}
        : {
            'headword': widget.card!.headword,
            'language': widget.card!.language,
            'meaning': widget.card!.meaning,
            'example': widget.card!.example,
            'note': widget.card!.note,
            'tag': widget.card!.tag,
          },
    _controllers,
    () => {
      'recordId': _card.id,
      'createdAt': _card.createdAtIso,
      'deckId': _deckId,
    },
  );
  void _applyDraft(Map<String, Object?> body) {
    _draft.apply(body);
    if (body['deckId'] is String) _deckId = body['deckId'] as String;
    if (widget.card == null &&
        body['recordId'] is String &&
        (body['recordId'] as String).isNotEmpty) {
      _card = WordCard(
        id: body['recordId'] as String,
        headword: '',
        language: '',
        createdAtIso:
            wordsValidStamp('${body['createdAt'] ?? ''}') ?? _card.createdAtIso,
        due: isoDay(DateTime.now()),
      );
    }
  }

  /// A fresh new word for [word]: the searched headword only, with no
  /// traces of a draft that belonged to another word.
  void _resetForNew(String word) {
    _headword.text = word;
    _language.text = '';
    _meaning.text = '';
    _example.text = '';
    _note.text = '';
    _tag.text = '';
    _deckId = '';
  }

  Future<_NewDraftChoice?> _askDraftChoice(
    String draftWord,
    String searchedWord,
  ) => nexShowDialog<_NewDraftChoice>(
    context: context,
    builder: (ctx) => NexAlertDialog(
      title: Text(wordsStrings(ctx, 'draftConflictTitle')),
      content: NexDialogBody(
        child: Text(
          wordsStrings(ctx, 'draftConflictBody', {
            'draft': draftWord,
            'word': searchedWord,
          }),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('words-draft-choice-resume'),
          onPressed: () => Navigator.pop(ctx, _NewDraftChoice.resume),
          child: Text(
            wordsStrings(ctx, 'draftConflictResume', {'draft': draftWord}),
          ),
        ),
        FilledButton(
          key: const ValueKey('words-draft-choice-start'),
          onPressed: () => Navigator.pop(ctx, _NewDraftChoice.startSearched),
          child: Text(
            wordsStrings(ctx, 'draftConflictStart', {'word': searchedWord}),
          ),
        ),
      ],
    ),
  );

  Future<void> _restore({bool initial = false}) async {
    if (_restoring && !initial) return;
    setState(() => _restoring = true);
    final searched = foldWhitespace(widget.initialWord ?? '');
    final searchedDraftId =
        'card:searched:${Uri.encodeComponent(searched.toLowerCase())}:new';
    Map<String, Object?>? body;
    if (widget.card == null && searched.isNotEmpty && _draft.id == 'card:new') {
      // A searched draft can be reopened from the same search, even if the
      // original draft has been saved or discarded since then.
      final searchedDraft = _makeDraft(id: searchedDraftId);
      body = await searchedDraft.load();
      if (!mounted) {
        searchedDraft.close();
        return;
      }
      if (body != null || searchedDraft.loadFailed) {
        _draft.close();
        _draft = searchedDraft;
      } else {
        searchedDraft.close();
        body = await _draft.load();
      }
    } else {
      body = await _draft.load();
    }
    if (!mounted) return;
    if (_draft.loadFailed) {
      setState(() {
        _restoring = false;
        _draftLoadFailed = true;
      });
      return;
    }
    var restoredDraft = false;
    if (body != null) {
      if (widget.card == null &&
          widget.initialWord != null &&
          _draft.id != searchedDraftId) {
        final draftWord = foldWhitespace('${body['headword'] ?? ''}');
        if (draftWord.isEmpty) {
          // A draft with no word yet is not another word: keep its other
          // fields, but keep the searched word in the headword.
          _applyDraft(body);
          if (searched.isNotEmpty) _headword.text = searched;
          restoredDraft = true;
        } else if (draftWord.toLowerCase() == searched.toLowerCase()) {
          _applyDraft(body);
          restoredDraft = true;
        } else {
          // A saved draft for a different word: never open it silently.
          // The spinner waits behind the question; stop it so the dialog
          // stands on a still page.
          setState(() => _choosingDraft = true);
          final choice = await _askDraftChoice(draftWord, searched);
          if (!mounted) return;
          _choosingDraft = false;
          if (choice == _NewDraftChoice.resume) {
            _applyDraft(body);
            restoredDraft = true;
          } else if (choice == _NewDraftChoice.startSearched) {
            _resetForNew(searched);
            // The new word owns a draft of its own: typing, saving or
            // discarding it never rewrites or removes the earlier draft.
            _draft.close();
            _draft = _makeDraft(id: searchedDraftId);
          } else {
            // Dismissed: the old draft and the search both stay as they
            // were; the person goes back to the list.
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
              return;
            }
            _applyDraft(body);
            restoredDraft = true;
          }
        }
      } else {
        _applyDraft(body);
        restoredDraft = true;
      }
    }
    // A new word starts in the language the collection already speaks —
    // only when no draft was restored. A restored draft keeps its own
    // language, even when it is empty, and is never rewritten here.
    if (widget.card == null &&
        !restoredDraft &&
        _language.text.trim().isEmpty) {
      try {
        final cards = await _repository.loadCards();
        if (!mounted) return;
        if (cards.isNotEmpty && _language.text.trim().isEmpty) {
          final suggested = wordsSuggestedLanguage(cards);
          if (suggested.isNotEmpty) _language.text = suggested;
        }
      } catch (_) {
        // The field simply stays empty; saving still works.
      }
    }
    // The page may have been closed while the cards were loading: do not
    // resume the draft or rebuild a state that is gone.
    if (!mounted) return;
    _draft.resume();
    setState(() {
      _restoring = false;
      _draftLoadFailed = false;
    });
    // A new card is ready to type in: the word first, or — when the word
    // came from a search — straight into its meaning.
    if (widget.card == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_headword.text.trim().isEmpty) {
          _wordFocus.requestFocus();
        } else if (_meaning.text.trim().isEmpty) {
          _meaningFocus.requestFocus();
        }
      });
    }
  }

  Future<void> _cancel() async {
    if (_saving || _restoring) return;
    setState(() => _saving = true);
    if (!await _draft.clear()) {
      if (!_draftLoadFailed) _draft.resume();
      _error();
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (mounted) Navigator.pop(context);
  }
}
